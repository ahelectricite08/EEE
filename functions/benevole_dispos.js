/**
 * Dispos bénévoles — Firestore (drapeau-vert-app).
 * Les callables gardent le contrat de l'app déjà en store
 * (listBenevoleMatches / submitBenevoleAvailability).
 * Le bureau CM est la page benevolesDesk.
 */
const fs = require('fs');
const path = require('path');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { _isUserAdmin, _isTeamDvcrUserData } = require('./lib/admin_auth');
const { allPostNames, catalogNameSet } = require('./lib/benevole_catalog');
const { visibleToVolunteer } = require('./lib/benevole_assign');
const { normalizeEmail, normalizeStatus, normalizeWishes } = require('./lib/benevole_antoine_map');

const CALL_OPTS = {
  cors: true,
  region: 'us-central1',
  timeoutSeconds: 60,
  memory: '256MiB',
};

function _displayName(data, email) {
  const direct = String((data && data.displayName) || '').trim();
  if (direct) return direct.slice(0, 80);
  const both = `${(data && data.firstName) || ''} ${(data && data.lastName) || ''}`.trim();
  if (both) return both.slice(0, 80);
  return String(email || 'Bénévole').slice(0, 80);
}

function _iso(value) {
  if (!value) return null;
  if (typeof value.toDate === 'function') {
    const d = value.toDate();
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
  }
  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    return value.toISOString();
  }
  return null;
}

function _eventPostNames(data) {
  const posts = Array.isArray(data && data.posts) ? data.posts : [];
  const names = [];
  const seen = new Set();
  for (const post of posts) {
    const name = String((post && post.name) || post || '').trim();
    if (!name || seen.has(name.toLowerCase())) continue;
    seen.add(name.toLowerCase());
    names.push(name);
  }
  return names.length ? names : allPostNames();
}

function _toPublicMatch(id, data, mine) {
  const wishes = mine
    ? normalizeWishes(mine.wishes)
    : [];
  return {
    id,
    putId: id,
    title: String(data.title || ''),
    homeTeam: String(data.homeTeam || ''),
    awayTeam: String(data.awayTeam || ''),
    kickoffAt: _iso(data.kickoffAt),
    venue: String(data.venue || ''),
    city: String(data.city || ''),
    competition: String(data.competition || ''),
    round: String(data.round || ''),
    extraInfo: String(data.extraInfo || ''),
    open: data.open === true,
    posts: _eventPostNames(data),
    status: mine ? normalizeStatus(mine.status) : null,
    wishes,
  };
}

async function _requireBenevoleCaller(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  const data = userDoc.data() || {};
  if (!_isUserAdmin(userDoc) && !_isTeamDvcrUserData(data)) {
    throw new HttpsError('permission-denied', 'Réservé à la Team DVCR');
  }
  const email = normalizeEmail(
    request.auth.token.email || data.email || data.emailLower,
  );
  return {
    db,
    email,
    uid: request.auth.uid,
    displayName: _displayName(data, email),
  };
}

exports.listBenevoleMatches = onCall(CALL_OPTS, async (request) => {
  const caller = await _requireBenevoleCaller(request);
  const now = Date.now();
  const snap = await caller.db.collection('benevole_events').get();
  const rows = [];
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    if (!visibleToVolunteer(data, now)) continue;
    rows.push({ id: doc.id, data });
  }
  rows.sort((a, b) => {
    const am = _iso(a.data.kickoffAt);
    const bm = _iso(b.data.kickoffAt);
    if (!am && !bm) return a.id.localeCompare(b.id);
    if (!am) return 1;
    if (!bm) return -1;
    return am.localeCompare(bm);
  });

  const matches = [];
  const chunkSize = 8;
  for (let i = 0; i < rows.length; i += chunkSize) {
    const slice = rows.slice(i, i + chunkSize);
    const part = await Promise.all(
      slice.map(async (row) => {
        const mineSnap = await caller.db
          .collection('benevole_events')
          .doc(row.id)
          .collection('reponses')
          .doc(caller.uid)
          .get();
        return _toPublicMatch(
          row.id,
          row.data,
          mineSnap.exists ? mineSnap.data() : null,
        );
      }),
    );
    matches.push(...part);
  }

  return {
    email: caller.email,
    posts: allPostNames(),
    matches,
  };
});

