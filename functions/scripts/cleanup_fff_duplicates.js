/**
 * Nettoyage doublons FFF (dry-run par défaut).
 *
 * 1. Copies `fff_YYYY_*` qui ont un jumeau canonique `fff_<id>` :
 *    backup JSON → fusion des champs riches manquants sur le jumeau →
 *    migration match_stats / vote_history → suppression de la copie.
 * 2. 5 fiches staff + fiche FFF (Reims Christo, Meix, Haybes, Cosne, Hagondange) :
 *    backup → pose `fffId` sur la fiche staff (manual:false) →
 *    suppression de la copie FFF (0 prono).
 *
 *   node scripts/cleanup_fff_duplicates.js
 *   node scripts/cleanup_fff_duplicates.js --apply
 */
const fs = require('fs');
const path = require('path');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { sameFixtureTeams } = require('../lib/fff_sync_helpers');

initializeApp({ credential: applicationDefault(), projectId: 'drapeau-vert-app' });
const db = getFirestore();
const apply = process.argv.includes('--apply');
const TWIN_WINDOW_MS = 40 * 3600 * 1000;
const BACKUP_DIR = path.join(__dirname, '..', 'backups');
const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);

function serialize(data) {
  if (data == null) return data;
  if (data instanceof Timestamp) return { __ts: data.toDate().toISOString() };
  if (Array.isArray(data)) return data.map(serialize);
  if (typeof data === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(data)) out[k] = serialize(v);
    return out;
  }
  return data;
}

async function refsOf(doc) {
  const [preds, subs] = await Promise.all([
    db.collection('predictions').where('matchId', '==', doc.id).limit(50).get(),
    doc.ref.listCollections(),
  ]);
  return { predictions: preds.size, subcollections: subs.map((c) => c.id) };
}

async function loadMatchStats(id) {
  const snap = await db.collection('match_stats').doc(id).get();
  return snap.exists ? { id, data: snap.data() } : null;
}

