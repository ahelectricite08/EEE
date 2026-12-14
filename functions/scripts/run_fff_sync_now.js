/**
 * Courier FFF hors GCP (PC : le WAF FFF bloque les IP Google Cloud).
 * Classements R1/R2, calendrier (à venir + résultats), puis pronos.
 * Ne recrée pas un match déjà identifié par `fffId` / `fff_{ma_no}`.
 *
 *   node scripts/run_fff_sync_now.js --dry-run   # diff seulement, aucune écriture
 *   node scripts/run_fff_sync_now.js             # écrit + score les pronos
 *   node scripts/run_fff_sync_now.js --no-pronos
 */
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { runFffCourier } = require('../fff_sync');
const {
  findPendingFinishedMatches,
  scoreFinishedMatchPronos,
} = require('../lib/prono_score_core');

initializeApp({
  credential: applicationDefault(),
  projectId: 'drapeau-vert-app',
});

const db = getFirestore();
const dryRun = process.argv.includes('--dry-run');
const skipPronos = dryRun || process.argv.includes('--no-pronos');

(async () => {
  const result = await runFffCourier(db, { force: true, dryRun, source: 'script' });
  console.log(dryRun ? 'FFF courier [DRY-RUN]' : 'FFF courier', result);
  if (result.skipped || result.blocked || skipPronos) {
    process.exit(0);
    return;
  }

  const pending = await findPendingFinishedMatches(db, {});
  console.log(`Pronos à scorer : ${pending.length}`);
  let scored = 0;
  for (const row of pending) {
    const out = await scoreFinishedMatchPronos(
      db,
      row.id,
      row.data,
      row.ref,
      { sendRecap: false },
    );
    scored += Number(out && out.scored) || 0;
    console.log(
      'prono',
      row.id,
      `${row.data.team1} ${row.data.score1}-${row.data.score2} ${row.data.team2}`,
      out,
    );
  }
  console.log(`pronos scorés=${scored}`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
