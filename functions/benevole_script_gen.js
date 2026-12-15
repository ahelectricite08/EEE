/**
 * Auto-script bénévoles : à chaque Enregistrer (événement / planning)
 * du bureau des dispos, génère le script HTML modèle back Antoine
 * (infos match, météo, équipe, menu postes + consignes) dans
 * benevole_documents. La notif push ne part qu’aux affectés.
 */
const crypto = require('crypto');
const axios = require('axios');
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const {
  SEDAN_LAT,
  SEDAN_LON,
  SCRIPT_TEMPLATE_CONFIG_DOC,
  modeFromWmo,
  kickoffDate,
  dayKey,
  effectiveKickoff,
  isSedanSide,
  geocodeCandidates,
  collectConcernedUserIds,
  scriptDocId,
  buildScriptHtml,
  pickHourlyReading,
  isWithinForecastHorizon,
  compassFromDegrees,
} = require('./lib/benevole_script');

async function _loadScriptTemplate(db) {
  try {
    const snap = await db
      .collection('app_config')
      .doc(SCRIPT_TEMPLATE_CONFIG_DOC)
      .get();
    if (!snap.exists) return null;
    return snap.data() || null;
  } catch (err) {
    console.error('[benevole_script] template load:', err.message || err);
    return null;
  }
}

async function _geocodeCity(name) {
  const trySearch = async (countryCode) => {
    const params = {
      name,
      count: 1,
      language: 'fr',
      format: 'json',
    };
    if (countryCode) params.countryCode = countryCode;
    const res = await axios.get('https://geocoding-api.open-meteo.com/v1/search', {
      params,
      timeout: 8000,
    });
    const results = res.data && res.data.results;
    if (!Array.isArray(results) || !results.length) {
      throw new Error(`geocode empty for ${name}`);
    }
    const first = results[0];
    const lat = Number(first.latitude);
    const lon = Number(first.longitude);
    if (!Number.isFinite(lat) || !Number.isFinite(lon)) {
      throw new Error('geocode coords');
    }
    return { lat, lon };
  };

  try {
    return await trySearch('FR');
  } catch (_) {
    return trySearch();
  }
}

async function _resolveCoords(event) {
  const queries = geocodeCandidates(event);
  for (const q of queries) {
    try {
      return await _geocodeCity(q);
    } catch (err) {
      console.log(`[benevole_script] geocode miss "${q}": ${err.message || err}`);
    }
  }
  if (isSedanSide(event.homeTeam)) {
    return { lat: SEDAN_LAT, lon: SEDAN_LON };
  }
  return { lat: SEDAN_LAT, lon: SEDAN_LON };
}

async function _fetchWeather(event, kickoff) {
  if (!kickoff || !isWithinForecastHorizon(kickoff)) {
    return { mode: 'none', tempC: null };
  }
  const { lat, lon } = await _resolveCoords(event);
  const ko = effectiveKickoff(kickoff);
  const day = dayKey(ko);
  const now = new Date();
  const daysAhead = Math.round(
    (new Date(ko.getFullYear(), ko.getMonth(), ko.getDate()) -
      new Date(now.getFullYear(), now.getMonth(), now.getDate())) /
      86400000,
  );
  const useCurrent =
    daysAhead === 0 &&
    (ko.getTime() < now.getTime() || Math.abs(ko.getTime() - now.getTime()) < 2 * 3600 * 1000);

  const hourlyParams =
    'weather_code,temperature_2m,precipitation_probability,relative_humidity_2m,wind_speed_10m,wind_direction_10m';

  if (useCurrent) {
    const res = await axios.get('https://api.open-meteo.com/v1/forecast', {
      params: {
        latitude: lat,
        longitude: lon,
        current:
          'weather_code,temperature_2m,precipitation,relative_humidity_2m,wind_speed_10m,wind_direction_10m',
        wind_speed_unit: 'kmh',
        timezone: 'Europe/Paris',
      },
      timeout: 8000,
    });
    const current = res.data && res.data.current;
    const code = current ? Number(current.weather_code) : -1;
    const tempRaw = current ? Number(current.temperature_2m) : NaN;
    const humidityRaw = current ? Number(current.relative_humidity_2m) : NaN;
    const windSpeedRaw = current ? Number(current.wind_speed_10m) : NaN;
    const windDirRaw = current ? Number(current.wind_direction_10m) : NaN;
    return {
      mode: modeFromWmo(code),
      tempC: Number.isFinite(tempRaw) ? Math.round(tempRaw) : null,
      precipitationProbability: null,
      humidity: Number.isFinite(humidityRaw) ? Math.round(humidityRaw) : null,
      windSpeed: Number.isFinite(windSpeedRaw) ? Math.round(windSpeedRaw) : null,
      windDirection: Number.isFinite(windDirRaw)
        ? compassFromDegrees(windDirRaw)
        : '',
    };
  }

  const res = await axios.get('https://api.open-meteo.com/v1/forecast', {
    params: {
      latitude: lat,
      longitude: lon,
      hourly: hourlyParams,
      wind_speed_unit: 'kmh',
      timezone: 'Europe/Paris',
      start_date: day,
      end_date: day,
    },
    timeout: 8000,
  });
  const hourly = pickHourlyReading(res.data || {}, ko);
  if (!hourly) return { mode: 'none', tempC: null };
  return {
    mode: modeFromWmo(hourly.code),
    tempC: hourly.tempC,
    precipitationProbability: hourly.precipitationProbability,
    humidity: hourly.humidity,
    windSpeed: hourly.windSpeed,
    windDirection: hourly.windDirection || '',
  };
}