(async () => {
  fs.mkdirSync(BACKUP_DIR, { recursive: true });
  const snap = await db.collection('matches').get();
  const docs = snap.docs;
  const byId = new Map(docs.map((d) => [d.id, d]));

  // ── 1. Copies fff_YYYY_* ──────────────────────────────────────────────────
  const oldCopies = docs.filter((d) => /^fff_\d{4}_\d+$/.test(d.id));
  const deletableOld = [];
  const skippedOld = [];
  for (const doc of oldCopies) {
    const d = doc.data();
    const fid = String(d.fffId || doc.id.split('_').pop());
    const twin = byId.get(`fff_${fid}`);
    if (!twin) {
      skippedOld.push({ id: doc.id, reason: 'no-canonical-twin' });
      continue;
    }
    if (d.manual === true) {
      skippedOld.push({ id: doc.id, reason: 'manual' });
      continue;
    }
    const refs = await refsOf(doc);
    // On accepte les refs match_stats / vote_history : on les migre avant delete.
    if (refs.predictions > 0) {
      skippedOld.push({ id: doc.id, reason: `predictions=${refs.predictions}` });
      continue;
    }
    if (refs.subcollections.length > 0) {
      skippedOld.push({ id: doc.id, reason: `subs=${refs.subcollections}` });
      continue;
    }
    deletableOld.push({
      doc,
      twin,
      data: d,
      twinData: twin.data(),
      refs,
      matchStats: await loadMatchStats(doc.id),
      twinStats: await loadMatchStats(twin.id),
    });
  }

  console.log(`== Copies fff_YYYY_* : ${oldCopies.length}`);
  console.log(`   à supprimer (après backup + migration) : ${deletableOld.length}`);
  console.log(`   ignorées : ${skippedOld.length}`);
  for (const s of skippedOld.slice(0, 10)) console.log(`     ${s.id} — ${s.reason}`);

  // ── 2. Staff + FFF ────────────────────────────────────────────────────────
  const staffPairs = [];
  const manualDocs = docs.filter((d) => !String(d.data().fffId ?? '').trim());
  const fffDocs = docs.filter((d) => String(d.data().fffId ?? '').trim());
  for (const m of manualDocs) {
    const md = m.data();
    const ms = md.date?.toMillis?.();
    if (!ms) continue;
    for (const f of fffDocs) {
      const fd = f.data();
      const fms = fd.date?.toMillis?.();
      if (!fms || Math.abs(fms - ms) > TWIN_WINDOW_MS) continue;
      if (!sameFixtureTeams(md.team1, md.team2, fd.team1, fd.team2)) continue;
      const [rm, rf] = await Promise.all([refsOf(m), refsOf(f)]);
      staffPairs.push({
        staff: m,
        fff: f,
        staffData: md,
        fffData: fd,
        staffRefs: rm,
        fffRefs: rf,
        fffId: String(fd.fffId),
      });
    }
  }
  console.log(`\n== Fiches staff + FFF : ${staffPairs.length}`);
  for (const p of staffPairs) {
    console.log(
      `   staff ${p.staff.id} « ${p.staffData.team1} ${p.staffData.score1 ?? '-'}-${p.staffData.score2 ?? '-'} ${p.staffData.team2} » ` +
      `pronos=${p.staffRefs.predictions} → lier fffId=${p.fffId}, supprimer ${p.fff.id} (pronos=${p.fffRefs.predictions})`,
    );
  }

  // Backup payload
  const backup = {
    at: new Date().toISOString(),
    oldCopies: [],
    staffPairs: [],
    matchStats: [],
    voteHistory: [],
  };
  for (const item of deletableOld) {
    backup.oldCopies.push({ id: item.doc.id, twinId: item.twin.id, data: serialize(item.data) });
    if (item.matchStats) backup.matchStats.push(serialize(item.matchStats));
  }
  for (const p of staffPairs) {
    backup.staffPairs.push({
      staffId: p.staff.id,
      fffIdDoc: p.fff.id,
      fffId: p.fffId,
      staff: serialize(p.staffData),
      fff: serialize(p.fffData),
    });
  }
  // vote_history pointant vers les copies
  for (const item of deletableOld) {
    const vh = await db.collection('vote_history').where('matchId', '==', item.doc.id).get();
    for (const v of vh.docs) {
      backup.voteHistory.push({ id: v.id, data: serialize(v.data()), fromMatchId: item.doc.id, toMatchId: item.twin.id });
    }
  }

  const backupPath = path.join(BACKUP_DIR, `fff_duplicates_${stamp}.json`);
  fs.writeFileSync(backupPath, JSON.stringify(backup, null, 2));
  console.log(`\nBackup écrit : ${backupPath}`);
  console.log(`  oldCopies=${backup.oldCopies.length} staffPairs=${backup.staffPairs.length} matchStats=${backup.matchStats.length} voteHistory=${backup.voteHistory.length}`);

  if (!apply) {
    console.log('\nDry-run : rien modifié. Relancer avec --apply.');
    process.exit(0);
  }

  // ── APPLY : old copies ────────────────────────────────────────────────────
  let mergedFields = 0;
  let migratedStats = 0;
  let retargetedVotes = 0;
  const BASIC = new Set([
    'team1', 'team2', 'logo1', 'logo2', 'score1', 'score2', 'date', 'competition',
    'fffId', 'fffSeason', 'status', 'updatedAt', 'journee', 'rank1', 'rank2',
    'form1', 'form2', 'scoreHome', 'scoreAway', 'trueSeason',
    'seasonRetagForHomeResults', 'seasonRetagNote', 'seasonRetaggedAt',
    'fffDateTbd', 'benevoleType',
  ]);

  for (const item of deletableOld) {
    const patch = {};
    for (const [k, v] of Object.entries(item.data)) {
      if (BASIC.has(k)) continue;
      if (v == null || v === '') continue;
      if (Array.isArray(v) && v.length === 0) continue;
      if (item.twinData[k] == null || item.twinData[k] === '') {
        patch[k] = v;
      }
    }
    if (Object.keys(patch).length) {
      patch.updatedAt = Timestamp.now();
      await item.twin.ref.set(patch, { merge: true });
      mergedFields += 1;
    }
    if (item.matchStats && !item.twinStats) {
      await db.collection('match_stats').doc(item.twin.id).set(item.matchStats.data, { merge: true });
      await db.collection('match_stats').doc(item.doc.id).delete();
      migratedStats += 1;
    } else if (item.matchStats) {
      await db.collection('match_stats').doc(item.doc.id).delete();
    }
  }

  for (const vh of backup.voteHistory) {
    await db.collection('vote_history').doc(vh.id).set({ matchId: vh.toMatchId }, { merge: true });
    retargetedVotes += 1;
  }

  for (let i = 0; i < deletableOld.length; i += 400) {
    const batch = db.batch();
    for (const item of deletableOld.slice(i, i + 400)) {
      batch.delete(item.doc.ref);
    }
    await batch.commit();
  }

  // ── APPLY : staff pairs ───────────────────────────────────────────────────
  let linked = 0;
  let deletedFff = 0;
  for (const p of staffPairs) {
    if (p.fffRefs.predictions > 0) {
      console.warn(`SKIP delete FFF ${p.fff.id} : ${p.fffRefs.predictions} prono(s)`);
      continue;
    }
    const link = {
      fffId: p.fffId,
      manual: false,
      updatedAt: Timestamp.now(),
    };
    if (!p.staffData.logo1 && p.fffData.logo1) link.logo1 = p.fffData.logo1;
    if (!p.staffData.logo2 && p.fffData.logo2) link.logo2 = p.fffData.logo2;
    if (p.fffData.fffSeason && !p.staffData.fffSeason) link.fffSeason = p.fffData.fffSeason;
    if (p.fffData.journee != null && p.staffData.journee == null) link.journee = p.fffData.journee;
    // Score FFF seulement s’il manque côté staff.
    if (p.staffData.score1 == null && p.fffData.score1 != null && p.fffData.score2 != null) {
      link.score1 = p.fffData.score1;
      link.score2 = p.fffData.score2;
    }
    await p.staff.ref.set(link, { merge: true });
    linked += 1;

    // Sous-collections FFF (normalement vides) — on ne touche pas.
    await p.fff.ref.delete();
    deletedFff += 1;
    const fffStats = await loadMatchStats(p.fff.id);
    if (fffStats) {
      const staffStats = await loadMatchStats(p.staff.id);
      if (!staffStats) {
        await db.collection('match_stats').doc(p.staff.id).set(fffStats.data, { merge: true });
      }
      await db.collection('match_stats').doc(p.fff.id).delete();
    }
  }

  console.log(`\nAppliqué :`);
  console.log(`  copies fff_YYYY_* supprimées : ${deletableOld.length}`);
  console.log(`  fiches twin enrichies (champs riches) : ${mergedFields}`);
  console.log(`  match_stats migrés : ${migratedStats}`);
  console.log(`  vote_history retargetés : ${retargetedVotes}`);
  console.log(`  staff liés fffId : ${linked}`);
  console.log(`  copies FFF staff-twins supprimées : ${deletedFff}`);
  console.log(`  backup : ${backupPath}`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
