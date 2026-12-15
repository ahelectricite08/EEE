const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { _isUserAdmin } = require('./lib/admin_auth');
const {
  FFF_BASE, FFF_HOST, FFF_CP, FFF_PH, FFF_GP, FFF_CLUB,
  FFF_CONFIG_DOC, FFF_LIFECYCLE_DOC, _loadFffSeasonConfig,
} = require('./lib/fff_config');
const {
  collectLogosFromClassementMembers,
  collectLogosFromMatchMembers,
  emptyLogoMaps,
  fffClubNo,
  fffLogoString,
  mergeLogoMaps,
  membersMissingLogo,
  rankingLogoForEntry,
} = require('./lib/fff_ranking_logos');
const {
  FFF_MATCH_PAGE_SIZE,
  fffPouleCalendrierUrl,
  fffPouleClassementUrl,
  fffPouleMatchsUrl,
  fffHydraLastPage,
  fffUrlWithPage,
  fffMatchHasPublishedScore,
  prioritizeFffMatchesForSync,
  fffClubMatchsUrl,
  resolveCssaDofaClubNo,
  fffCompetitionType,
  isFffCupOrFriendly,
  isSeniorFirstTeamClubMatch,
  fffCompetitionDisplayName,
  fffHydraNext,
  fffSideTeamName,
  isSedanCssaMatch,
  pickLatestCompleteClassementJournee,
  rankingWriteShouldDeleteLeftovers,
  rankingRowEquals,
  sanitizeClassementMembers,
  rankingTeamOverlapOk,
  fffRankingHttpHint,
  fffMatchJournee,
  fffSeasonLabel,
  rankingArchiveCollection,
  rankingArchiveRowsField,
  displacedRankingSeasons,
  fffIsWafBlock,
  parseFffKickoffMs,
  mergeFffMatchFields,
  sameFixtureTeams,
} = require('./lib/fff_sync_helpers');
const { AsyncLocalStorage } = require('node:async_hooks');

/**
 * Contexte d’un run de sync : compteurs HTTP (WAF), mode dry-run (aucune
 * écriture Firestore, diff loggé). Un store par run, même si l’instance
 * Cloud Run traite plusieurs requêtes en parallèle.
 */
const _runCtx = new AsyncLocalStorage();
function _ctx() {
  return _runCtx.getStore() || null;
}
function _isDryRun() {
  return _ctx()?.dryRun === true;
}

/**
 * Headers browser-like pour api-dofa.fff.fr.
 * Un UA custom (ex. DVCR-App/…) déclenche un 403 HTML (WAF / Akamai).
 */
const FFF_FETCH_HEADERS = {
  Accept: 'application/ld+json, application/json',
  'User-Agent':
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
  Origin: 'https://epreuves.fff.fr',
  Referer: 'https://epreuves.fff.fr/',
  'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
  'Sec-Fetch-Dest': 'empty',
  'Sec-Fetch-Mode': 'cors',
  'Sec-Fetch-Site': 'same-site',
};

const FFF_SYNC_REGION = 'europe-west1';
const FFF_SYNC_SCHEDULE_OPTS = {
  region: FFF_SYNC_REGION,
  timeZone: 'Europe/Paris',
  timeoutSeconds: 300,
  memory: '512MiB',
};

function _sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Fetch JSON DOFA. Soft-fail, pas de throw.
 * Backoff exponentiel sur réseau / 429 / 5xx ; WAF 403 : 1 seul retry
 * (depuis GCP le blocage est permanent, inutile de brûler 30 s par URL).
 */
async function _fffFetchJson(url, { attempts = 4 } = {}) {
  const ctx = _ctx();
  if (ctx?.wafBlocked) {
    return { ok: false, status: 403, data: null, url, waf: true, parseError: 'WAF FFF (run déjà bloqué)' };
  }
  let last = {
    ok: false,
    status: 0,
    data: null,
    url,
    parseError: 'no attempt',
  };
  for (let i = 0; i < attempts; i++) {
    let status = 0;
    let text = '';
    try {
      const res = await fetch(url, {
        headers: FFF_FETCH_HEADERS,
        signal: AbortSignal.timeout(20000),
      });
      status = res.status;
      text = await res.text();
    } catch (e) {
      last = { ok: false, status: 0, data: null, url, parseError: `Réseau : ${e?.message || e}` };
      if (i < attempts - 1) await _sleep(1000 * 2 ** i + Math.random() * 400);
      continue;
    }
    let data = null;
    let parseError = null;
    if (text) {
      try {
        data = JSON.parse(text);
      } catch (_) {
        const snippet = text.replace(/\s+/g, ' ').slice(0, 160);
        parseError =
          `Réponse non-JSON HTTP ${status} pour ${url} — ${snippet}`;
      }
    }
    const waf = fffIsWafBlock(status, text);
    last = {
      ok: status >= 200 && status < 300 && !parseError,
      status,
      data,
      url,
      parseError,
      waf,
    };
    if (last.ok) {
      if (ctx) ctx.fetchOk += 1;
      return last;
    }
    if (status === 404) break;
    if (waf && i >= 1) break;
    if (i < attempts - 1) await _sleep(1000 * 2 ** i + Math.random() * 400);
  }
  if (ctx) {
    ctx.fetchFail += 1;
    if (last.waf) {
      ctx.waf += 1;
      ctx.wafBlocked = true;
    }
    if (ctx.errors.length < 8) {
      ctx.errors.push(`HTTP ${last.status}${last.waf ? ' WAF' : ''} ${url.replace(FFF_BASE, '')}`);
    }
  }
  return last;
}

const FFF_SYNC_STATUS_DOC = 'fff_sync_status';

/** Trace lisible par l’app admin : dernier run par source + dernier succès. */
async function _recordSyncStatus(db, source, payload) {
  if (_isDryRun()) return;
  const now = Timestamp.now();
  const ok = payload.ok === true;
  try {
    await db.collection('app_config').doc(FFF_SYNC_STATUS_DOC).set(
      {
        [source]: { ...payload, at: now },
        lastAt: now,
        lastSource: source,
        lastOk: ok,
        ...(ok ? { lastOkAt: now, lastOkSource: source } : {}),
      },
      { merge: true },
    );
  } catch (e) {
    console.warn('fff_sync_status', e.message);
  }
}

/** Sync FFF autorisée ? (cron + manuel sauf force admin) */
async function _fffSyncGate(db, { force = false } = {}) {
  if (force) return { enabled: true };

  const [fffSnap, lifeSnap] = await Promise.all([
    db.collection('app_config').doc(FFF_CONFIG_DOC).get(),
    db.collection('app_config').doc(FFF_LIFECYCLE_DOC).get(),
  ]);
  const fffData = fffSnap.data() || {};
  const lifeData = lifeSnap.data() || {};

  if (fffData.fffSyncEnabled === false) {
    return {
      enabled: false,
      reason: 'Synchronisation FFF désactivée (app_config/fff_season.fffSyncEnabled)',
    };
  }
  if (lifeData.betweenSeasons === true) {
    return {
      enabled: false,
      reason: 'Fin de saison active (app_config/season_lifecycle.betweenSeasons)',
    };
  }
  return { enabled: true };
}

