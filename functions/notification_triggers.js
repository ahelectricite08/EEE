const { onDocumentCreated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { isTemporaryId, kindFor, pickSalonId } = require('./lib/chat_live_salon');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { fcmChannelBlocks } = require('./notification_push');
const { _isUserAdmin } = require('./lib/admin_auth');
const {
  _sendFcm, _sendFcmToUser, _sendTeamDvcrNotification, _notifPref, _skipMentionPushForRecipient,
} = require('./lib/push_helpers');

function _articleNotifBody(after) {
  const excerpt = String(after.excerpt || '').replace(/\s+/g, ' ').trim();
  if (excerpt.length >= 24) {
    return excerpt.length > 140 ? `${excerpt.slice(0, 137)}…` : excerpt;
  }
  const content = String(after.content || '').replace(/\s+/g, ' ').trim();
  if (content.length >= 24) {
    return content.length > 140 ? `${content.slice(0, 137)}…` : content;
  }
  return 'À lire maintenant dans l’app DVCR.';
}

// ── 1. Notification push quand un article est publié ─────────────────────────
exports.notifyArticlePublished = onDocumentWritten('articles/{id}', async (event) => {
  const before = event.data?.before?.data();
  const after  = event.data?.after?.data();
  if (!after) return; // suppression

  // Déclenche uniquement si on passe à 'published' (création ou depuis draft)
  const wasDraft    = !before || before.status !== 'published';
  const isPublished = after.status === 'published';
  if (!isPublished || !wasDraft) return;
  if (after.notifSent === true) return;

  const db = getFirestore();
  const ref = event.data.after.ref;

  // Anti-double : le webhook Wix rejoue en merge — on réserve le crédit avant l’envoi.
  const claimed = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const d = snap.data() || {};
    if (d.notifSent === true) return false;
    if (d.status !== 'published') return false;
    tx.update(ref, {
      notifSent: true,
      notifSentAt: FieldValue.serverTimestamp(),
    });
    return true;
  });
  if (!claimed) return;

  const title = String(after.title || '').trim() || 'Nouvelle actu DVCR';
  await _sendFcm(db, {
    topic: 'dvcr_articles',
    notification: {
      title: title.length > 80 ? `${title.slice(0, 77)}…` : title,
      body:  _articleNotifBody(after),
    },
    data: {
      type:      'article',
      articleId: event.params.id,
    },
    ...fcmChannelBlocks('dvcr_articles'),
  }, 'article published');
});