function _tsMillis(value) {
  if (!value) return 0;
  if (typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value.seconds === 'number') return value.seconds * 1000;
  if (value instanceof Date) return value.getTime();
  return 0;
}

async function _loadAffectations(db, eventId) {
  const snap = await db
    .collection('benevole_events')
    .doc(eventId)
    .collection('affectations')
    .get();
  return snap.docs.map((doc) => {
    const d = doc.data() || {};
    return {
      postName: String(d.postName || '').trim(),
      slotIndex: Number(d.slotIndex) || 0,
      userId: String(d.userId || '').trim(),
      displayName: String(d.displayName || '').trim(),
    };
  });
}

async function _upsertScriptDocument({
  db,
  eventId,
  event,
  published,
  built,
  concernedIds,
  forceNotify,
}) {
  const docId = scriptDocId(eventId);
  const storagePath = `benevole_docs/${docId}.html`;
  const bucket = getStorage().bucket();
  const file = bucket.file(storagePath);
  const token = crypto.randomUUID();
  await file.save(Buffer.from(built.html, 'utf8'), {
    contentType: 'text/html; charset=utf-8',
    resumable: false,
    metadata: {
      cacheControl: 'private,max-age=60',
      metadata: {
        eventId: String(eventId),
        source: 'auto_script',
        firebaseStorageDownloadTokens: token,
      },
    },
  });
  const fileUrl =
    `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/` +
    `${encodeURIComponent(storagePath)}?alt=media&token=${token}`;

  const notifyUserIds = published ? concernedIds : [];
  const ref = db.collection('benevole_documents').doc(docId);
  const existing = await ref.get();
  const prev = existing.exists ? existing.data() || {} : null;
  const hadPriorNotif = !!(prev && String(prev.scriptNotifFingerprint || '').trim());
  const fingerprintChanged =
    !prev || String(prev.scriptFingerprint || '') !== String(built.fingerprint || '');
  const notifyKind =
    hadPriorNotif || (forceNotify && prev)
      ? 'updated'
      : 'available';

  const payload = {
    title: built.title,
    category: 'Scripts',
    fileUrl,
    storagePath,
    fileName: `${docId}.html`,
    source: 'auto_script',
    eventId: String(eventId),
    published: published === true,
    order: Date.now() / 1000,
    notifyUserIds,
    scriptFingerprint: built.fingerprint,
    scriptNotifyKind: notifyKind,
    weatherLine: built.weatherLine,
    homeTeam: String(event.homeTeam || ''),
    awayTeam: String(event.awayTeam || ''),
    updatedAt: FieldValue.serverTimestamp(),
  };

  // Force un push même si le contenu n’a pas bougé (renvoi admin).
  if (forceNotify) {
    payload.scriptNotifyNonce = `${Date.now()}_${crypto.randomUUID().slice(0, 8)}`;
  } else if (!fingerprintChanged && hadPriorNotif) {
    // Pas de notif inutile si rien n’a changé.
    payload.notifyUserIds = [];
  }

  if (!existing.exists) {
    payload.createdAt = FieldValue.serverTimestamp();
  }
  await ref.set(payload, { merge: true });
  return {
    docId,
    notifyUserIds: payload.notifyUserIds,
    fingerprint: built.fingerprint,
    notifyKind,
    closedDispos: false,
  };
}