async function _runFffSyncCore(db, { force = false, dryRun = false, source = 'cloud' } = {}) {
  const gate = await _fffSyncGate(db, { force });
  if (!gate.enabled) {
    console.log(`FFF sync ignorée : ${gate.reason}`);
    return { skipped: true, reason: gate.reason };
  }
  const ctx = { dryRun, fetchOk: 0, fetchFail: 0, waf: 0, wafBlocked: false, errors: [] };
  return _runCtx.run(ctx, async () => {
    const startedAt = Date.now();
    // Sonde : depuis GCP le WAF FFF répond 403 à tout. On s’arrête net
    // (pas 30 s × 6 URLs) et on ne marque pas la sync comme faite.
    const cfg = await _loadFffSeasonConfig(db);
    const probe = await _fffFetchJson(
      fffPouleClassementUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp, { itemsPerPage: 1 }),
      { attempts: 2 },
    );
    if (!probe.ok && (probe.waf || probe.status === 403)) {
      const reason = 'waf_blocked';
      console.warn(`FFF sync (${source}) : API FFF bloquée (WAF HTTP 403) — aucune écriture`);
      await _recordSyncStatus(db, source, {
        ok: false,
        reason,
        httpStatus: probe.status,
        durationMs: Date.now() - startedAt,
      });
      return { skipped: false, blocked: true, reason, journee: 0, rankingTeams: 0, rankingWrites: 0 };
    }

    // Matchs 1ère → `matches`. Classement 1ère. R2 : ranking_r2 + matches_r2 (jamais `matches`).
    const r1Matches = await _syncMatches(db);
    const extraMatches = await _syncSedanExtraMatches(db);
    const classement = await _syncClassement(db);
    const classementR2 = await _syncClassementR2(db);
    const matchesR2 = await _syncMatchesR2(db);
    const sumStat = (k) =>
      (r1Matches[k] || 0) + (extraMatches[k] || 0) + (matchesR2[k] || 0);
    const result = {
      skipped: false,
      blocked: ctx.wafBlocked,
      dryRun,
      ...classement,
      rankingR2Skipped: !!classementR2.skipped,
      rankingR2Teams: classementR2.rankingTeams ?? 0,
      rankingR2Writes: classementR2.rankingWrites ?? 0,
      rankingR2Journee: classementR2.journee ?? 0,
      rankingR2Error: classementR2.error || null,
      matchesR2Skipped: !!matchesR2.skipped,
      matchesR2Written: matchesR2.written ?? 0,
      matchesWritten: sumStat('written'),
      matchesNew: sumStat('newDoc'),
      matchesUpdated: sumStat('updated'),
      matchesManualSkipped: sumStat('manual') + sumStat('manualTwin'),
      fetchOk: ctx.fetchOk,
      fetchFail: ctx.fetchFail,
      errors: ctx.errors,
    };
    const ok = ctx.fetchOk > 0 && !ctx.wafBlocked;
    await _recordSyncStatus(db, source, {
      ok,
      reason: ok ? (ctx.fetchFail ? 'partial' : 'ok') : 'fetch_failed',
      matchesWritten: result.matchesWritten,
      matchesNew: result.matchesNew,
      matchesUpdated: result.matchesUpdated,
      rankingJournee: result.journee ?? 0,
      rankingWrites: result.rankingWrites ?? 0,
      rankingR2Journee: result.rankingR2Journee,
      rankingR2Writes: result.rankingR2Writes,
      fetchFail: ctx.fetchFail,
      errors: ctx.errors,
      durationMs: Date.now() - startedAt,
    });
    // Ne marque la sync « faite » que si l’API a vraiment répondu : sinon le
    // téléphone admin (seule source non bloquée) ne relance jamais.
    if (ok && !dryRun) {
      await db.collection('app_config').doc('fff_daily_auto').set(
        {
          doneAt: Timestamp.now(),
          source: `fff_sync_core:${source}`,
        },
        { merge: true },
      );
    }
    return result;
  });
}

/** Courier PC (`scripts/run_fff_sync_now.js`). Pas une Cloud Function. */
exports.runFffCourier = _runFffSyncCore;

async function _runScheduledFffSync(label) {
  const db = getFirestore();
  const result = await _runFffSyncCore(db, { source: 'cloud' });
  if (!result.skipped) {
    console.log(`FFF sync terminé (${label})`, {
      blocked: !!result.blocked,
      journee: result.journee ?? 0,
      matchesWritten: result.matchesWritten ?? 0,
      rankingWrites: result.rankingWrites ?? 0,
      rankingR2Writes: result.rankingR2Writes ?? 0,
      matchesR2Written: result.matchesR2Written ?? 0,
      rankingR2Error: result.rankingR2Error ?? null,
    });
  } else {
    console.log(`FFF sync ignorée (${label}): ${result.reason}`);
  }
}

// Toutes les 2 h, Europe — us-central1 se fait souvent 403 par le WAF FFF.
exports.syncFffData = onSchedule(
  { schedule: 'every 2 hours', ...FFF_SYNC_SCHEDULE_OPTS },
  async () => {
    await _runScheduledFffSync('cron-2h');
  },
);

// Samedi / dimanche : scores FFF souvent publiés tard. GCP reste souvent 403.
exports.syncFffDataMatchNights = onSchedule(
  { schedule: '0 15,17,19,21,23 * * 0,6', ...FFF_SYNC_SCHEDULE_OPTS },
  async () => {
    await _runScheduledFffSync('match-night');
  },
);

// Matin : filet quotidien si le cron 2 h a été 403 la nuit.
exports.syncFffDataDailyMorning = onSchedule(
  { schedule: '0 8 * * *', ...FFF_SYNC_SCHEDULE_OPTS },
  async () => {
    await _runScheduledFffSync('daily-morning');
  },
);

/** Délai minimum entre deux sync FFF déclenchées depuis l’app (onglet Calendrier). */
const FFF_ON_DEMAND_COOLDOWN_MS = 15 * 60 * 1000;
const FFF_ON_DEMAND_DOC = 'fff_sync_on_demand';

// Sync à la demande (app — onglet Calendrier). Auth requise ; throttle global ~90 s.
exports.syncFffDataOnCalendarOpen = onCall({
  cors: true,
  region: [FFF_SYNC_REGION, 'us-central1'],
  timeoutSeconds: 300,
  memory: '512MiB',
}, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Connexion requise pour actualiser le calendrier');
  }
  const db = getFirestore();
  const now = Date.now();
  const throttleRef = db.collection('app_config').doc(FFF_ON_DEMAND_DOC);
  const throttleSnap = await throttleRef.get();
  const lastMs = throttleSnap.data()?.lastTriggeredAt?.toMillis?.() ?? 0;
  const elapsed = now - lastMs;
  if (elapsed < FFF_ON_DEMAND_COOLDOWN_MS) {
    return {
      success: true,
      skipped: true,
      reason: 'throttled',
      retryAfterSeconds: Math.ceil((FFF_ON_DEMAND_COOLDOWN_MS - elapsed) / 1000),
    };
  }

  const result = await _runFffSyncCore(db, { source: 'cloud' });
  if (!result.skipped) {
    await throttleRef.set(
      {
        lastTriggeredAt: Timestamp.now(),
        lastUid: request.auth.uid,
      },
      { merge: true },
    );
  }
  return {
    success: true,
    skipped: !!result.skipped,
    blocked: !!result.blocked,
    reason: result.reason ?? null,
    journee: result.journee ?? 0,
    rankingTeams: result.rankingTeams ?? 0,
    rankingWrites: result.rankingWrites ?? 0,
    matchesEnriched: result.matchesEnriched ?? 0,
  };
});

const FFF_COURIER_DOC = 'fff_ranking_courier';
const FFF_COURIER_THROTTLE_MS = 8 * 60 * 1000;

/**
 * Téléphone **admin** seulement : lit l’API FFF, pousse R1/R2.
 * Les supporters ne passent pas par là (volume de lectures).
 */
exports.ingestFffClassement = onCall({
  cors: true,
  region: [FFF_SYNC_REGION, 'us-central1'],
  timeoutSeconds: 60,
  memory: '256MiB',
}, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Connexion requise');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  if (!_isUserAdmin(userDoc)) {
    throw new HttpsError('permission-denied', 'Réservé admin');
  }
  const slot = request.data?.slot === 'r2' ? 'r2' : 'r1';
  const cfg = await _loadFffSeasonConfig(db);
  if (slot === 'r2' && !(Number(cfg.r2Cp) > 0)) {
    return { success: true, skipped: true, reason: 'r2_unwired', writes: 0 };
  }

  const members = sanitizeClassementMembers(request.data?.members);
  const picked = pickLatestCompleteClassementJournee(members);
  if (!picked.complete) {
    return {
      success: true,
      skipped: true,
      reason: 'incomplete',
      journee: picked.lastJournee,
      writes: 0,
    };
  }

  const force = request.data?.force === true;
  const throttleRef = db.collection('app_config').doc(FFF_COURIER_DOC);
  const throttleSnap = await throttleRef.get();
  const lastKey = slot === 'r2' ? 'r2LastOkAt' : 'r1LastOkAt';
  const lastMs = throttleSnap.data()?.[lastKey]?.toMillis?.() ?? 0;
  if (!force && Date.now() - lastMs < FFF_COURIER_THROTTLE_MS) {
    return {
      success: true,
      skipped: true,
      reason: 'throttled',
      journee: picked.lastJournee,
      writes: 0,
    };
  }

  const collectionName = slot === 'r2' ? 'ranking_r2' : 'ranking';
  const existingSnap = await db.collection(collectionName).get();
  const existingTeams = existingSnap.docs.map((d) => d.data()?.team);
  const incomingTeams = picked.members.map(
    (e) => e.equipe?.short_name || e.equipe?.nom || '',
  );
  if (!rankingTeamOverlapOk(existingTeams, incomingTeams)) {
    throw new HttpsError(
      'failed-precondition',
      'Classement refusé : poule différente de la table actuelle.',
    );
  }

  const logoMaps = emptyLogoMaps();
  mergeLogoMaps(logoMaps, collectLogosFromClassementMembers(picked.members));
  mergeLogoMaps(logoMaps, await _loadPersistedClubLogos(db));
  mergeLogoMaps(logoMaps, await _loadFirestoreTeamLogos(db));

  const writes = await _writeRankingCollection(
    db,
    collectionName,
    cfg.seasonLabel,
    picked.members,
    picked.lastJournee,
    logoMaps,
    {
      leagueLabel: slot === 'r2'
        ? cfg.r2CompetitionDisplayName
        : cfg.competitionDisplayName,
    },
  );

  if (slot === 'r1') {
    await db.collection('competition').doc('meta').set({
      journee: picked.lastJournee,
      fffSyncedAt: Timestamp.now(),
      rankingTeamCount: picked.members.length,
      rankingSource: 'fff_classement_journees',
    }, { merge: true });
  }

  await throttleRef.set(
    {
      [lastKey]: Timestamp.now(),
      [`${slot}Journee`]: picked.lastJournee,
      [`${slot}Writes`]: writes,
      [`${slot}Uid`]: request.auth.uid,
      updatedAt: Timestamp.now(),
    },
    { merge: true },
  );

  return {
    success: true,
    skipped: false,
    reason: 'fff',
    slot,
    journee: picked.lastJournee,
    teams: picked.members.length,
    writes,
  };
});