// ── Notification PDF / script bénévoles ───────────────────────────────────────
// Lecture : toute la Team DVCR (règles Firestore).
// Notif : si `notifyUserIds` est présent (script auto bureau des dispos),
// uniquement ces uid ; sinon broadcast Team DVCR (upload admin manuel).
exports.notifyTeamDvcrPdfUpdated = onDocumentWritten('benevole_documents/{id}', async (event) => {
  const before = event.data?.before?.exists ? (event.data.before.data() || {}) : null;
  const after = event.data?.after?.exists ? (event.data.after.data() || {}) : null;
  if (!after) return;
  if (after.published === false) return;

  const isCreate = !before;
  const fingerprint = String(after.scriptFingerprint || '');
  const prevFingerprint = before ? String(before.scriptFingerprint || '') : '';
  const nonce = String(after.scriptNotifyNonce || '');
  const prevNonce = before ? String(before.scriptNotifyNonce || '') : '';
  const forceNotify = !!(nonce && nonce !== prevNonce);
  const changed =
    isCreate
    || forceNotify
    || String(before.fileUrl || '') !== String(after.fileUrl || '')
    || String(before.title || '') !== String(after.title || '')
    || before.published === false
    || (fingerprint && fingerprint !== prevFingerprint);
  if (!changed) return;

  const hasTargetField = Array.isArray(after.notifyUserIds);
  const targetUserIds = hasTargetField
    ? [...new Set(
        after.notifyUserIds
          .map((id) => String(id || '').trim())
          .filter(Boolean),
      )]
    : null;

  // Script auto sans affectés : document lisible, pas de push.
  if (hasTargetField && (!targetUserIds || !targetUserIds.length)) {
    console.log(
      `[team_dvcr] notifyTeamDvcrPdfUpdated: skip (aucun concerné) ${event.params.id}`,
    );
    return;
  }

  // Anti-double : même empreinte déjà notifiée (sauf renvoi forcé via nonce).
  const notifClaimKey = forceNotify
    ? `nonce:${nonce}`
    : fingerprint;
  if (
    !forceNotify &&
    fingerprint &&
    after.scriptNotifFingerprint === fingerprint
  ) {
    console.log(
      `[team_dvcr] notifyTeamDvcrPdfUpdated: skip (déjà notifié) ${event.params.id}`,
    );
    return;
  }

  const db = getFirestore();
  const ref = event.data.after.ref;
  const claimed = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const d = snap.data() || {};
    if (d.published === false) return false;
    if (
      !forceNotify &&
      fingerprint &&
      d.scriptNotifFingerprint === fingerprint
    ) {
      return false;
    }
    if (forceNotify && d.scriptNotifClaimKey === notifClaimKey) return false;
    tx.update(ref, {
      scriptNotifFingerprint: fingerprint || FieldValue.delete(),
      scriptNotifClaimKey: notifClaimKey || FieldValue.delete(),
      scriptNotifSentAt: FieldValue.serverTimestamp(),
    });
    return true;
  });
  if (!claimed) return;

  const kind = String(after.scriptNotifyKind || '').trim();
  const isUpdate =
    kind === 'updated' ||
    (!!before && !!String(before.scriptNotifFingerprint || '').trim());
  const docTitle = (after.title && String(after.title).trim()) || '';
  const title = isUpdate ? '✏️ Script modifié' : '📄 Script disponible';
  const body = isUpdate
    ? (docTitle
      ? `Le script a été mis à jour : ${docTitle}`
      : 'Le script a été modifié — consulte la nouvelle version dans l’espace bénévoles.')
    : (docTitle
      ? `Nouveau script : ${docTitle}`
      : 'Consulte le nouveau script dans l’espace bénévoles.');

  const messageBase = {
    notification: { title, body },
    data: {
      type: 'benevole_pdf',
      documentId: String(event.params.id || ''),
    },
    ...fcmChannelBlocks('dvcr_alerts'),
  };

  const sent = await _sendTeamDvcrNotification(
    db,
    messageBase,
    targetUserIds
      ? 'team_dvcr script concernés'
      : 'team_dvcr pdf updated',
    targetUserIds ? { targetUserIds } : {},
  );
  console.log(
    `[team_dvcr] notifyTeamDvcrPdfUpdated: ${sent} envoi(s)` +
      (targetUserIds ? ` → ${targetUserIds.length} concerné(s)` : ' → toute la Team DVCR'),
  );
});

exports.notifyChatMention = onDocumentCreated(
  'chat_salons/{salonId}/messages/{msgId}',
  async (event) => {
    const db   = getFirestore();
    const data = event.data?.data();
    if (!data) return;

    const mentionUids = data.mentionUids ?? [];
    if (!mentionUids.length) return;

    const senderName = [data.firstName, data.lastName].filter(Boolean).join(' ') || 'Quelqu\'un';
    const text       = (data.text ?? '').substring(0, 80);

    await Promise.allSettled(mentionUids.map(async (uid) => {
      if (uid === data.uid) return; // pas de notif à soi-même
      const userSnap = await db.collection('users').doc(uid).get();
      const udata = userSnap.data() ?? {};
      if (_skipMentionPushForRecipient(udata)) return;
      if (!_notifPref(udata, 'chatMention')) return;
      return _sendFcmToUser(
        db,
        udata,
        {
          notification: {
            title: `💬 ${senderName} t'a mentionné`,
            body:  text,
          },
          data: { type: 'chat_mention', salonId: event.params.salonId },
          ...fcmChannelBlocks('dvcr_alerts'),
        },
        `chat mention ${uid}`,
        { recipientUid: uid },
      );
    }));
  }
);

