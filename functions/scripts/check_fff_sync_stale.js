/**
 * Filet stale : lit app_config/fff_sync_status.
 *   node scripts/check_fff_sync_stale.js [--hours 6]
 * Exit 2 si lastOkAt trop vieux (ou absent) ; 0 sinon ; 1 erreur.
 */
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

function parseHours(argv) {
  const i = argv.indexOf('--hours');
  if (i >= 0 && argv[i + 1]) return Math.max(1, Number(argv[i + 1]) || 6);
  return Number(process.env.FFF_SYNC_STALE_HOURS) || 6;
}

const hours = parseHours(process.argv);
initializeApp({
  credential: applicationDefault(),
  projectId: 'drapeau-vert-app',
});

(async () => {
  const db = getFirestore();
  const snap = await db.collection('app_config').doc('fff_sync_status').get();
  const d = snap.data() || {};
  const lastOkAt =
    d.lastOkAt && typeof d.lastOkAt.toDate === 'function' ? d.lastOkAt.toDate() : null;
  const lastOkSource = d.lastOkSource || '?';
  const now = new Date();
  if (!lastOkAt) {
    console.warn('[WARN] fff_sync_status : aucun lastOkAt (jamais de succès)');
    process.exit(2);
    return;
  }
  const ageH = (now - lastOkAt) / 36e5;
  const when = lastOkAt.toISOString();
  if (ageH > hours) {
    console.warn(
      `[WARN] FFF sync stale : dernier OK il y a ${ageH.toFixed(1)} h ` +
        `(seuil ${hours} h) source=${lastOkSource} at=${when}`,
    );
    process.exit(2);
    return;
  }
  console.log(
    `[OK] FFF sync frais : lastOkSource=${lastOkSource} age=${ageH.toFixed(2)} h at=${when}`,
  );
  process.exit(0);
})().catch((e) => {
  console.error('[ERR] check_fff_sync_stale', e.message || e);
  process.exit(1);
});
