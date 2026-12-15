/**
 * Ops one-shot : sync effectifs R1/R2 (cs-sedan.fr → Storage + Firestore).
 * Bypass callable auth ; utilise Admin SDK.
 *
 *   set GOOGLE_APPLICATION_CREDENTIALS=...
 *   node scripts/run_sedan_effectifs_sync_now.js
 *   node scripts/run_sedan_effectifs_sync_now.js --no-photos
 */
'use strict';

const { randomUUID } = require('crypto');
const axios = require('axios');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const {
  EFFECTIFS_URL,
  SOURCE,
  parseEffectifsHtml,
  mergeSquadPlayers,
} = require('../lib/sedan_effectifs_sync');

const DOC = {
  r1: { id: 'sedan_squad', folder: 'sedan_squad' },
  r2: { id: 'sedan_squad_r2', folder: 'sedan_squad_r2' },
};

initializeApp({
  credential: applicationDefault(),
  projectId: 'drapeau-vert-app',
  storageBucket: 'drapeau-vert-app.firebasestorage.app',
});

const uploadPhotos = !process.argv.includes('--no-photos');

function extFromUrl(url, contentType) {
  const path = String(url || '').split('?')[0].toLowerCase();
  if (path.endsWith('.png')) return { ext: 'png', contentType: 'image/png' };
  if (path.endsWith('.jpg') || path.endsWith('.jpeg')) {
    return { ext: 'jpg', contentType: 'image/jpeg' };
  }
  if (path.endsWith('.webp') || (contentType || '').includes('webp')) {
    return { ext: 'webp', contentType: 'image/webp' };
  }
  if ((contentType || '').includes('png')) {
    return { ext: 'png', contentType: 'image/png' };
  }
  if ((contentType || '').includes('jpeg') || (contentType || '').includes('jpg')) {
    return { ext: 'jpg', contentType: 'image/jpeg' };
  }
  return { ext: 'webp', contentType: 'image/webp' };
}

async function downloadPhoto(url) {
  const res = await axios.get(url, {
    responseType: 'arraybuffer',
    timeout: 25000,
    headers: {
      'User-Agent': 'DVCR-EffectifsSync/1.0 (+https://dvcr.fr)',
      Accept: 'image/*,*/*',
      Referer: EFFECTIFS_URL,
    },
    maxRedirects: 3,
    validateStatus: (s) => s >= 200 && s < 400,
  });
  const buf = Buffer.from(res.data);
  if (!buf.length || buf.length > 5 * 1024 * 1024) {
    throw new Error('photo_size');
  }
  return { buf, ...extFromUrl(url, res.headers['content-type']) };
}

async function uploadPhoto(bucket, folder, playerId, sourcePhotoUrl) {
  const { buf, ext, contentType } = await downloadPhoto(sourcePhotoUrl);
  const safeId = String(playerId).replace(/[^a-zA-Z0-9_-]/g, '_') || 'player';
  const path = `${folder}/${safeId}.${ext}`;
  const token = randomUUID();
  await bucket.file(path).save(buf, {
    metadata: {
      contentType,
      metadata: {
        firebaseStorageDownloadTokens: token,
        playerId: String(playerId),
        source: SOURCE,
        updatedBy: 'script:run_sedan_effectifs_sync_now',
      },
    },
    resumable: false,
  });
  const encoded = encodeURIComponent(path);
  return `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encoded}?alt=media&token=${token}`;
}

async function syncTeam({ db, bucket, team, scraped }) {
  const conf = DOC[team];
  const ref = db.collection('app_config').doc(conf.id);
  const snap = await ref.get();
  const existing = snap.exists ? snap.data() || {} : {};
  const existingPlayers = Array.isArray(existing.players) ? existing.players : [];

  const withPhotos = [];
  let uploaded = 0;
  let photoErrors = 0;
  let reused = 0;

  for (const p of scraped) {
    let photoUrl = '';
    const prev = existingPlayers.find((e) => {
      if (!e) return false;
      if (p.sourceSlug && e.sourceSlug === p.sourceSlug) return true;
      return false;
    });
    const alreadyStorage =
      prev &&
      typeof prev.photoUrl === 'string' &&
      /firebasestorage\.googleapis\.com|storage\.googleapis\.com/i.test(
        prev.photoUrl,
      );

    if (uploadPhotos && p.sourcePhotoUrl && !alreadyStorage) {
      try {
        const idGuess =
          (prev && prev.id) ||
          String(p.sourceSlug || '').replace(/[^a-z0-9_-]+/gi, '_') ||
          'player';
        photoUrl = await uploadPhoto(bucket, conf.folder, idGuess, p.sourcePhotoUrl);
        uploaded += 1;
        process.stdout.write(`  + photo ${team} ${p.name}\n`);
      } catch (err) {
        photoErrors += 1;
        console.warn(`  ! photo ${team} ${p.name}:`, err.message || err);
      }
    } else if (alreadyStorage) {
      photoUrl = prev.photoUrl;
      reused += 1;
    }

    withPhotos.push({
      ...p,
      photoUrl: photoUrl || undefined,
    });
  }

  const players = mergeSquadPlayers(existingPlayers, withPhotos);
  await ref.set(
    {
      players,
      team,
      source: SOURCE,
      sourceUrl: EFFECTIFS_URL,
      syncedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  const withPhotoCount = players.filter(
    (p) =>
      p &&
      typeof p.photoUrl === 'string' &&
      /firebasestorage\.googleapis\.com|storage\.googleapis\.com/i.test(p.photoUrl),
  ).length;

  return {
    team,
    count: players.length,
    scraped: scraped.length,
    photosUploaded: uploaded,
    photosReused: reused,
    photosOk: withPhotoCount,
    photoErrors,
  };
}

(async () => {
  console.log('Fetching', EFFECTIFS_URL, uploadPhotos ? '(with photos)' : '(no photos)');
  const res = await axios.get(EFFECTIFS_URL, {
    timeout: 30000,
    headers: {
      'User-Agent': 'DVCR-EffectifsSync/1.0 (+https://dvcr.fr)',
      Accept: 'text/html,application/xhtml+xml',
    },
    maxRedirects: 3,
  });
  const parsed = parseEffectifsHtml(String(res.data || ''));
  console.log(`Scraped R1=${parsed.r1.length} R2=${parsed.r2.length}`);
  if (!parsed.r1.length && !parsed.r2.length) {
    throw new Error('Aucun joueur trouvé (HTML changé ?)');
  }

  const db = getFirestore();
  const bucket = getStorage().bucket();
  const r1 = await syncTeam({ db, bucket, team: 'r1', scraped: parsed.r1 });
  const r2 = await syncTeam({ db, bucket, team: 'r2', scraped: parsed.r2 });
  console.log(JSON.stringify({ ok: true, r1, r2 }, null, 2));
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