// Sync manuelle scores/classement (admin only). data.force=true pour ignorer la coupure.
// Région europe-west1 : alignée sur l’appel admin Flutter (fff_season_settings_panel).
exports.syncFffDataManual = onCall(
  { cors: true, region: 'europe-west1' },
  async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  if (!_isUserAdmin(userDoc)) {
    throw new HttpsError('permission-denied', 'Accès refusé');
  }
  // Admin panel : force par défaut pour ne pas bloquer sur betweenSeasons.
  const force = request.data?.force !== false;
  try {
    const result = await _runFffSyncCore(db, { force, source: 'cloud' });
    if (result.skipped) {
      throw new HttpsError(
        'failed-precondition',
        `${result.reason}. Pour forcer : call avec { "force": true }.`,
      );
    }
    if (result.blocked && !(result.matchesWritten > 0) && !(result.rankingTeams > 0)) {
      throw new HttpsError(
        'unavailable',
        'API FFF bloquée depuis Google Cloud (WAF HTTP 403) — rien n’a été modifié. ' +
        'Utilise « Synchroniser maintenant » dans Admin › Matchs depuis le téléphone admin.',
      );
    }
    await _logMockMatchCandidates(db);
    const rankingTeams = result.rankingTeams ?? 0;
    const rankingBlocked = !!result.error;
    const rankingR2Error = result.rankingR2Error || null;
    const rankingR2Teams = result.rankingR2Teams ?? 0;
    const rankingR2Writes = result.rankingR2Writes ?? 0;
    let warning = null;
    if (rankingBlocked) {
      warning =
        `Classement R1 FFF inaccessible (${result.error}) — matchs synchronisés si disponibles. ` +
        'Sur GCP c’est souvent le WAF (403). Relance depuis l’appareil staff ou run_fff_sync_now.js.';
    } else if (rankingR2Error) {
      warning =
        `Classement R1 OK (J${result.journee ?? 0}, ${rankingTeams} éq.) — R2 bloqué (${rankingR2Error}). ` +
        'Pas un ID oublié si 403 : WAF. Ouvre l’app staff ou le script local.';
    } else if (rankingTeams === 0) {
      warning =
        'Classement FFF vide (pré-saison) — matchs synchronisés si disponibles.';
    }
    return {
      success: true,
      journee: result.journee ?? 0,
      rankingTeams,
      rankingWrites: result.rankingWrites ?? 0,
      rankingR2Teams,
      rankingR2Writes,
      rankingR2Error,
      matchesEnriched: result.matchesEnriched ?? 0,
      rankingEmpty: rankingTeams === 0,
      rankingBlocked,
      warning,
    };
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    console.error('syncFffDataManual', e);
    throw new HttpsError(
      'internal',
      `Sync FFF échouée : ${e?.message || String(e)}`,
    );
  }
});

/**
 * Vérifie que l’API FFF répond pour la config saison (admin).
 * Ignore betweenSeasons / fffSyncEnabled — test pur de l’API + ids.
 * OK si les matchs répondent, même si le classement est vide (pré-saison).
 */
exports.testFffSeasonConfig = onCall(
  { cors: true, region: 'europe-west1' },
  async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  if (!_isUserAdmin(userDoc)) {
    throw new HttpsError('permission-denied', 'Accès refusé');
  }

  try {
    const cfg = await _loadFffSeasonConfig(db);
    const matchesUrl = fffPouleMatchsUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp);
    const rankingUrl = fffPouleClassementUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp);
    const calendrierUrl = fffPouleCalendrierUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp);

    const [matches, ranking, calendrier] = await Promise.all([
      _fffFetchJson(matchesUrl),
      _fffFetchJson(rankingUrl),
      _fffFetchJson(calendrierUrl),
    ]);

    const matchMembers = matches.data?.['hydra:member'] ?? [];
    const matchTotal = matches.data?.['hydra:totalItems'] ?? matchMembers.length;
    const rankingMembers = ranking.data?.['hydra:member'] ?? [];
    const rankingTotal =
      ranking.data?.['hydra:totalItems'] ?? rankingMembers.length;

    const calMembers = calendrier.data?.['hydra:member'] ?? [];
    const calTotal = calendrier.data?.['hydra:totalItems'] ?? calMembers.length;
    const matchesOk = matches.ok;
    const rankingOk = ranking.ok;
    const calendrierOk = calendrier.ok;
    // Pré-saison / WAF : classement 403 ou vide — OK si les matchs répondent.
    const ok = matchesOk;

    let message;
    if (!matchesOk && !rankingOk) {
      message =
        `API FFF inaccessible — matchs HTTP ${matches.status}, classement HTTP ${ranking.status}` +
        (matches.parseError ? ` (${matches.parseError.slice(0, 80)})` : '');
    } else if (!matchesOk) {
      message =
        matches.parseError ||
        `Matchs HTTP ${matches.status} (${matchesUrl})`;
    } else if (!rankingOk) {
      message =
        `API OK — ${matchTotal} match(s) ; classement R1 ${fffRankingHttpHint(ranking.status)}`;
    } else if (matchTotal === 0 && rankingTotal === 0) {
      message =
        'API OK mais aucun match ni classement (vérifier competitionId / phase / poule)';
    } else if (rankingTotal === 0) {
      message =
        `API OK — ${matchTotal} match(s), classement vide (pré-saison)`;
    } else {
      message =
        `API OK — ${rankingTotal} équipe(s) au classement, ${matchTotal} match(s)` +
        (calendrierOk ? `, ${calTotal} au calendrier (prochaine journée)` : '');
    }

    let r2 = null;
    if (cfg.r2Cp > 0) {
      const r2RankingUrl = fffPouleClassementUrl(
        FFF_BASE, cfg.r2Cp, cfg.r2Ph, cfg.r2Gp,
      );
      const r2MatchesUrl = fffPouleMatchsUrl(
        FFF_BASE, cfg.r2Cp, cfg.r2Ph, cfg.r2Gp,
      );
      const r2CalendrierUrl = fffPouleCalendrierUrl(
        FFF_BASE, cfg.r2Cp, cfg.r2Ph, cfg.r2Gp,
      );
      const [r2Ranking, r2Matches, r2Cal] = await Promise.all([
        _fffFetchJson(r2RankingUrl),
        _fffFetchJson(r2MatchesUrl),
        _fffFetchJson(r2CalendrierUrl),
      ]);
      const r2Members = r2Ranking.data?.['hydra:member'] ?? [];
      const r2Total =
        r2Ranking.data?.['hydra:totalItems'] ?? r2Members.length;
      const r2MatchMembers = r2Matches.data?.['hydra:member'] ?? [];
      const r2MatchTotal =
        r2Matches.data?.['hydra:totalItems'] ?? r2MatchMembers.length;
      r2 = {
        competitionId: cfg.r2Cp,
        phaseId: cfg.r2Ph,
        pouleId: cfg.r2Gp,
        rankingOk: r2Ranking.ok,
        rankingStatus: r2Ranking.status,
        rankingTotal: r2Total,
        rankingUrl: r2RankingUrl,
        matchesOk: r2Matches.ok,
        matchesStatus: r2Matches.status,
        matchTotal: r2MatchTotal,
        matchesUrl: r2MatchesUrl,
        calendrierOk: r2Cal.ok,
        calendrierUrl: r2CalendrierUrl,
      };
      if (!r2Ranking.ok) {
        message += ` · R2 classement ${fffRankingHttpHint(r2Ranking.status)}`;
      } else {
        message += ` · R2 ${r2Total} ligne(s) classement`;
      }
      if (!r2Matches.ok) {
        message += ` · R2 calendrier HTTP ${r2Matches.status}`;
      } else {
        message += ` · R2 ${r2MatchTotal} match(s) → matches_r2`;
      }
    } else {
      message +=
        ' · R2 ids absents (anormal : défaut 449972 — plutôt WAF / sync que ID oublié)';
    }

    return {
      ok,
      seasonLabel: cfg.seasonLabel,
      competitionDisplayName: cfg.competitionDisplayName,
      competitionId: cfg.cp,
      phaseId: cfg.ph,
      pouleId: cfg.gp,
      teamCount: rankingMembers.length,
      rankingTotal,
      matchCount: matchMembers.length,
      matchTotal,
      rankingEmpty: rankingOk && rankingTotal === 0,
      rankingBlocked: matchesOk && !rankingOk,
      matchesStatus: matches.status,
      rankingStatus: ranking.status,
      matchesUrl,
      rankingUrl,
      url: rankingUrl,
      message,
      r2,
      warning: matchesOk && !rankingOk
        ? `Classement FFF inaccessible (HTTP ${ranking.status}) — matchs OK.`
        : null,
    };
  } catch (e) {
    console.error('testFffSeasonConfig', e);
    throw new HttpsError(
      'failed-precondition',
      `Test FFF échoué : ${e?.message || String(e)}`,
    );
  }
});

