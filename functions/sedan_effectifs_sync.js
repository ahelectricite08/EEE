'use strict';

/**
 * Admin callable : sync effectifs R1/R2 depuis cs-sedan.fr/effectifs
 * → Storage (sedan_squad / sedan_squad_r2) + Firestore app_config.
 */

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const axios = require('axios');
const { _requireAdminCall } = require('./lib/admin_auth');
const {
  EFFECTIFS_URL,
  SOURCE,
  parseEffectifsHtml,
  mergeSquadPlayers,
} = require('./lib/sedan_effectifs_sync');

const DOC = {
  r1: { id: 'sedan_squad', folder: 'sedan_squad' },
  r2: { id: 'sedan_squad_r2', folder: 'sedan_squad_r2' },
};

function _extFromUrl(url, contentType) {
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

async function _downloadPhoto(url) {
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
  return {
    buf,
    ..._extFromUrl(url, res.headers['content-type']),
  };
}

async function _uploadPhoto(bucket, folder, playerId, sourcePhotoUrl, uid) {
  const { randomUUID } = require('crypto');
  const { buf, ext, contentType } = await _downloadPhoto(sourcePhotoUrl);
  const safeId = String(playerId).replace(/[^a-zA-Z0-9_-]/g, '_') || 'player';
  const path = `${folder}/${safeId}.${ext}`;
  const token = randomUUID();
  const file = bucket.file(path);
  await file.save(buf, {
    metadata: {
      contentType,
      metadata: {
        firebaseStorageDownloadTokens: token,
        playerId: String(playerId),
        source: SOURCE,
        updatedBy: String(uid || ''),
      },
    },
    resumable: false,
  });
  const encoded = encodeURIComponent(path);
  return `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encoded}?alt=media&token=${token}`;
}

async function _syncTeam({
  db,
  bucket,
  team,
  scraped,
  uploadPhotos,
  uid,
}) {
  const conf = DOC[team];
  const ref = db.collection('app_config').doc(conf.id);
  const snap = await ref.get();
  const existing = snap.exists ? snap.data() || {} : {};
  const existingPlayers = Array.isArray(existing.players) ? existing.players : [];

  const withPhotos = [];
  let uploaded = 0;
  let photoErrors = 0;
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
        photoUrl = await _uploadPhoto(
          bucket,
          conf.folder,
          idGuess,
          p.sourcePhotoUrl,
          uid,
        );
        uploaded += 1;
      } catch (err) {
        photoErrors += 1;
        console.warn('[syncSedanEffectifs] photo', team, p.name, err.message || err);
      }
    } else if (alreadyStorage) {
      photoUrl = prev.photoUrl;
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

  return {
    team,
    count: players.length,
    scraped: scraped.length,
    photosUploaded: uploaded,
    photoErrors,
  };
}

exports.syncSedanEffectifs = onCall(
  {
    cors: true,
    region: 'europe-west1',
    timeoutSeconds: 180,
    memory: '512MiB',
  },
  async (request) => {
    const { db } = await _requireAdminCall(request);
    const uploadPhotos = request.data?.uploadPhotos !== false;
    const uid = request.auth?.uid || '';

    let html;
    try {
      const res = await axios.get(EFFECTIFS_URL, {
        timeout: 30000,
        headers: {
          'User-Agent': 'DVCR-EffectifsSync/1.0 (+https://dvcr.fr)',
          Accept: 'text/html,application/xhtml+xml',
        },
        maxRedirects: 3,
      });
      html = String(res.data || '');
    } catch (err) {
      console.error('[syncSedanEffectifs] fetch', err.message || err);
      throw new HttpsError(
        'unavailable',
        'Impossible de charger cs-sedan.fr/effectifs',
      );
    }

    const parsed = parseEffectifsHtml(html);
    if (!parsed.r1.length && !parsed.r2.length) {
      throw new HttpsError(
        'failed-precondition',
        'Aucun joueur trouvé sur la page effectifs (structure HTML changée ?)',
      );
    }

    const bucket = getStorage().bucket(
      'drapeau-vert-app.firebasestorage.app',
    );
    const r1 = await _syncTeam({
      db,
      bucket,
      team: 'r1',
      scraped: parsed.r1,
      uploadPhotos,
      uid,
    });
    const r2 = await _syncTeam({
      db,
      bucket,
      team: 'r2',
      scraped: parsed.r2,
      uploadPhotos,
      uid,
    });

    return {
      ok: true,
      sourceUrl: EFFECTIFS_URL,
      r1,
      r2,
    };
  },
);

exports._test = {
  parseEffectifsHtml,
  mergeSquadPlayers,
  EFFECTIFS_URL,
  SOURCE,
};