// ── Notification duel — alerte l'adversaire quand un duel est créé ───────────
exports.notifyDuelCreated = onDocumentCreated('prono_duels/{duelId}', async (event) => {
  const db   = getFirestore();
  const data = event.data?.data();
  if (!data) return;

  const opponentUid = data.opponentUid;
  const ownerName   = data.ownerName ?? 'Un supporter';
  if (!opponentUid) return;

  // Récupère le token FCM de l'adversaire
  const opponentSnap = await db.collection('users').doc(opponentUid).get();
  const odata = opponentSnap.data() ?? {};
  if (!_notifPref(odata, 'duelInvite')) return;

  try {
    await _sendFcmToUser(
      db,
      odata,
      {
        notification: {
          title: '⚔️ Défi prono',
          body:  `${ownerName} veut t’affronter en duel. Ouvre l’app pour répondre !`,
        },
        data: {
          type:    'duel',
          duelId:  event.params.duelId,
        },
        ...fcmChannelBlocks('dvcr_alerts'),
      },
      `duel created ${opponentUid}`,
      { recipientUid: opponentUid },
    );
    console.log(`Duel notif envoyée à ${opponentUid}`);
  } catch (e) {
    console.error('notifyDuelCreated:', e.message);
  }
});

// ── Demande d’ami — notifie le destinataire ───────────────────────────────────
exports.notifyFriendRequest = onDocumentCreated('friend_requests/{reqId}', async (event) => {
  const db = getFirestore();
  const data = event.data?.data();
  if (!data) return;
  if ((data.status || 'pending') !== 'pending') return;

  const toUid = data.toUid;
  const fromName = data.fromName || 'Un membre';
  if (!toUid) return;

  const userSnap = await db.collection('users').doc(toUid).get();
  const udata = userSnap.data() ?? {};
  if (!_notifPref(udata, 'friendRequest')) return;

  try {
    await _sendFcmToUser(
      db,
      udata,
      {
        notification: {
          title: '👋 Nouvelle demande d’ami',
          body: `${fromName} souhaite être ton ami sur DVCR.`,
        },
        data: {
          type: 'friend_request',
          requestId: String(event.params.reqId || ''),
          fromUid: String(data.fromUid || ''),
        },
        ...fcmChannelBlocks('dvcr_alerts'),
      },
      `friend request ${toUid}`,
      { recipientUid: toUid },
    );
    console.log(`Friend request notif → ${toUid}`);
  } catch (e) {
    console.error('notifyFriendRequest:', e.message);
  }
});

// ── Duel terminé — gagnant / perdant / match nul ─────────────────────────────
exports.notifyDuelResolved = onDocumentWritten('prono_duels/{duelId}', async (event) => {
  const before = event.data.before.exists ? event.data.before.data() : null;
  const after = event.data.after.data();
  if (!after) return;

  const prev = before?.status;
  const next = after.status;
  if (next !== 'won' && next !== 'draw') return;
  if (prev === 'won' || prev === 'draw') return;

  const duelId = event.params.duelId;
  const label = (after.matchLabel || 'Duel prono').toString();
  const ownerUid = after.ownerUid;
  const oppUid = after.opponentUid;

  const db = getFirestore();

  async function sendOne(uid, title, body) {
    if (!uid) return;
    const snap = await db.collection('users').doc(uid).get();
    const udata = snap.data() ?? {};
    if (!_notifPref(udata, 'duelResult')) return;
    await _sendFcmToUser(
      db,
      udata,
      {
        notification: { title, body },
        data: {
          type: 'duel_result',
          duelId: String(duelId),
          matchLabel: String(label),
        },
        ...fcmChannelBlocks('dvcr_alerts'),
      },
      `duel resolved ${uid}`,
      { recipientUid: uid },
    );
  }

  try {
    if (next === 'draw') {
      await sendOne(ownerUid, '🤝 Duel nul', `${label} — égalité parfaite ou sans vainqueur.`);
      await sendOne(oppUid, '🤝 Duel nul', `${label} — égalité parfaite ou sans vainqueur.`);
      return;
    }
    const w = after.winnerUid;
    const wname = (after.winnerName || 'Gagnant').toString();
    const loserUid = w === ownerUid ? oppUid : ownerUid;
    await sendOne(w, '🏆 Duel gagné', `${label} — victoire pour toi !`);
    await sendOne(loserUid, '😅 Duel perdu', `${label} — ${wname} remporte ce duel.`);
  } catch (e) {
    console.error('notifyDuelResolved:', e.message);
  }
});

// Récap par match retiré (spam). Le récap journée vit dans
// functions/lib/prono_day_recap.js via calculatePronoPoints.