/**
 * Copie le classement club (`ranking`) vers `ranking_archive/{seasonLabel}`
 * (snapshot : rows[] + leagueLabel). Ne supprime pas `ranking`.
 * Admin uniquement — avant changement d’ids FFF / nouvelle saison.
 */
exports.archiveClubRankingSeason = onCall({ cors: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  if (!_isUserAdmin(userDoc)) {
    throw new HttpsError('permission-denied', 'Accès refusé');
  }

  const cfg = await _loadFffSeasonConfig(db);
  const raw = request.data && request.data.seasonLabel;
  const seasonLabel = (raw && String(raw).trim()) || cfg.seasonLabel;

  const archRef = db.collection('ranking_archive').doc(seasonLabel);
  const existing = await archRef.get();
  if (existing.exists) {
    throw new HttpsError(
      'already-exists',
      `Une archive existe déjà pour « ${seasonLabel} »`,
    );
  }

  const rankingSnap = await db.collection('ranking').get();
  const rows = [];
  for (const doc of rankingSnap.docs) {
    const d = doc.data() || {};
    rows.push({
      position: d.position ?? 0,
      team: d.team ?? '',
      logo: d.logo ?? null,
      mj: d.mj ?? 0,
      v: d.v ?? 0,
      n: d.n ?? 0,
      d: d.d ?? 0,
      bf: d.bf ?? 0,
      bc: d.bc ?? 0,
      pts: d.pts ?? 0,
      forme: d.forme ?? '',
    });
  }
  rows.sort((a, b) => (a.position || 999) - (b.position || 999));

  await archRef.set({
    seasonLabel,
    leagueLabel: cfg.competitionDisplayName,
    archivedAt: Timestamp.now(),
    rows,
  });

  return { ok: true, seasonLabel, teamCount: rows.length };
});

/**
 * Remet le classement club (`ranking`) à 0 pts / 0 matchs pour chaque équipe.
 * Conserve équipe, logo, position, saison. La prochaine sync FFF (`_syncClassement`)
 * réécrit le vrai classement depuis l’API (overwrite + purge des lignes orphelines).
 * Admin uniquement — typiquement après archivage / avant nouvelle saison.
 */
exports.resetClubRankingToZero = onCall({ cors: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié');
  }
  const db = getFirestore();
  const userDoc = await db.collection('users').doc(request.auth.uid).get();
  if (!_isUserAdmin(userDoc)) {
    throw new HttpsError('permission-denied', 'Accès refusé');
  }

  const cfg = await _loadFffSeasonConfig(db);
  const rankingSnap = await db.collection('ranking').get();
  if (rankingSnap.empty) {
    return { ok: true, teamCount: 0, seasonLabel: cfg.seasonLabel };
  }

  const batch = db.batch();
  const now = Timestamp.now();
  for (const doc of rankingSnap.docs) {
    const d = doc.data() || {};
    batch.set(doc.ref, {
      season: d.season || cfg.seasonLabel,
      position: d.position ?? 0,
      team: d.team ?? '',
      logo: d.logo ?? null,
      mj: 0,
      v: 0,
      n: 0,
      d: 0,
      bf: 0,
      bc: 0,
      pts: 0,
      forme: '',
      journee: 0,
      updatedAt: now,
      rankingSource: 'reset_zero',
    });
  }
  await batch.commit();

  await db.collection('competition').doc('meta').set({
    journee: 0,
    rankingTeamCount: rankingSnap.size,
    rankingSource: 'reset_zero',
    rankingResetAt: now,
  }, { merge: true });

  console.log(`Classement remis à 0 : ${rankingSnap.size} équipe(s)`);
  return { ok: true, teamCount: rankingSnap.size, seasonLabel: cfg.seasonLabel };
});

// ── Fiches `matches` sans fffId ni manual:true : signalées, jamais supprimées ──
// (une fiche staff sans le flag pouvait être effacée à chaque sync manuelle).
async function _logMockMatchCandidates(db) {
  const snap = await db.collection('matches').get();
  const ids = [];
  for (const doc of snap.docs) {
    const data = doc.data();
    if (!data.fffId && data.manual !== true) ids.push(doc.id);
  }
  if (ids.length) {
    console.warn(`matches sans fffId ni manual (non supprimés) : ${ids.length}`, ids.slice(0, 20));
  }
}

// Fenêtre Firestore pour les matchs : passés récents (scores) + à venir (calendrier).
const FFF_SYNC_PAST_DAYS = 21;
const FFF_SYNC_FUTURE_DAYS = 120;
const FFF_RANK_ENRICH_FUTURE_DAYS = 60;

/** Lit tout le classement FFF (pagination Hydra) et ne garde que la dernière journée. */
async function _fetchFffClassementLatestMembers(cfg) {
  let url = fffPouleClassementUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp, {
    itemsPerPage: FFF_MATCH_PAGE_SIZE,
  });
  const all = [];
  while (url) {
    let fetched;
    try {
      fetched = await _fffFetchJson(url);
    } catch (e) {
      console.error('Classement parse', e.message);
      if (all.length) break;
      return { members: [], lastJournee: 0, httpError: e.message };
    }
    if (!fetched.ok) {
      console.error(
        'Classement HTTP',
        fetched.status,
        url,
        fetched.parseError || '',
      );
      if (all.length) {
        console.warn(
          'Classement : page suivante en échec, on utilise',
          all.length,
          'ligne(s) déjà lues',
        );
        break;
      }
      return {
        members: [],
        lastJournee: 0,
        httpError: fetched.parseError || fetched.status,
      };
    }
    all.push(...(fetched.data?.['hydra:member'] ?? []));
    url = fffHydraNext(fetched.data?.['hydra:view']?.['hydra:next'], FFF_HOST);
  }
  if (!all.length) return { members: [], lastJournee: 0 };

  const picked = pickLatestCompleteClassementJournee(all);
  if (!picked.complete) {
    console.warn(
      'Classement FFF incomplet',
      `${picked.members.length} ligne(s) J${picked.lastJournee} — pas d’écrasement poule`,
    );
  }
  return picked;
}

function _matchBelongsToFffSeason(data, seasonLabel) {
  const fs = (data.fffSeason ?? '').toString().trim();
  if (fs) return fs === seasonLabel;
  return true;
}

const FFF_CLUB_LOGOS_COL = 'fff_club_logos';

function _putTeamLogo(maps, team, logo) {
  const t = (team || '').trim().toUpperCase();
  const u = fffLogoString(logo);
  if (!t || !u) return;
  maps.byTeam.set(t, u);
}

async function _loadPersistedClubLogos(db) {
  const maps = emptyLogoMaps();
  try {
    const snap = await db.collection(FFF_CLUB_LOGOS_COL).get();
    for (const doc of snap.docs) {
      const d = doc.data() || {};
      const logo = fffLogoString(d.logo);
      const clNo = Number(doc.id) || Number(d.clNo) || 0;
      if (clNo && logo) maps.byClNo.set(clNo, logo);
      _putTeamLogo(maps, d.shortName || d.team, logo);
    }
  } catch (e) {
    console.warn('fff_club_logos lecture', e.message);
  }
  return maps;
}

async function _loadFirestoreTeamLogos(db) {
  const maps = emptyLogoMaps();
  try {
    const [r1, r2, matches] = await Promise.all([
      db.collection('ranking').get(),
      db.collection('ranking_r2').get(),
      db.collection('matches').orderBy('date', 'desc').limit(200).get(),
    ]);
    for (const doc of [...r1.docs, ...r2.docs]) {
      const d = doc.data() || {};
      _putTeamLogo(maps, d.team, d.logo);
    }
    for (const doc of matches.docs) {
      const d = doc.data() || {};
      _putTeamLogo(maps, d.team1, d.logo1);
      _putTeamLogo(maps, d.team2, d.logo2);
    }
  } catch (e) {
    console.warn('Cache logos ranking/matches', e.message);
  }
  return maps;
}

async function _fetchFffPouleMatchLogos(cfg) {
  let url = fffPouleMatchsUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp, {
    itemsPerPage: 100,
  });
  const all = [];
  let pages = 0;
  while (url && pages < 4) {
    const fetched = await _fffFetchJson(url);
    if (!fetched.ok) {
      console.warn('Logos matchs FFF HTTP', fetched.status, url);
      break;
    }
    all.push(...(fetched.data?.['hydra:member'] ?? []));
    url = fffHydraNext(fetched.data?.['hydra:view']?.['hydra:next'], FFF_HOST);
    pages += 1;
  }
  return collectLogosFromMatchMembers(all);
}