async function _generateForEvent(db, eventId, event, { forceNotify = false } = {}) {
  const published = event.published === true;
  const kickoff = kickoffDate(event.kickoffAt);
  let weather = { mode: 'none', tempC: null };
  try {
    weather = await _fetchWeather(event, kickoff);
  } catch (err) {
    console.error(`[benevole_script] weather ${eventId}:`, err.message || err);
  }
  const assignments = await _loadAffectations(db, eventId);
  const concernedIds = collectConcernedUserIds(assignments);
  const template = await _loadScriptTemplate(db);
  const built = buildScriptHtml({
    event,
    kickoff,
    weather,
    assignments,
    template,
  });
  return _upsertScriptDocument({
    db,
    eventId,
    event,
    published,
    built,
    concernedIds,
    forceNotify,
  }).then((result) => ({ ...result, concernedCount: concernedIds.length }));
}

/** Déclenché quand le bureau pose `scriptRefreshAt` (Enregistrer événement / planning). */
exports.syncBenevoleMatchScript = onDocumentWritten(
  {
    document: 'benevole_events/{eventId}',
    region: 'europe-west1',
    memory: '512MiB',
    timeoutSeconds: 60,
  },
  async (event) => {
    const db = getFirestore();
    const eventId = String(event.params.eventId || '').trim();
    if (!eventId) return;

    const after = event.data?.after?.exists ? (event.data.after.data() || {}) : null;
    const before = event.data?.before?.exists ? (event.data.before.data() || {}) : null;

    if (!after) {
      const docId = scriptDocId(eventId);
      try {
        await db.collection('benevole_documents').doc(docId).delete();
      } catch (_) {}
      try {
        await getStorage().bucket().file(`benevole_docs/${docId}.html`).delete();
      } catch (_) {}
      return;
    }

    const refreshChanged =
      !before ||
      _tsMillis(before.scriptRefreshAt) !== _tsMillis(after.scriptRefreshAt);
    const forceNotify =
      !!after.scriptForceNotifyAt &&
      (!before ||
        _tsMillis(before.scriptForceNotifyAt) !==
          _tsMillis(after.scriptForceNotifyAt));
    const justPublished =
      after.published === true && (!before || before.published !== true);
    if (!refreshChanged && !justPublished && !forceNotify) return;

    const eventRef = db.collection('benevole_events').doc(eventId);
    try {
      await eventRef.set(
        {
          scriptGenStatus: 'pending',
          scriptGenAt: FieldValue.serverTimestamp(),
          scriptGenError: FieldValue.delete(),
        },
        { merge: true },
      );
      const result = await _generateForEvent(db, eventId, after, {
        forceNotify: forceNotify || after.scriptResend === true,
      });

      // Script prêt + au moins un affecté → dispos fermées pour ce match.
      const closeDispos =
        after.published === true &&
        result.concernedCount > 0 &&
        after.open !== false;

      const patch = {
        scriptGenStatus: 'ready',
        scriptGenAt: FieldValue.serverTimestamp(),
        scriptGenError: FieldValue.delete(),
        scriptDocId: result.docId,
        scriptResend: FieldValue.delete(),
      };
      if (closeDispos) {
        patch.open = false;
        patch.disposClosedByScript = true;
        patch.disposClosedAt = FieldValue.serverTimestamp();
      }

      await eventRef.set(patch, { merge: true });
      console.log(
        `[benevole_script] ${eventId} → ${result.docId} ` +
          `(concernés=${result.concernedCount}, kind=${result.notifyKind}` +
          `${closeDispos ? ', dispos fermées' : ''})`,
      );
    } catch (err) {
      console.error(`[benevole_script] sync ${eventId}:`, err.message || err);
      try {
        await eventRef.set(
          {
            scriptGenStatus: 'error',
            scriptGenAt: FieldValue.serverTimestamp(),
            scriptGenError: String(err.message || err).slice(0, 240),
          },
          { merge: true },
        );
      } catch (_) {}
    }
  },
);