async function _matchFieldsForLive(db, liveData) {
  const matchId = String(liveData.matchId || '').trim();
  let competition = '';
  let benevoleType = '';
  let team1 = String(liveData.team1 || '');
  let team2 = String(liveData.team2 || '');
  if (matchId && !isTemporaryId(matchId)) {
    const m = await db.collection('matches').doc(matchId).get();
    if (m.exists) {
      const d = m.data() || {};
      competition = String(d.competition || '');
      benevoleType = String(d.benevoleType || '');
      if (d.team1) team1 = String(d.team1);
      if (d.team2) team2 = String(d.team2);
    }
  }
  return { competition, benevoleType, team1, team2 };
}

async function _setPermanentChatLive(db, liveData) {
  const fields = await _matchFieldsForLive(db, liveData || {});
  const kind = kindFor(fields);
  const salonsSnap = await db.collection('chat_salons').get();
  const catalog = salonsSnap.docs.map((d) => ({
    id: d.id,
    name: String((d.data() || {}).name || ''),
  }));
  const salonId = pickSalonId(kind, catalog);
  const target = salonsSnap.docs.find((d) => d.id === salonId);
  if (!target) {
    console.log(`syncChatLiveSalon: salon ${salonId} introuvable`);
    return;
  }

  const batch = db.batch();
  for (const doc of salonsSnap.docs) {
    if ((doc.data() || {}).isLive !== true) continue;
    if (doc.id === salonId) continue;
    if (isTemporaryId(doc.id)) {
      batch.update(doc.ref, {
        isLive: false,
        archived: true,
        archivedAt: FieldValue.serverTimestamp(),
      });
    } else {
      batch.update(doc.ref, { isLive: false });
    }
  }
  batch.set(target.ref, {
    isLive: true,
    archived: false,
    archivedAt: FieldValue.delete(),
    liveEndedAt: FieldValue.delete(),
    chatClosesAt: FieldValue.delete(),
  }, { merge: true });
  await batch.commit();
  console.log(`syncChatLiveSalon: live → ${salonId} (${kind})`);
}

async function _clearPermanentChatLive(db) {
  const snap = await db.collection('chat_salons').where('isLive', '==', true).get();
  if (snap.empty) return;
  const batch = db.batch();
  for (const doc of snap.docs) {
    if (isTemporaryId(doc.id)) {
      batch.update(doc.ref, {
        isLive: false,
        archived: true,
        archivedAt: FieldValue.serverTimestamp(),
      });
    } else {
      batch.update(doc.ref, { isLive: false });
    }
  }
  await batch.commit();
}

/** Live lancé / arrêté → flag isLive sur le salon permanent (pas de salon jetable). */
exports.syncChatLiveSalon = onDocumentWritten('live/current', async (event) => {
  const db = getFirestore();
  const before = event.data?.before;
  const after = event.data?.after;
  try {
    if (!after?.exists) {
      await _clearPermanentChatLive(db);
      return;
    }
    if (!before?.exists) {
      await _setPermanentChatLive(db, after.data() || {});
    }
  } catch (e) {
    console.error('syncChatLiveSalon:', e.message);
  }
});

// ── Nettoyage des anciens salons jetables `live_*` uniquement ────────────────
exports.cleanArchivedLiveSalons = onSchedule('every 24 hours', async () => {
  const db     = getFirestore();
  const cutoff = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
  const snap   = await db.collection('chat_salons')
    .where('archived', '==', true)
    .where('archivedAt', '<', Timestamp.fromDate(cutoff))
    .get();

  if (snap.empty) { console.log('Aucun salon live à supprimer'); return; }

  for (const salonDoc of snap.docs) {
    if (!isTemporaryId(salonDoc.id)) {
      console.log(`Salon permanent ignoré (pas de suppression) : ${salonDoc.id}`);
      continue;
    }
    const msgs = await salonDoc.ref.collection('messages').get();
    const chunks = [];
    for (let i = 0; i < msgs.docs.length; i += 500) {
      chunks.push(msgs.docs.slice(i, i + 500));
    }
    for (const chunk of chunks) {
      const batch = db.batch();
      chunk.forEach(d => batch.delete(d.ref));
      await batch.commit();
    }
    await salonDoc.ref.delete();
    console.log(`Salon live jetable supprimé : ${salonDoc.id} (${msgs.docs.length} messages)`);
  }
});