async function _fetchFffClubLogo(clNo) {
  const fetched = await _fffFetchJson(`${FFF_BASE}/clubs/${clNo}`);
  if (!fetched.ok) return null;
  return fffLogoString(fetched.data?.logo);
}

async function _persistClubLogos(db, members, maps) {
  const batch = db.batch();
  let n = 0;
  for (const entry of members) {
    const clNo = fffClubNo(entry.equipe);
    const logo = rankingLogoForEntry(entry, maps);
    if (!clNo || !logo) continue;
    const name = (entry.equipe?.short_name ?? entry.equipe?.nom ?? '').trim();
    batch.set(
      db.collection(FFF_CLUB_LOGOS_COL).doc(String(clNo)),
      {
        clNo,
        logo,
        shortName: name,
        updatedAt: Timestamp.now(),
      },
      { merge: true },
    );
    n += 1;
  }
  if (n > 0 && !_isDryRun()) await batch.commit();
}

/** Cache écussons : classement (souvent vide) + Firestore + matchs poule + /clubs/{cl_no}. */
async function _buildRankingLogoMaps(db, fffCfg, members) {
  const maps = emptyLogoMaps();
  mergeLogoMaps(maps, collectLogosFromClassementMembers(members));
  mergeLogoMaps(maps, await _loadPersistedClubLogos(db));
  mergeLogoMaps(maps, await _loadFirestoreTeamLogos(db));
  if (membersMissingLogo(members, maps).length) {
    mergeLogoMaps(maps, await _fetchFffPouleMatchLogos(fffCfg));
  }
  for (const entry of membersMissingLogo(members, maps)) {
    const clNo = fffClubNo(entry.equipe);
    if (!clNo) continue;
    const logo = await _fetchFffClubLogo(clNo);
    if (!logo) continue;
    maps.byClNo.set(clNo, logo);
    const name = (entry.equipe?.short_name ?? entry.equipe?.nom ?? '').trim().toUpperCase();
    if (name) maps.byTeam.set(name, logo);
  }
  await _persistClubLogos(db, members, maps);
  return maps;
}

/**
 * Avant d'écraser le tableau live, copie une autre saison dans
 * `ranking_archive/{saison}` (`rows` ou `rowsR2`). Un tableau déjà
 * stocké pour cette compétition n'est jamais remplacé.
 */
async function _keepDisplacedRankingSeasons(db, collectionName, seasonLabel, leagueLabel, existingSnap) {
  const archiveCol = rankingArchiveCollection(collectionName);
  const rowsField = rankingArchiveRowsField(collectionName);
  if (!archiveCol || !rowsField) return;
  const isR2 = rowsField === 'rowsR2';
  const plain = existingSnap.docs.map((doc) => doc.data() || {});
  const seasons = displacedRankingSeasons(plain, seasonLabel);
  for (const season of seasons) {
    const ref = db.collection(archiveCol).doc(season);
    const existing = await ref.get();
    const prev = existing.data() || {};
    const already = prev[rowsField];
    if (Array.isArray(already) && already.length >= 8) continue;
    const rows = plain
      .filter((d) => fffSeasonLabel(d.season) === season)
      .map((d) => ({
        position: d.position ?? 0,
        team: d.team ?? '',
        logo: d.logo ?? null,
        mj: d.mj ?? 0,
        v: d.v ?? 0,
        n: d.n ?? 0,
        d: d.d ?? 0,
        bf: d.bf ?? 0,
        bc: d.bc ?? 0,
        pts: d.pts ?? 0,
        forme: d.forme ?? '',
        journee: d.journee ?? 0,
      }))
      .sort((a, b) => (a.position || 999) - (b.position || 999));
    const journee = rows.reduce((m, r) => Math.max(m, Number(r.journee) || 0), 0);
    if (_isDryRun()) {
      console.log(`[dry-run] conserve ${archiveCol}/${season}.${rowsField} (${rows.length} lignes, J${journee})`);
      continue;
    }
    const patch = {
      seasonLabel: season,
      rankingSource: 'fff_classement_journees',
      [rowsField]: rows,
      [isR2 ? 'journeeR2' : 'journee']: journee,
      [isR2 ? 'leagueLabelR2' : 'leagueLabel']:
        leagueLabel || (isR2 ? 'Régional 2' : 'Régional 1'),
    };
    if (!prev.archivedAt) patch.archivedAt = Timestamp.now();
    await ref.set(patch, { merge: true });
    console.log(`Classement ${season} conservé → ${archiveCol}/${season}.${rowsField}`);
  }
}

/** Écrit un classement FFF dans une collection dédiée (R1 → ranking, R2 → ranking_r2). */
async function _writeRankingCollection(db, collectionName, seasonLabel, members, lastJournee, logoMaps, options = {}) {
  const maps = logoMaps || emptyLogoMaps();
  const existingSnap = await db.collection(collectionName).get();
  await _keepDisplacedRankingSeasons(
    db,
    collectionName,
    seasonLabel,
    options.leagueLabel,
    existingSnap,
  );
  const existingById = new Map(existingSnap.docs.map((d) => [d.id, d]));
  const deleteLeftovers = options.deleteLeftovers !== false
    && rankingWriteShouldDeleteLeftovers(members.length);

  const batch = db.batch();
  let rankingWrites = 0;

  for (const entry of members) {
    const teamName = entry.equipe?.short_name ?? entry.equipe?.nom ?? '';
    const mj       = entry.total_games_count ?? 0;

    const docId = `pos_${entry.rank}`;
    const prev = existingById.get(docId)?.data();
    const resolvedLogo =
      rankingLogoForEntry(entry, maps) ??
      fffLogoString(entry.equipe?.club?.logo) ??
      fffLogoString(entry.equipe?.logo) ??
      fffLogoString(prev?.logo) ??
      null;

    const row = {
      season:    seasonLabel,
      position:  entry.rank ?? 0,
      team:      teamName,
      logo:      resolvedLogo,
      mj,
      v:         entry.won_games_count  ?? 0,
      n:         entry.draw_games_count ?? 0,
      d:         entry.lost_games_count ?? 0,
      bf:        entry.goals_for_count     ?? 0,
      bc:        entry.goals_against_count ?? 0,
      pts:       entry.point_count ?? 0,
      forme:     entry.forme ?? '',
      journee:   entry.cj_no ?? lastJournee,
    };

    if (prev && rankingRowEquals(prev, row)) {
      existingById.delete(docId);
      continue;
    }

    batch.set(db.collection(collectionName).doc(docId), {
      ...row,
      updatedAt: Timestamp.now(),
    });
    existingById.delete(docId);
    rankingWrites += 1;
  }

  if (deleteLeftovers) {
    for (const leftover of existingById.values()) {
      batch.delete(leftover.ref);
      rankingWrites += 1;
    }
  } else if (existingById.size) {
    console.warn(
      `${collectionName} : ${members.length} ligne(s) FFF, leftovers non supprimés (${existingById.size})`,
    );
  }

  if (rankingWrites > 0) {
    if (_isDryRun()) {
      console.log(`[dry-run] ${collectionName} : ${rankingWrites} ligne(s) à écrire (J${lastJournee})`);
    } else {
      // Batch unique = tout le classement de la journée ou rien.
      await batch.commit();
    }
  }
  return rankingWrites;
}

