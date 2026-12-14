const { onSchedule } = require('firebase-functions/v2/scheduler');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { fcmChannelBlocks } = require('./notification_push');
const { _sendFcm } = require('./lib/push_helpers');

/**
 * Notif des événements publiés (`calendar_events`) à l’heure de début.
 * Topic `dvcr_live` : le même que l’ancienne émission, celui du switch
 * profil « Début de match ou émission ». Pas `dvcr_notifications`.
 * Fenêtre 20 min après startsAt : le cron est à la minute, et un événement
 * publié juste après l’heure part encore. Au-delà, pas de rattrapage
 * (évite d’envoyer tout l’historique au premier déploiement).
 * Une seule fois (`notifSent`).
 */
const GRACE_MS = 20 * 60 * 1000;

function _eventLink(data) {
  const yt = String(data.youtubeUrl || '').trim();
  const link = String(data.linkUrl || '').trim();
  const raw = yt || link;
  if (!/^https?:\/\//i.test(raw)) return '';
  return raw.slice(0, 300);
}

function _body(data, url) {
  const desc = String(data.description || '').replace(/\s+/g, ' ').trim();
  if (desc.length >= 8) {
    return desc.length > 140 ? `${desc.slice(0, 137)}…` : desc;
  }
  if (url) return 'C’est parti — ouvre le lien.';
  return 'C’est parti.';
}

async function _claim(db, ref) {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const d = snap.data() || {};
    if (d.notifSent === true || d.published !== true) return null;
    const starts = d.startsAt;
    if (!starts || typeof starts.toMillis !== 'function') return null;
    const ms = starts.toMillis();
    const now = Date.now();
    if (ms > now + 30_000) return null;
    if (now - ms > GRACE_MS) return null;
    tx.update(ref, {
      notifSent: true,
      notifSentAt: FieldValue.serverTimestamp(),
    });
    return d;
  });
}

exports.notifyCalendarEventStarts = onSchedule(
  {
    schedule: 'every 1 minutes',
    timeZone: 'Europe/Paris',
  },
  async () => {
    const db = getFirestore();
    const now = Timestamp.now();
    const from = Timestamp.fromMillis(Date.now() - GRACE_MS);
    const snap = await db.collection('calendar_events')
      .where('published', '==', true)
      .where('startsAt', '>=', from)
      .where('startsAt', '<=', now)
      .orderBy('startsAt', 'asc')
      .limit(20)
      .get();
    if (snap.empty) return;

    for (const doc of snap.docs) {
      if (doc.get('notifSent') === true) continue;
      const claimed = await _claim(db, doc.ref);
      if (!claimed) continue;
      const title = String(claimed.title || '').trim() || 'Événement DVCR';
      const url = _eventLink(claimed);
      const data = {
        type: 'calendar_event',
        eventId: doc.id,
        category: String(claimed.category || ''),
      };
      if (url) data.url = url;
      try {
        const sent = await _sendFcm(db, {
          topic: 'dvcr_live',
          notification: {
            title: title.length > 80 ? `${title.slice(0, 77)}…` : title,
            body: _body(claimed, url),
          },
          data,
          ...fcmChannelBlocks('dvcr_live'),
        }, 'calendar event start');
        console.log(`[calendar_event] ${doc.id} push ${sent ? 'sent' : 'blocked'} `);
      } catch (err) {
        console.error(`[calendar_event] send failed ${doc.id}`, err);
      }
    }
  },
);
