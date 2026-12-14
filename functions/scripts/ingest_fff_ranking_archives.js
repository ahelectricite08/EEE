/**
 * Archive les classements FFF saison par saison dans `ranking_archive/{seasonLabel}`.
 * Source unique : API `classement_journees` (jamais recalculé depuis les matchs).
 *
 * Structure doc (rétro-compatible) :
 *   rows[]     → R1
 *   rowsR2[]   → R2 (optionnel)
 *   leagueLabel / leagueLabelR2 / journee / journeeR2 / fffCompetitionId*
 *
 * La saison courante (live `ranking` / `ranking_r2`) n’est PAS écrasée ici.
 *
 *   node scripts/ingest_fff_ranking_archives.js           # dry-run
 *   node scripts/ingest_fff_ranking_archives.js --apply
 */
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { pickLatestCompleteClassementJournee } = require('../lib/fff_sync_helpers');

initializeApp({ credential: applicationDefault(), projectId: 'drapeau-vert-app' });
const db = getFirestore();
const apply = process.argv.includes('--apply');

const FFF_BASE = 'https://api-dofa.fff.fr/api';
const HEADERS = {
  Accept: 'application/ld+json, application/json',
  'User-Agent':
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
  Origin: 'https://epreuves.fff.fr',
  Referer: 'https://epreuves.fff.fr/',
};

/** Saisons passées encore servies par la FFF (ids connus). */
const PAST_SEASONS = [
  {
    seasonLabel: '2025-2026',
    r1: { cp: 436257, ph: 1, gp: 1, leagueLabel: 'Régional 1 · Grand Est' },
    r2: { cp: 436258, ph: 1, gp: 1, leagueLabel: 'Régional 2 · Grand Est' },
  },
];

async function fetchAllMembers(cp, ph, gp) {
  let url = `${FFF_BASE}/compets/${cp}/phases/${ph}/poules/${gp}/classement_journees?itemsPerPage=200`;
  const all = [];
  while (url) {
    const res = await fetch(url, { headers: HEADERS });
    if (!res.ok) throw new Error(`HTTP ${res.status} ${url}`);
    const data = await res.json();
    all.push(...(data['hydra:member'] || []));
    const next = data['hydra:view']?.['hydra:next'];
    url = next
      ? (String(next).startsWith('http') ? next : `https://api-dofa.fff.fr${next}`)
      : null;
  }
  return all;
}

function rowsFromMembers(members) {
  const picked = pickLatestCompleteClassementJournee(members);
  if (!picked.complete) {
    return { rows: [], journee: picked.lastJournee, incomplete: true };
  }
  const rows = picked.members
    .map((e) => ({
      position: e.rank ?? 0,
      team: e.equipe?.short_name ?? '',
      logo: e.equipe?.club?.logo ?? null,
      mj: e.total_games_count ?? 0,
      v: e.won_games_count ?? 0,
      n: e.draw_games_count ?? 0,
      d: e.lost_games_count ?? 0,
      bf: e.goals_for_count ?? 0,
      bc: e.goals_against_count ?? 0,
      pts: e.point_count ?? 0,
      forme: (e.forme || '').toString().toUpperCase(),
      journee: picked.lastJournee,
    }))
    .sort((a, b) => (a.position || 999) - (b.position || 999));
  return { rows, journee: picked.lastJournee, incomplete: false };
}

(async () => {
  const cfgSnap = await db.collection('app_config').doc('fff_season').get();
  const currentSeason = (cfgSnap.data()?.seasonLabel || '2026-2027').trim();
  console.log(`Saison live (non touchée) : ${currentSeason}`);

  for (const season of PAST_SEASONS) {
    if (season.seasonLabel === currentSeason) {
      console.log(`Skip ${season.seasonLabel} (= saison live)`);
      continue;
    }
    console.log(`\n== ${season.seasonLabel}`);
    const r1All = await fetchAllMembers(season.r1.cp, season.r1.ph, season.r1.gp);
    const r1 = rowsFromMembers(r1All);
    console.log(`  R1 cp=${season.r1.cp} → J${r1.journee} ${r1.rows.length} équipes` +
      (r1.incomplete ? ' (incomplet)' : '') +
      (r1.rows[0] ? ` · 1er ${r1.rows[0].team} ${r1.rows[0].pts} pts` : ''));

    const r2All = await fetchAllMembers(season.r2.cp, season.r2.ph, season.r2.gp);
    const r2 = rowsFromMembers(r2All);
    console.log(`  R2 cp=${season.r2.cp} → J${r2.journee} ${r2.rows.length} équipes` +
      (r2.incomplete ? ' (incomplet)' : '') +
      (r2.rows[0] ? ` · 1er ${r2.rows[0].team} ${r2.rows[0].pts} pts` : ''));

    const ref = db.collection('ranking_archive').doc(season.seasonLabel);
    const existing = await ref.get();
    const prev = existing.data() || {};
    const hasR1 = Array.isArray(prev.rows) && prev.rows.length >= 8;
    const hasR2 = Array.isArray(prev.rowsR2) && prev.rowsR2.length >= 8;
    if (hasR1 && hasR2) {
      console.log(`  déjà conservé (rows=${prev.rows.length}, rowsR2=${prev.rowsR2.length}) — pas d'écrasement`);
      continue;
    }
    if (r1.incomplete && !hasR1) {
      console.log('  R1 incomplet — rows non écrits');
    }
    if (r2.incomplete && !hasR2) {
      console.log('  R2 incomplet — rowsR2 non écrits');
    }
    const payload = {
      seasonLabel: season.seasonLabel,
      rankingSource: 'fff_classement_journees',
      updatedAt: Timestamp.now(),
    };
    if (!prev.archivedAt) payload.archivedAt = Timestamp.now();
    if (!hasR1 && r1.rows.length) {
      payload.rows = r1.rows;
      payload.journee = r1.journee;
      payload.leagueLabel = prev.leagueLabel || season.r1.leagueLabel;
      payload.fffCompetitionId = season.r1.cp;
    }
    if (!hasR2 && r2.rows.length) {
      payload.rowsR2 = r2.rows;
      payload.journeeR2 = r2.journee;
      payload.leagueLabelR2 = prev.leagueLabelR2 || season.r2.leagueLabel;
      payload.fffR2CompetitionId = season.r2.cp;
    }
    const writing = [
      payload.rows ? `rows=${payload.rows.length}` : 'rows=conservés',
      payload.rowsR2 ? `rowsR2=${payload.rowsR2.length}` : 'rowsR2=conservés',
    ].join(' ');
    if (!payload.rows && !payload.rowsR2) {
      console.log('  rien à écrire');
      continue;
    }
    if (!apply) {
      console.log(`  [dry-run] ranking_archive/${season.seasonLabel} ${writing}`);
      continue;
    }
    await ref.set(payload, { merge: true });
    console.log(`  OK ranking_archive/${season.seasonLabel} ${writing}`);
  }

  if (!apply) console.log('\nDry-run : rien écrit. Relancer avec --apply.');
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