// ── Sync classement FFF → collection "ranking" (1ère / R1 uniquement) ─────────
async function _syncClassement(db) {
  const cfg = await _loadFffSeasonConfig(db);
  const { members, lastJournee, httpError, complete } = await _fetchFffClassementLatestMembers(cfg);
  if (httpError) {
    return { journee: 0, rankingTeams: 0, rankingWrites: 0, matchesEnriched: 0, error: httpError };
  }
  if (!members.length) {
    console.warn('Classement FFF vide');
    return { journee: 0, rankingTeams: 0, rankingWrites: 0, matchesEnriched: 0 };
  }
  if (complete === false) {
    console.warn(
      `Classement FFF incomplet (${members.length} ligne(s)) — table ranking inchangée`,
    );
    return {
      journee: lastJournee,
      rankingTeams: members.length,
      rankingWrites: 0,
      matchesEnriched: 0,
      incomplete: true,
    };
  }

  const logoMaps = await _buildRankingLogoMaps(db, cfg, members);
  const rankingWrites = await _writeRankingCollection(
    db,
    'ranking',
    cfg.seasonLabel,
    members,
    lastJournee,
    logoMaps,
    { leagueLabel: cfg.competitionDisplayName },
  );

  const metaRef = db.collection('competition').doc('meta');
  if (!_isDryRun()) {
    await metaRef.set({
      journee: lastJournee,
      fffSyncedAt: Timestamp.now(),
      rankingTeamCount: members.length,
      rankingSource: 'fff_classement_journees',
    }, { merge: true });
  }

  console.log(`Classement : ${members.length} équipes, J${lastJournee}, ${rankingWrites} écriture(s)`);

  // ── Enrichit les matchs avec rank depuis le classement ────────────────────
  const rankByTeam = {};
  for (const entry of members) {
    const shortName = (entry.equipe?.short_name ?? '').trim().toUpperCase();
    const fullName  = (entry.equipe?.nom ?? '').trim().toUpperCase();
    const abbr      = (entry.equipe?.abbreviation ?? '').trim().toUpperCase();
    const val = {
      rank: String(entry.rank ?? ''),
      form: (entry.forme ?? '').toUpperCase(),
    };
    if (shortName) rankByTeam[shortName] = val;
    if (fullName && fullName !== shortName) rankByTeam[fullName] = val;
    if (abbr && abbr !== shortName) rankByTeam[abbr] = val;
  }

  function findRank(teamName) {
    const t = teamName.trim().toUpperCase();
    if (!t) return null;
    if (rankByTeam[t]) return rankByTeam[t];
    for (const [key, val] of Object.entries(rankByTeam)) {
      if (t.includes(key) || key.includes(t)) return val;
    }
    const tWords = t.split(/[\s\-\.]+/).filter(w => w.length > 3);
    for (const [key, val] of Object.entries(rankByTeam)) {
      const kWords = key.split(/[\s\-\.]+/).filter(w => w.length > 3);
      if (tWords.some(w => kWords.includes(w))) return val;
    }
    return null;
  }

  const matchesSnap = await db.collection('matches').get();

  const nowMs = Date.now();
  const enrichPastMs = nowMs - FFF_SYNC_PAST_DAYS * 86400000;
  const enrichUntilMs = nowMs + FFF_RANK_ENRICH_FUTURE_DAYS * 86400000;
  const matchBatch = db.batch();
  let enriched = 0;
  let enrichSkipped = 0;
  for (const doc of matchesSnap.docs) {
    const d = doc.data();
    if (!_matchBelongsToFffSeason(d, cfg.seasonLabel)) {
      enrichSkipped += 1;
      continue;
    }
    const matchMs = d.date?.toMillis?.() ?? 0;
    if (matchMs < enrichPastMs || matchMs > enrichUntilMs) {
      enrichSkipped += 1;
      continue;
    }
    const status = d.status ?? 'upcoming';
    if (status !== 'upcoming' && status !== 'finished') {
      enrichSkipped += 1;
      continue;
    }
    const r1 = findRank(d.team1 ?? '');
    const r2 = findRank(d.team2 ?? '');
    if (!r1 && !r2) continue;
    const update = {};
    if (r1 && (d.rank1 !== r1.rank || d.form1 !== r1.form)) {
      update.rank1 = r1.rank;
      update.form1 = r1.form;
    }
    if (r2 && (d.rank2 !== r2.rank || d.form2 !== r2.form)) {
      update.rank2 = r2.rank;
      update.form2 = r2.form;
    }
    if (Object.keys(update).length === 0) {
      enrichSkipped += 1;
      continue;
    }
    matchBatch.update(doc.ref, update);
    enriched += 1;
  }
  if (enriched > 0 && !_isDryRun()) await matchBatch.commit();
  console.log(
    `Matchs enrichis rank/form : ${enriched} écrit(s), ${enrichSkipped} ignoré(s)`,
  );

  return {
    journee: lastJournee,
    rankingTeams: members.length,
    rankingWrites,
    matchesEnriched: enriched,
  };
}

/**
 * Classement Régional 2 (équipe réserve) → `ranking_r2` seulement.
 * Calendrier R2 → `_syncMatchesR2` / `matches_r2`. Jamais `matches` ni enrichissement 1ère.
 */
async function _syncClassementR2(db) {
  const cfg = await _loadFffSeasonConfig(db);
  if (!cfg.r2Cp) {
    console.log('Classement R2 ignoré : fffR2CompetitionId absent (défaut 449972)');
    return { skipped: true, rankingTeams: 0, rankingWrites: 0 };
  }
  const r2Cfg = { cp: cfg.r2Cp, ph: cfg.r2Ph, gp: cfg.r2Gp };
  const { members, lastJournee, httpError, complete } = await _fetchFffClassementLatestMembers(r2Cfg);
  if (httpError) {
    console.error('Classement R2 FFF', httpError);
    return { skipped: false, rankingTeams: 0, rankingWrites: 0, error: httpError };
  }
  if (!members.length) {
    console.warn('Classement R2 FFF vide');
    return { skipped: false, rankingTeams: 0, rankingWrites: 0 };
  }
  if (complete === false) {
    console.warn(
      `Classement R2 FFF incomplet (${members.length} ligne(s)) — ranking_r2 inchangé`,
    );
    return { skipped: false, rankingTeams: members.length, rankingWrites: 0, incomplete: true };
  }
  const logoMaps = await _buildRankingLogoMaps(db, r2Cfg, members);
  const rankingWrites = await _writeRankingCollection(
    db,
    'ranking_r2',
    cfg.seasonLabel,
    members,
    lastJournee,
    logoMaps,
    { leagueLabel: cfg.r2CompetitionDisplayName },
  );
  console.log(
    `Classement R2 : ${members.length} équipes, J${lastJournee}, ${rankingWrites} écriture(s)`,
  );
  return { skipped: false, journee: lastJournee, rankingTeams: members.length, rankingWrites };
}

// ── Sync matchs FFF → collection "matches" (toute la poule, pas seulement Sedan) ─
async function _syncMatches(db) {
  const cfg = await _loadFffSeasonConfig(db);
  return _syncMatchPages(db, cfg, 'matches', { logLabel: 'FFF matchs' });
}

/**
 * Coupes + amicaux de la 1ère Sedan (cl_no DOFA), depuis `/clubs/{id}/matchs`.
 * Pas les jeunes, pas la R2, pas Torcy Sedan Olympique.
 */
async function _syncSedanExtraMatches(db) {
  const cfg = await _loadFffSeasonConfig(db);
  const clNo = resolveCssaDofaClubNo(cfg.clubNo);
  let url = fffClubMatchsUrl(FFF_BASE, clNo, { itemsPerPage: FFF_MATCH_PAGE_SIZE });
  const seenIds = new Set();
  const stats = { written: 0, newDoc: 0, updated: 0, skipped: 0, manual: 0, manualTwin: 0 };
  while (url) {
    const fetched = await _fffFetchJson(url);
    if (!fetched.ok) {
      console.error('FFF coupes/amicaux HTTP', fetched.status, url);
      break;
    }
    for (const m of fetched.data?.['hydra:member'] ?? []) {
      if (!isSeniorFirstTeamClubMatch(m, clNo) || !isFffCupOrFriendly(m)) {
        stats.skipped += 1;
        continue;
      }
      const label = fffCompetitionDisplayName(m);
      const extraCfg = { ...cfg, competitionDisplayName: label };
      const cup = fffCompetitionType(m) === 'CP';
      const r = await _writeMatch(db, m, seenIds, extraCfg, {
        collection: 'matches',
        setBenevoleType: cup,
        sedanOnly: false,
        benevoleType: cup ? 'Coupe' : undefined,
      });
      if (r.written) stats.written += 1;
      if (r.reason === 'new') stats.newDoc += 1;
      if (r.reason === 'updated') stats.updated += 1;
      if (r.reason === 'manual') stats.manual += 1;
      if (r.reason === 'manual-twin') stats.manualTwin += 1;
    }
    url = fffHydraNext(fetched.data?.['hydra:view']?.['hydra:next'], FFF_HOST);
  }
  console.log(
    `FFF coupes/amicaux 1ère : ${stats.written} écrit(s) ` +
    `(${stats.newDoc} nouveau(x), ${stats.updated} modif(s)), ` +
    `${stats.manualTwin} doublon(s) manuel(s) évité(s)`,
  );
  return stats;
}

/**
 * Calendrier Régional 2 (réserve) → `matches_r2` uniquement.
 * N’écrit jamais dans `matches` (accueil / admin 1ère).
 */
async function _syncMatchesR2(db) {
  const cfg = await _loadFffSeasonConfig(db);
  if (!cfg.r2Cp) {
    console.log('Calendrier R2 ignoré : fffR2CompetitionId absent (défaut 449972)');
    return { skipped: true, written: 0 };
  }
  const r2Cfg = {
    ...cfg,
    cp: cfg.r2Cp,
    ph: cfg.r2Ph,
    gp: cfg.r2Gp,
    competitionDisplayName: cfg.r2CompetitionDisplayName,
    matchDocIdPrefix: 'fff_r2_',
  };
  const stats = await _syncMatchPages(db, r2Cfg, 'matches_r2', {
    logLabel: 'FFF matchs R2',
    setBenevoleType: false,
    sedanOnly: true,
    benevoleType: 'Réserve',
  });
  const pruned = await _pruneNonSedanMatches(db, 'matches_r2');
  return { skipped: false, ...stats, pruned };
}

