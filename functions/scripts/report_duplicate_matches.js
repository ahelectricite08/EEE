/**
 * Doublons `matches` : rapport (dry-run par défaut), aucune suppression sans --apply.
 *
 * 1. Même fffId sur deux fiches (ex. `fff_2025_53511710` + `fff_53511710`).
 *    --apply ne supprime que la copie `fff_2025_*` sans manual, sans prono
 *    (`predictions.matchId`) et sans sous-collection (stats, votes, médias…).
 * 2. Fiche staff (sans fffId) + fiche FFF pour la même affiche à ±40 h.
 *    Rapport seulement : on ne choisit pas à la place du staff.
 *
 *   node scripts/report_duplicate_matches.js           # dry-run
 *   node scripts/report_duplicate_matches.js --apply
 */
const fs = require('fs');
const path = require('path');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { sameFixtureTeams } = require('../lib/fff_sync_helpers');

initializeApp({ credential: applicationDefault(), projectId: 'drapeau-vert-app' });
const db = getFirestore();
const apply = process.argv.includes('--apply');
const TWIN_WINDOW_MS = 40 * 3600 * 1000;

const paris = (ms) => new Date(ms).toLocaleString('fr-FR', { timeZone: 'Europe/Paris' });

async function refsOf(doc) {
  const [preds, subs] = await Promise.all([
    db.collection('predictions').where('matchId', '==', doc.id).limit(50).get(),
    doc.ref.listCollections(),
  ]);
  return { predictions: preds.size, subcollections: subs.map((c) => c.id) };
}

(async () => {
  const snap = await db.collection('matches').get();
  const docs = snap.docs;

  const byFff = new Map();
  for (const doc of docs) {
    const id = String(doc.data().fffId ?? '').trim();
    if (!id) continue;
    if (!byFff.has(id)) byFff.set(id, []);
    byFff.get(id).push(doc);
  }
  const sameIdGroups = [...byFff.values()].filter((g) => g.length > 1);
  const deletable = [];
  const kept = [];
  for (const group of sameIdGroups) {
    const canonical = group.find((d) => /^fff_\d+$/.test(d.id));
    for (const doc of group) {
      if (doc === canonical || !canonical) continue;
      const d = doc.data();
      const refs = await refsOf(doc);
      const safe = /^fff_\d{4}_\d+$/.test(doc.id) && d.manual !== true
        && refs.predictions === 0 && refs.subcollections.length === 0;
      (safe ? deletable : kept).push({ id: doc.id, twin: canonical.id, ...refs, manual: d.manual === true });
    }
  }
  const legacyIds = docs.filter((d) => /^fff_\d{4}_\d+$/.test(d.id));
  console.log(`== Ids fff_YYYY_* : ${legacyIds.length}`);

  console.log(`== Même fffId : ${sameIdGroups.length} groupe(s)`);
  console.log(`   supprimables sans risque : ${deletable.length}`);
  for (const r of deletable.slice(0, 10)) console.log(`     ${r.id} (garde ${r.twin})`);
  if (deletable.length > 10) console.log(`     … +${deletable.length - 10}`);
  console.log(`   à garder (manual / pronos / sous-collections) : ${kept.length}`);
  for (const r of kept) console.log(`     ${r.id} (twin ${r.twin}) predictions=${r.predictions} subs=[${r.subcollections}] manual=${r.manual}`);

  console.log('\n== Fiche staff + fiche FFF, même affiche (rapport seulement)');
  const manualDocs = docs.filter((d) => !String(d.data().fffId ?? '').trim());
  for (const m of manualDocs) {
    const md = m.data();
    const ms = md.date?.toMillis?.();
    if (!ms) continue;
    for (const f of docs) {
      const fd = f.data();
      if (!String(fd.fffId ?? '').trim()) continue;
      const fms = fd.date?.toMillis?.();
      if (!fms || Math.abs(fms - ms) > TWIN_WINDOW_MS) continue;
      if (!sameFixtureTeams(md.team1, md.team2, fd.team1, fd.team2)) continue;
      const [rm, rf] = await Promise.all([refsOf(m), refsOf(f)]);
      console.log(
        `   ${paris(ms)} staff ${m.id} « ${md.team1} ${md.score1 ?? '-'}-${md.score2 ?? '-'} ${md.team2} » ` +
        `(pronos=${rm.predictions}, subs=[${rm.subcollections}])\n` +
        `      ↔ FFF ${f.id} « ${fd.team1} ${fd.score1 ?? '-'}-${fd.score2 ?? '-'} ${fd.team2} » ` +
        `(pronos=${rf.predictions}, subs=[${rf.subcollections}])`,
      );
    }
  }

  if (!apply) {
    console.log('\nDry-run : rien supprimé. Relancer avec --apply pour retirer les copies « supprimables sans risque ».');
    process.exit(0);
  }
  if (!deletable.length) {
    console.log('\nRien à supprimer.');
    process.exit(0);
  }
  const backupDir = path.join(__dirname, '..', 'backups');
  fs.mkdirSync(backupDir, { recursive: true });
  const stamp = new Date().toISOString().replace(/[:.]/g, '-');
  const backupFile = path.join(backupDir, `fff_matches_deleted_${stamp}.json`);
  const payload = [];
  for (const r of deletable) {
    const snap = await db.collection('matches').doc(r.id).get();
    payload.push({
      id: r.id,
      twin: r.twin,
      data: snap.exists ? snap.data() : null,
    });
  }
  fs.writeFileSync(
    backupFile,
    JSON.stringify(payload, (_k, v) => (v && typeof v.toDate === 'function' ? v.toDate().toISOString() : v), 2),
  );
  console.log(`\nBackup ${payload.length} doc(s) → ${backupFile}`);
  for (let i = 0; i < deletable.length; i += 400) {
    const batch = db.batch();
    for (const r of deletable.slice(i, i + 400)) batch.delete(db.collection('matches').doc(r.id));
    await batch.commit();
  }
  console.log(`\nSupprimé : ${deletable.length} copie(s) fff_YYYY_*.`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
