const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const {
  flattenFriendIds,
  withFriend,
  withoutFriend,
} = require('./lib/friends_core');

function _name(raw, fallback) {
  const s = String(raw || '').trim();
  return s || fallback;
}

function _names(social) {
  const raw = social && social.friendNames;
  return raw && typeof raw === 'object' && !Array.isArray(raw) ? { ...raw } : {};
}

/**
 * Réécrit les deux listes en uid plats (répare l’ancien arrayUnion([uid])).
 * Admin SDK : le client ne peut pas écrire `users/{autre}`.
 */
async function _syncPair(db, { uid, otherUid, myName, otherName, add }) {
  const meRef = db.collection('users').doc(uid);
  const otherRef = db.collection('users').doc(otherUid);
  await db.runTransaction(async (tx) => {
    const meSnap = await tx.get(meRef);
    const otherSnap = await tx.get(otherRef);
    const meSocial = (meSnap.data() || {}).social || {};
    const otherSocial = (otherSnap.data() || {}).social || {};
    const meFriends = add
      ? withFriend(meSocial.friends, otherUid)
      : withoutFriend(meSocial.friends, otherUid);
    const otherFriends = add
      ? withFriend(otherSocial.friends, uid)
      : withoutFriend(otherSocial.friends, uid);
    const meNames = _names(meSocial);
    const otherNames = _names(otherSocial);
    if (add) {
      meNames[otherUid] = otherName;
      otherNames[uid] = myName;
    } else {
      delete meNames[otherUid];
      delete otherNames[uid];
    }
    tx.set(meRef, { social: { friends: meFriends, friendNames: meNames } }, { merge: true });
    tx.set(
      otherRef,
      { social: { friends: otherFriends, friendNames: otherNames } },
      { merge: true },
    );
  });
}

/** Répare la liste de l’appelant et la réciproque chez chaque ami aplati. */
async function _repairMine(db, uid) {
  const meRef = db.collection('users').doc(uid);
  const meSnap = await meRef.get();
  const meSocial = (meSnap.data() || {}).social || {};
  const ids = flattenFriendIds(meSocial.friends);
  const meNames = _names(meSocial);
  await meRef.set(
    { social: { friends: ids, friendNames: meNames } },
    { merge: true },
  );
  const myName = _name(
    (meSnap.data() || {}).displayName || meSocial.displayName,
    'Membre',
  );
  for (const otherUid of ids) {
    if (!otherUid || otherUid === uid) continue;
    const otherRef = db.collection('users').doc(otherUid);
    const otherSnap = await otherRef.get();
    if (!otherSnap.exists) continue;
    const otherSocial = (otherSnap.data() || {}).social || {};
    const otherFriends = withFriend(otherSocial.friends, uid);
    const otherNames = _names(otherSocial);
    if (!otherNames[uid]) otherNames[uid] = myName;
    await otherRef.set(
      { social: { friends: otherFriends, friendNames: otherNames } },
      { merge: true },
    );
  }
  return ids.length;
}

exports.acceptFriendRequest = onCall({ cors: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const uid = request.auth.uid;
  const requestId = String(request.data?.requestId || '').trim();
  if (!requestId) {
    throw new HttpsError('invalid-argument', 'Demande manquante');
  }

  const db = getFirestore();
  const reqRef = db.collection('friend_requests').doc(requestId);
  const snap = await reqRef.get();
  if (!snap.exists) {
    throw new HttpsError('not-found', 'Invitation introuvable');
  }
  const d = snap.data() || {};
  if (String(d.toUid || '') !== uid) {
    throw new HttpsError('permission-denied', 'Cette invitation n’est pas pour toi');
  }
  const fromUid = String(d.fromUid || '');
  if (!fromUid || fromUid === uid) {
    throw new HttpsError('failed-precondition', 'Invitation invalide');
  }

  const currentName = _name(request.data?.currentName, 'Membre');
  const otherName = _name(d.fromName, 'Membre');
  await _syncPair(db, {
    uid,
    otherUid: fromUid,
    myName: currentName,
    otherName,
    add: true,
  });
  if (d.status !== 'accepted') {
    await reqRef.update({
      status: 'accepted',
      acceptedAt: FieldValue.serverTimestamp(),
    });
  }
  return { ok: true, already: d.status === 'accepted' };
});

exports.removeFriend = onCall({ cors: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const uid = request.auth.uid;
  const otherUid = String(request.data?.otherUid || '').trim();
  if (!otherUid || otherUid === uid) {
    throw new HttpsError('invalid-argument', 'Ami invalide');
  }
  const db = getFirestore();
  await _syncPair(db, {
    uid,
    otherUid,
    myName: '',
    otherName: '',
    add: false,
  });
  return { ok: true };
});

exports.repairFriendLists = onCall({ cors: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const count = await _repairMine(db, request.auth.uid);
  return { ok: true, count };
});