async function _pruneNonSedanMatches(db, collection) {
  const snap = await db.collection(collection).get();
  if (snap.empty) return 0;
  const batch = db.batch();
  let n = 0;
  for (const doc of snap.docs) {
    const d = doc.data() || {};
    if (d.manual === true) continue;
    if (isSedanCssaMatch(d.team1, d.team2)) continue;
    batch.delete(doc.ref);
    n += 1;
  }
  if (n > 0) {
    if (_isDryRun()) {
      console.log(`[dry-run] ${collection} : ${n} fiche(s) hors Sedan seraient retirée(s)`);
    } else {
      await batch.commit();
      console.log(`${collection} : ${n} fiche(s) hors Sedan retirée(s)`);
    }
  }
  return n;
}

async function _fetchAllHydraMembers(startUrl, logLabel) {
  let fetched;
  try {
    fetched = await _fffFetchJson(startUrl);
  } catch (e) {
    console.error(`${logLabel} parse`, e.message);
    return [];
  }
  if (!fetched.ok) {
    console.error(
      `${logLabel} HTTP`,
      fetched.status,
      startUrl,
      fetched.parseError || '',
    );
    return [];
  }
  const out = [...(fetched.data?.['hydra:member'] ?? [])];
  const lastPage = fffHydraLastPage(fetched.data);
  if (lastPage > 1) {
    const urls = [];
    for (let p = 2; p <= Math.min(lastPage, 40); p += 1) {
      urls.push(fffUrlWithPage(startUrl, p));
    }
    const pages = await Promise.all(urls.map((u) => _fffFetchJson(u)));
    for (let i = 0; i < pages.length; i += 1) {
      const page = pages[i];
      if (!page.ok) {
        console.error(
          `${logLabel} HTTP`,
          page.status,
          urls[i],
          page.parseError || '',
        );
        continue;
      }
      out.push(...(page.data?.['hydra:member'] ?? []));
    }
    return out;
  }

  let url = fffHydraNext(fetched.data?.['hydra:view']?.['hydra:next'], FFF_HOST);
  while (url) {
    try {
      fetched = await _fffFetchJson(url);
    } catch (e) {
      console.error(`${logLabel} parse`, e.message);
      break;
    }
    if (!fetched.ok) {
      console.error(
        `${logLabel} HTTP`,
        fetched.status,
        url,
        fetched.parseError || '',
      );
      break;
    }
    out.push(...(fetched.data?.['hydra:member'] ?? []));
    url = fffHydraNext(fetched.data?.['hydra:view']?.['hydra:next'], FFF_HOST);
  }
  return out;
}

async function _collectPouleMatchMembers(startUrls, logLabel) {
  const byId = new Map();
  for (const start of startUrls) {
    const members = await _fetchAllHydraMembers(start, logLabel);
    for (const m of members) {
      const id = m && m.ma_no;
      if (id == null || id === '') continue;
      const key = String(id);
      const prev = byId.get(key);
      if (!prev || (fffMatchHasPublishedScore(m) && !fffMatchHasPublishedScore(prev))) {
        byId.set(key, m);
      }
    }
  }
  return [...byId.values()].sort(prioritizeFffMatchesForSync);
}

async function _syncMatchPages(db, cfg, collection, options = {}) {
  const seenIds = new Set();
  const stats = {
    written: 0, newDoc: 0, updated: 0, unchanged: 0, frozen: 0, manual: 0, manualTwin: 0,
  };
  const logLabel = options.logLabel || 'FFF matchs';

  const startUrls = [
    fffPouleMatchsUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp, {
      itemsPerPage: FFF_MATCH_PAGE_SIZE,
    }),
    fffPouleCalendrierUrl(FFF_BASE, cfg.cp, cfg.ph, cfg.gp),
  ];

  const members = await _collectPouleMatchMembers(startUrls, logLabel);
  for (const m of members) {
    const r = await _writeMatch(db, m, seenIds, cfg, {
      collection,
      setBenevoleType: options.setBenevoleType !== false,
      sedanOnly: options.sedanOnly === true,
      benevoleType: options.benevoleType,
    });
    if (r.written) stats.written += 1;
    if (r.reason === 'new') stats.newDoc += 1;
    if (r.reason === 'updated') stats.updated += 1;
    if (r.reason === 'unchanged') stats.unchanged += 1;
    if (r.reason === 'frozen') stats.frozen += 1;
    if (r.reason === 'manual') stats.manual += 1;
    if (r.reason === 'manual-twin') stats.manualTwin += 1;
  }

  console.log(
    `${logLabel} : ${stats.written} écrit(s) (${stats.newDoc} nouveau(x), ${stats.updated} modif(s)), ` +
    `${stats.unchanged} inchangé(s), ${stats.frozen} ancien(s) gelé(s), ${stats.manual} manuel(s), ` +
    `${stats.manualTwin} doublon(s) manuel(s) évité(s)`,
  );
  return stats;
}

/** Extrait stade + ville depuis un match API DOFA (champs variables). */
function _extractVenueFromFffMatch(match) {
  const m = match || {};
  const homeClub = m.home?.club || m.home?.equipe?.club || {};
  const terrain = m.terrain || m.stade || m.venue || {};
  const pick = (...vals) => {
    for (const v of vals) {
      if (v == null) continue;
      if (typeof v === 'object') {
        const nested =
          v.nom || v.name || v.libelle || v.label || v.short_name || '';
        if (String(nested).trim()) return String(nested).trim();
        continue;
      }
      const s = String(v).trim();
      if (s) return s;
    }
    return '';
  };
  const lieu = pick(
    m.lieu,
    m.stadium,
    m.stadiumName,
    m.terrain_nom,
    terrain,
    terrain.nom,
    terrain.name,
    homeClub.stade,
    homeClub.stadium,
    homeClub.terrain,
    homeClub.venue,
  );
  const ville = pick(
    m.ville,
    m.city,
    m.town,
    m.commune,
    terrain.ville,
    terrain.city,
    terrain.commune,
    homeClub.ville,
    homeClub.city,
    homeClub.town,
    homeClub.commune,
    homeClub.localite,
  );
  return { lieu, ville };
}

/** Données match normalisées pour comparer API ↔ Firestore (sans updatedAt). */
function _fffMatchFieldsFromApi(match, cfg) {
  const homeTeam = fffSideTeamName(match.home);
  const awayTeam = fffSideTeamName(match.away);
  if (!homeTeam || !awayTeam) return null;

  // Date null côté FFF = match reporté, nouvelle date pas encore fixée.
  const dateMs = parseFffKickoffMs(match.date, match.time);
  const score1 = _parseScore(match.home_score);
  const score2 = _parseScore(match.away_score);
  const { lieu, ville } = _extractVenueFromFffMatch(match);

  return {
    team1: homeTeam,
    team2: awayTeam,
    logo1: fffLogoString(match.home?.club?.logo) ?? fffLogoString(match.home?.logo) ?? null,
    logo2: fffLogoString(match.away?.club?.logo) ?? fffLogoString(match.away?.logo) ?? null,
    score1,
    score2,
    dateMs,
    competition: cfg.competitionDisplayName,
    fffId: String(match.ma_no),
    fffSeason: cfg.seasonLabel,
    lieu,
    ville,
    journee: fffMatchJournee(match),
  };
}

function _fffMatchFieldsFromDoc(data) {
  const dateMs = data.date?.toMillis?.() ?? 0;
  return {
    team1: data.team1 ?? '',
    team2: data.team2 ?? '',
    logo1: fffLogoString(data.logo1) ?? null,
    logo2: fffLogoString(data.logo2) ?? null,
    score1: data.score1 ?? null,
    score2: data.score2 ?? null,
    dateMs,
    competition: data.competition ?? '',
    status: data.status ?? 'upcoming',
    fffId: String(data.fffId ?? ''),
    fffSeason: data.fffSeason ?? '',
    lieu: data.lieu ?? data.stadium ?? '',
    ville: data.ville ?? data.city ?? '',
    journee: Number(data.journee) > 0 ? Math.floor(Number(data.journee)) : 0,
    dateTbd: data.fffDateTbd === true,
  };
}

const _FFF_COMPARED_KEYS = [
  'team1', 'team2', 'logo1', 'logo2', 'score1', 'score2', 'dateMs',
  'competition', 'status', 'fffId', 'fffSeason', 'lieu', 'ville', 'journee', 'dateTbd',
];

function _fffMatchFieldDiff(a, b) {
  if (!a || !b) return _FFF_COMPARED_KEYS;
  const norm = (k, v) => {
    if (k === 'lieu' || k === 'ville') return v || '';
    if (k === 'journee') return v || 0;
    if (k === 'dateTbd') return v === true;
    return v ?? null;
  };
  return _FFF_COMPARED_KEYS.filter((k) => norm(k, a[k]) !== norm(k, b[k]));
}

function _isInFffMatchSyncWindow(dateMs, nowMs = Date.now()) {
  const past = nowMs - FFF_SYNC_PAST_DAYS * 86400000;
  const future = nowMs + FFF_SYNC_FUTURE_DAYS * 86400000;
  return dateMs >= past && dateMs <= future;
}

