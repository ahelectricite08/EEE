const { Timestamp, FieldValue } = require('firebase-admin/firestore');

// ── Valeurs XP par défaut (fallback si app_settings/xp_config manquant) ───────
const DEFAULT_XP = {
  vote_prono:     5,
  prono_correct: 20,
  prono_good_result: 8,
  // XI probable Sedan — crédité en plus des points de classement (3/2/1/0).
  // Tout XI soumis touche au moins le lot de participation.
  lineup_xi_perfect: 10,  // 11/11
  lineup_xi_ten:      6,  // 10/11
  lineup_xi_nine:     3,  //  9/11
  lineup_xi_played:   1,  // moins de 9
  first_scorer_cssa: 10,  // bon 1er buteur CSSA
  article_read:   2,
  chat_message:   1,
  match_comment:  3,
  share_app:     10,
  daily_login:    5,
  badge_earned:  15,
  referral_sent: 50,  // parrain
  referral_used: 25,  // filleul
  emission_poll_vote: 3,
  motm_vote:          3,
  replay_watched:     2,
  profile_complete:   10,
  favorite_team_set:  5,
  duel_won:          10,
};

/** @param {any} raw @param {number} defaultXp */
function _parseEventEntry(raw, defaultXp) {
  if (raw == null || raw === undefined) {
    return { xp: defaultXp, enabled: true };
  }
  if (typeof raw === 'number') {
    return { xp: raw, enabled: true };
  }
  if (typeof raw === 'object' && raw !== null) {
    const n = Number(raw.xp);
    const xp = Number.isFinite(n) ? n : defaultXp;
    const enabled = raw.enabled !== false;
    return { xp, enabled };
  }
  return { xp: defaultXp, enabled: true };
}

/** XP effectif pour un type d'événement (0 si désactivé). */
function _eventXpFromConfig(events, eventType) {
  const def = DEFAULT_XP[eventType] ?? 0;
  const p = _parseEventEntry(events[eventType], def);
  if (!p.enabled) return { xp: 0, enabled: false };
  return { xp: Math.max(0, p.xp), enabled: true };
}

// ── Niveaux par défaut ─────────────────────────────────────────────────────────
const DEFAULT_LEVELS = [
  { level: 1, name: 'Recrue',      xpRequired: 0    },
  { level: 2, name: 'Fan',         xpRequired: 150  },
  { level: 3, name: 'Supporter',   xpRequired: 400  },
  { level: 4, name: 'Ultra',       xpRequired: 900  },
  { level: 5, name: 'Capitaine',   xpRequired: 1800 },
  { level: 6, name: 'Legende',     xpRequired: 3500 },
];

// ── Utilitaire : calcule le niveau à partir des XP ────────────────────────────
function _computeLevel(xp, levels) {
  const sorted = [...levels].sort((a, b) => b.xpRequired - a.xpRequired);
  for (const lvl of sorted) {
    if (xp >= lvl.xpRequired) return lvl.level;
  }
  return 1;
}

// ── Utilitaire : lit la config XP depuis Firestore ────────────────────────────
async function _getXpConfig(db) {
  const [configSnap, levelsSnap, pronoSnap] = await Promise.all([
    db.collection('app_settings').doc('xp_config').get(),
    db.collection('app_settings').doc('xp_levels').get(),
    db.collection('app_config').doc('prono_social').get(),
  ]);
  const events = configSnap.exists ? (configSnap.data().events ?? {}) : {};
  let levels = levelsSnap.exists ? (levelsSnap.data().levels ?? null) : null;
  if (!Array.isArray(levels) || levels.length === 0) {
    const legacy = pronoSnap.exists ? (pronoSnap.data().levels ?? null) : null;
    levels = Array.isArray(legacy) && legacy.length > 0 ? legacy : DEFAULT_LEVELS;
  }
  return { events, levels };
}

/** Plafonds côté callable `awardXp` (le scoring serveur n’est pas concerné). */
function _clientXpCapPlan(eventType, meta = {}) {
  const onceLifetime = new Set(['share_app', 'profile_complete', 'favorite_team_set']);
  if (onceLifetime.has(eventType)) {
    return { collection: 'xp_once', docId: eventType, max: 1 };
  }
  const matchId = String((meta && meta.matchId) || '').trim();
  const perMatch = new Set([
    'motm_vote',
    'replay_watched',
    'match_comment',
    'emission_poll_vote',
    'vote_prono',
  ]);
  if (perMatch.has(eventType) && matchId) {
    return { collection: 'xp_once', docId: `${eventType}_${matchId}`, max: 1 };
  }
  const dailyCaps = { article_read: 5, chat_message: 20, daily_login: 1 };
  const today = new Date().toISOString().split('T')[0];
  return {
    collection: 'xp_daily',
    docId: `${eventType}_${today}`,
    max: dailyCaps[eventType] ?? 1,
  };
}

function _dailyCap(eventType) {
  return _clientXpCapPlan(eventType).max;
}