exports.submitBenevoleAvailability = onCall(CALL_OPTS, async (request) => {
  const caller = await _requireBenevoleCaller(request);
  const payload = request.data || {};
  const matchId = String(payload.matchId || '').trim();
  const status = normalizeStatus(payload.status);
  if (!matchId) {
    throw new HttpsError('invalid-argument', 'matchId requis');
  }
  if (!status) {
    throw new HttpsError('invalid-argument', 'status PRESENT ou ABSENT');
  }

  const eventRef = caller.db.collection('benevole_events').doc(matchId);
  const eventSnap = await eventRef.get();
  if (!eventSnap.exists) {
    throw new HttpsError('not-found', 'Événement introuvable.');
  }
  const event = eventSnap.data() || {};
  if (event.published !== true || event.open !== true) {
    throw new HttpsError(
      'failed-precondition',
      'Cet événement n’accepte plus les disponibilités.',
    );
  }
  if (!visibleToVolunteer(event, Date.now())) {
    throw new HttpsError(
      'failed-precondition',
      'Cet événement n’est plus ouvert aux dispos.',
    );
  }

  const allowed = new Set(_eventPostNames(event).map((n) => n.toLowerCase()));
  const catalog = catalogNameSet();
  const rawWishes = status === 'ABSENT' ? [] : normalizeWishes(payload.wishes);
  for (const wish of rawWishes) {
    const key = wish.toLowerCase();
    if (!allowed.has(key) && !catalog.has(key)) {
      throw new HttpsError('invalid-argument', `Poste inconnu : ${wish}`);
    }
  }

  const reponseRef = eventRef.collection('reponses').doc(caller.uid);
  const existing = await reponseRef.get();
  const write = {
    uid: caller.uid,
    email: caller.email,
    displayName: caller.displayName,
    status,
    wishes: rawWishes,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (!existing.exists) {
    write.createdAt = FieldValue.serverTimestamp();
  }
  await reponseRef.set(write, { merge: true });
  return { id: caller.uid, status, updatedAt: new Date().toISOString() };
});

function _sendFile(res, fileName, contentType) {
  const full = path.join(__dirname, 'lib', fileName);
  const body = fs.readFileSync(full);
  res.set('Cache-Control', 'no-store');
  res.set('Content-Type', contentType);
  res.status(200).send(body);
}

function _deskBase(req) {
  const host = req.get('host') || 'europe-west1-drapeau-vert-app.cloudfunctions.net';
  // cloudfunctions.net préfixe l’URL par le nom de la fonction, que le
  // runtime retire avant que le handler voie le chemin.
  if (String(host).includes('cloudfunctions.net')) {
    return `https://${host}/benevolesDesk/`;
  }
  return `https://${host}/`;
}

exports.benevolesDesk = onRequest(
  {
    region: 'europe-west1',
    invoker: 'public',
    memory: '256MiB',
    timeoutSeconds: 30,
  },
  (req, res) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.status(405).send('Méthode refusée');
      return;
    }
    const urlPath = String(req.path || req.originalUrl || '/').split('?')[0];
    if (urlPath.endsWith('/assign.js') || urlPath.endsWith('/benevole_assign.js')) {
      _sendFile(res, 'benevole_assign.js', 'application/javascript; charset=utf-8');
      return;
    }
    if (urlPath.endsWith('/catalog.js') || urlPath.endsWith('/benevole_catalog.js')) {
      _sendFile(res, 'benevole_catalog.js', 'application/javascript; charset=utf-8');
      return;
    }
    if (
      urlPath.endsWith('/script-template-default.json') ||
      urlPath.endsWith('/benevole_script_template_default.json')
    ) {
      try {
        const {
          defaultScriptTemplate,
        } = require('./lib/benevole_script');
        const body = JSON.stringify(defaultScriptTemplate(), null, 2);
        res.set('Cache-Control', 'no-store');
        res.set('Content-Type', 'application/json; charset=utf-8');
        res.status(200).send(body);
      } catch (err) {
        res.status(500).send(String((err && err.message) || err));
      }
      return;
    }
    const htmlPath = path.join(__dirname, 'benevoles_desk', 'index.html');
    let html = fs.readFileSync(htmlPath, 'utf8');
    html = html.replaceAll('%%BASE%%', _deskBase(req));
    res.set('Cache-Control', 'no-store');
    res.set('Content-Type', 'text/html; charset=utf-8');
    res.status(200).send(html);
  },
);