const FFF_MANUAL_TWIN_WINDOW_MS = 40 * 3600 * 1000;

/**
 * Fiche staff (sans fffId) pour la même affiche à ±40 h : la sync ne crée
 * pas de 2e fiche FFF à côté (doublon « FC HAYBES » / « F.C. DE HAYBES »).
 */
async function _findManualTwin(db, collection, fields) {
  if (fields.dateMs == null) return null;
  try {
    const snap = await db.collection(collection)
      .where('date', '>=', Timestamp.fromMillis(fields.dateMs - FFF_MANUAL_TWIN_WINDOW_MS))
      .where('date', '<=', Timestamp.fromMillis(fields.dateMs + FFF_MANUAL_TWIN_WINDOW_MS))
      .get();
    for (const doc of snap.docs) {
      const d = doc.data() || {};
      if (String(d.fffId ?? '').trim()) continue;
      if (sameFixtureTeams(d.team1, d.team2, fields.team1, fields.team2)) return doc;
    }
  } catch (e) {
    console.warn(`${collection} recherche doublon manuel`, e.message);
  }
  return null;
}

async function _writeMatch(db, match, seenIds, cfg, options = {}) {
  // R1 : toute la poule (pronos). R2 : sedanOnly → Sedan/CSSA seulement.
  const collection = options.collection || 'matches';
  const fffId = match.ma_no;
  if (!fffId || seenIds.has(fffId)) {
    return { written: false, reason: 'duplicate' };
  }
  seenIds.add(fffId);

  const api = _fffMatchFieldsFromApi(match, cfg);
  if (!api) return { written: false, reason: 'invalid' };
  if (options.sedanOnly && !isSedanCssaMatch(api.team1, api.team2)) {
    return { written: false, reason: 'not-sedan' };
  }

  // Id déterministe `fff_{ma_no}` ; une ancienne fiche au même fffId est réutilisée.
  const docId = `${cfg.matchDocIdPrefix}${fffId}`;
  let ref = db.collection(collection).doc(docId);
  let existing = await ref.get();
  if (!existing.exists) {
    try {
      const alt = await db.collection(collection)
        .where('fffId', '==', String(fffId))
        .limit(3)
        .get();
      if (!alt.empty) {
        // Préfère la fiche staff (pronos) déjà liée, sinon la fiche fff_*.
        const preferred = alt.docs.find((d) => d.id === docId)
          || alt.docs.find((d) => !String(d.id).startsWith('fff_'))
          || alt.docs.find((d) => String(d.id).startsWith('fff_'))
          || alt.docs[0];
        ref = preferred.ref;
        existing = preferred;
      }
    } catch (e) {
      console.warn(`${collection} lookup fffId ${fffId}`, e.message);
    }
  }
  let prevData = existing.exists ? (existing.data() || {}) : null;
  let linkedFromManualTwin = false;

  if (!prevData) {
    if (isSedanCssaMatch(api.team1, api.team2)) {
      const twin = await _findManualTwin(db, collection, api);
      if (twin) {
        // On rattache la fiche staff (pronos) au ma_no FFF au lieu d’en créer une 2e.
        ref = twin.ref;
        existing = twin;
        prevData = twin.data() || {};
        linkedFromManualTwin = true;
        console.log(`${collection} : fiche staff ${twin.id} liée à fffId=${fffId}`);
      }
    }
    if (!prevData && api.dateMs == null) {
      return { written: false, reason: 'no-date' };
    }
  }

  // `manual` protège le SCORE seulement. Date, statut, fffId continuent
  // d’être alignés. Logos : on garde ceux déjà en fiche (admin), FFF ne
  // remplit que les trous. Le rattachement d’un doublon staff retire le drapeau.
  const scoreLocked = !!(prevData && prevData.manual === true && !linkedFromManualTwin);

  const prevFields = prevData ? _fffMatchFieldsFromDoc(prevData) : null;
  const nowMs = Date.now();
  const next = mergeFffMatchFields(prevFields, api, nowMs);
  let changed = _fffMatchFieldDiff(prevFields, next);
  if (scoreLocked) {
    changed = changed.filter((k) => k !== 'score1' && k !== 'score2');
  }

  if (prevFields && changed.length === 0) {
    const scoreWouldChange = scoreLocked
      && (prevFields.score1 !== next.score1 || prevFields.score2 !== next.score2);
    if (scoreWouldChange) {
      return { written: false, reason: 'manual' };
    }
    if (!_isInFffMatchSyncWindow(next.dateMs, nowMs)) {
      return { written: false, reason: 'frozen' };
    }
    return { written: false, reason: 'unchanged' };
  }

  // Vieux match terminé hors fenêtre : on ne touche plus, sauf pour y mettre
  // enfin un score FFF qui manquait ou corriger l’heure du coup d’envoi.
  const fillsMissingScore = prevFields && prevFields.score1 == null && next.score1 != null;
  if (
    prevFields &&
    !fillsMissingScore &&
    !changed.includes('dateMs') &&
    !_isInFffMatchSyncWindow(next.dateMs, nowMs) &&
    next.status === 'finished' &&
    prevFields.status === 'finished'
  ) {
    return { written: false, reason: 'frozen' };
  }

  const payload = {
    team1: next.team1,
    team2: next.team2,
    logo1: next.logo1,
    logo2: next.logo2,
    date: Timestamp.fromMillis(next.dateMs),
    competition: next.competition,
    status: next.status,
    fffId: next.fffId,
    fffSeason: next.fffSeason,
    ...(linkedFromManualTwin ? { manual: false } : {}),
    ...(next.lieu ? { lieu: next.lieu, stadium: next.lieu } : {}),
    ...(next.ville ? { ville: next.ville, city: next.ville } : {}),
    ...(next.journee > 0 ? { journee: next.journee } : {}),
    updatedAt: Timestamp.now(),
  };
  // Jamais de null écrit par-dessus un score existant.
  // Score verrouillé (manual) : on n’écrit pas score1/score2.
  if (!scoreLocked && next.score1 != null && next.score2 != null) {
    payload.score1 = next.score1;
    payload.score2 = next.score2;
  } else if (!scoreLocked && !prevData) {
    payload.score1 = null;
    payload.score2 = null;
  }
  if (next.dateTbd) {
    payload.fffDateTbd = true;
  } else if (prevFields?.dateTbd) {
    payload.fffDateTbd = false;
  }
  if (options.benevoleType &&
      (!prevData || !prevData.benevoleType)) {
    payload.benevoleType = options.benevoleType;
  } else if (options.setBenevoleType !== false) {
    const sedan = isSedanCssaMatch(next.team1, next.team2);
    if (sedan && (!prevData || !prevData.benevoleType)) {
      payload.benevoleType = 'R1';
    }
  }

  const reason = prevFields ? 'updated' : 'new';
  if (_isDryRun()) {
    const fmt = (k, v) => (k === 'dateMs' && v ? new Date(v).toISOString() : v);
    const diff = prevFields
      ? changed.map((k) => `${k}: ${fmt(k, prevFields[k])} → ${fmt(k, next[k])}`).join(' ; ')
      : `${next.team1} - ${next.team2} ${new Date(next.dateMs).toISOString()}`;
    console.log(`[dry-run] ${collection}/${ref.id} ${reason} — ${diff}`);
    return { written: true, reason };
  }

  await ref.set(payload, { merge: true });

  return { written: true, reason };
}

function _parseScore(raw) {
  if (raw === null || raw === undefined || raw === '') return null;
  const n = parseInt(raw);
  return isNaN(n) ? null : n;
}

function _isSedanCssaReminderMatch(m) {
  return isSedanCssaMatch(m.team1, m.team2);
}

function _matchReminderCompetitionLabel(m) {
  const raw = String(m?.competition || '').trim();
  if (!raw || raw.toLowerCase() === 'championnat') return 'Régional 1';
  return raw;
}

function _matchReminderKickoffLabel(m) {
  const ms = m?.date?.toMillis?.() ?? null;
  if (!ms) return '';
  try {
    return new Intl.DateTimeFormat('fr-FR', {
      weekday: 'short',
      day: 'numeric',
      month: 'short',
      hour: '2-digit',
      minute: '2-digit',
    }).format(new Date(ms));
  } catch (_) {
    return '';
  }
}

function _defaultMatchReminderTitle(m) {
  const a = String(m?.team1 || '').trim() || '?';
  const b = String(m?.team2 || '').trim() || '?';
  return `⚽ ${a} – ${b}`;
}

function _defaultMatchReminderBody(m) {
  const parts = [];
  const comp = _matchReminderCompetitionLabel(m);
  if (comp) parts.push(comp);
  const kick = _matchReminderKickoffLabel(m);
  if (kick) parts.push(kick);
  if (parts.length === 0) {
    return 'Tous les détails du match sont dans l’app.';
  }
  return `${parts.join(' · ')}. Tous les détails dans l’app.`;
}