/** Attribution XP unifiée (app, pronos, duels, parrainage). */
async function _awardXpToUser(db, uid, eventType, meta = {}, opts = {}) {
  const { events, levels } = await _getXpConfig(db);
  const ev = _eventXpFromConfig(events, eventType);
  const xpValue = ev.xp;
  if (!ev.enabled || xpValue === 0) {
    return { success: true, xpAwarded: 0, disabled: !ev.enabled };
  }

  const userRef = db.collection('users').doc(uid);
  const plan = opts.clientCallable === true ? _clientXpCapPlan(eventType, meta) : null;
  const logRef = plan ? userRef.collection(plan.collection).doc(plan.docId) : null;

  const txResult = await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) return { exists: false };

    const userData = userSnap.data() || {};
    if (logRef && plan) {
      const logSnap = await tx.get(logRef);
      const count = logSnap.exists ? Number(logSnap.data().count ?? 1) : 0;
      if (count >= plan.max) {
        return { exists: true, capped: true };
      }
      tx.set(
        logRef,
        { count: FieldValue.increment(1), updatedAt: Timestamp.now() },
        { merge: true },
      );
    }

    const newXp = (userData.xp ?? 0) + xpValue;
    const newLevel = _computeLevel(newXp, levels);
    const oldLevel = userData.level ?? 1;

    tx.update(userRef, {
      xp: FieldValue.increment(xpValue),
      level: newLevel,
      updatedAt: Timestamp.now(),
      [`stats.${eventType}`]: FieldValue.increment(1),
    });

    tx.set(userRef.collection('xp_log').doc(), {
      eventType,
      xpAwarded: xpValue,
      totalAfter: newXp,
      timestamp: Timestamp.now(),
      ...meta,
    });

    return {
      exists: true,
      capped: false,
      userData,
      newXp,
      newLevel,
      oldLevel,
    };
  });

  if (!txResult.exists) return { success: false, xpAwarded: 0 };
  if (txResult.capped) return { success: true, xpAwarded: 0, capped: true };

  const { userData, newXp, newLevel, oldLevel } = txResult;
  const updatedUser = {
    ...userData,
    xp: newXp,
    stats: {
      ...(userData.stats ?? {}),
      [eventType]: ((userData.stats ?? {})[eventType] ?? 0) + 1,
    },
  };
  await _checkBadges(db, uid, updatedUser);

  return {
    success: true,
    xpAwarded: xpValue,
    newXp,
    newLevel,
    leveledUp: newLevel > oldLevel,
  };
}

// ── Utilitaire : vérifie et attribue les badges ───────────────────────────────
async function _checkBadges(db, uid, userData) {
  const badgesSnap = await db.collection('badges').get();
  if (badgesSnap.empty) return;

  const earned = new Set(userData.badges ?? []);
  const stats  = userData.stats ?? {};
  const xp     = userData.xp ?? 0;

  const batch      = db.batch();
  let   newBadges  = 0;
  let   xpFromBadges = 0;

  for (const doc of badgesSnap.docs) {
    if (earned.has(doc.id)) continue;

    const badge     = doc.data();
    const condition = (badge.condition ?? '').trim();
    if (!condition) continue;

    let unlocked = false;

    const match = condition.match(/^(\w+)\s*(>=|>|==|<=|<)\s*(\d+)$/);
    if (match) {
      const [, field, op, valStr] = match;
      const threshold = parseInt(valStr, 10);
      let   current   = 0;

      if (field === 'xp') {
        current = xp;
      } else {
        current = typeof stats[field] === 'number' ? stats[field] : 0;
      }

      switch (op) {
        case '>=': unlocked = current >= threshold; break;
        case '>':  unlocked = current >  threshold; break;
        case '==': unlocked = current === threshold; break;
        case '<=': unlocked = current <= threshold; break;
        case '<':  unlocked = current <  threshold; break;
      }
    }

    if (unlocked) {
      earned.add(doc.id);
      xpFromBadges += (badge.xpReward ?? 0);
      newBadges++;

      batch.set(
        db.collection('users').doc(uid).collection('badge_log').doc(doc.id),
        { badgeId: doc.id, name: badge.name, emoji: badge.emoji, earnedAt: Timestamp.now() },
      );
    }
  }

  if (newBadges === 0) return;

  batch.update(db.collection('users').doc(uid), {
    badges: [...earned],
    ...(xpFromBadges > 0 ? { xp: FieldValue.increment(xpFromBadges) } : {}),
    updatedAt: Timestamp.now(),
  });

  batch.set(db.collection('admin_logs').doc(), {
    action: `${newBadges} badge(s) attribué(s) automatiquement`,
    type: 'badge',
    adminName: 'Système',
    target: uid,
    timestamp: Timestamp.now(),
  });

  await batch.commit();
}

module.exports = {
  DEFAULT_XP,
  _parseEventEntry,
  _eventXpFromConfig,
  DEFAULT_LEVELS,
  _computeLevel,
  _getXpConfig,
  _clientXpCapPlan,
  _dailyCap,
  _awardXpToUser,
  _checkBadges,
};
