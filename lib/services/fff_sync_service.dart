import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_role.dart';
import 'fff_device_score_sync.dart';
import 'match_controller.dart';
import 'user_service.dart';

/// Pipeline FFF : classement R1/R2, calendrier, résultats, pronos.
///
/// Le WAF FFF répond 403 à toutes les IP Google Cloud : les crons Functions
/// ne passent pas. La vraie source est l’appareil **admin** :
/// - **Auto** : app ouverte sur un compte admin → toutes les 6 h, toutes les
///   heures le week-end (scores publiés samedi / dimanche soir)
/// - **Forcer** : « Synchroniser maintenant » (Admin › Matchs) ou
///   « Synchroniser classement » (onglet Classement)
///
/// Résultat de chaque run : `app_config/fff_sync_status` (`device` / `cloud`).
/// Les supporters ne tapent pas l’API FFF.
class FffSyncService {
  FffSyncService._();
  static final instance = FffSyncService._();

  static const dailyAutoEvery = Duration(hours: 8);
  static const dailyAutoClaimTtl = Duration(minutes: 25);
  static const _rankingCooldown = Duration(minutes: 2);
  static const _dailyAutoDoc = 'fff_daily_auto';
  static const statusDoc = 'fff_sync_status';

  DateTime? _lastRankingAt;
  Future<void>? _inFlight;
  Future<int>? _rankingInFlight;
  Future<FffAdminSyncReport>? _pipelineInFlight;
  StreamSubscription<User?>? _authBootSub;
  bool _bootHooked = false;

  /// Au démarrage : dès qu’un admin est connecté, sync du jour (fond).
  void ensureAdminAppOpenSync() {
    if (_bootHooked) return;
    _bootHooked = true;
    _authBootSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) return;
      unawaited(runDailyAutoIfDue());
    });
  }

  /// Ouverture calendrier / accueil : refresh local + auto du jour si due.
  Future<void> refreshOnCalendarOpen({
    bool forceRankings = false,
    bool forceMatches = false,
  }) {
    final pending = _inFlight;
    if (pending != null) return pending;

    final run = _refreshOnCalendarOpenInternal(
      forceRankings: forceRankings,
      forceMatches: forceMatches,
    );
    _inFlight = run.whenComplete(() => _inFlight = null);
    return _inFlight!;
  }

  /// Classements R1/R2 depuis l’appareil **admin**.
  Future<int> refreshRankingsNow({bool force = false}) async {
    if (!force) {
      final pending = _rankingInFlight;
      if (pending != null) return pending;
    } else {
      final pending = _rankingInFlight;
      if (pending != null) await pending;
    }

    final run = _deviceRankingIfStaff(force: force);
    _rankingInFlight = run.whenComplete(() => _rankingInFlight = null);
    return _rankingInFlight!;
  }

  /// Bouton admin **Synchroniser classement** : force scores, calendrier, pronos, tableau.
  Future<FffAdminSyncReport> syncRankingScoresAndPronos({
    bool force = true,
    String source = 'admin_button',
  }) async {
    final pending = _pipelineInFlight;
    if (pending != null) {
      if (!force) return pending;
      await pending;
    }

    final run = _syncRankingScoresAndPronosInternal(source: source);
    _pipelineInFlight = run.whenComplete(() => _pipelineInFlight = null);
    return _pipelineInFlight!;
  }

  /// 1× / ~8 h au allumage, compte admin seulement.
  Future<FffAdminSyncReport?> runDailyAutoIfDue() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final roles = await UserService.getCurrentRoles();
    if (!roles.contains(UserRole.admin)) return null;

    final claimed = await _claimDailyAuto();
    if (!claimed) return null;
    try {
      final report = await syncRankingScoresAndPronos(
        force: false,
        source: 'admin_phone',
      );
      if (report.ok) {
        await _markDailyAutoDone('admin_phone');
      } else {
        // API FFF injoignable : relance au prochain allumage (claim 25 min).
        await _clearDailyAutoClaim();
      }
      return report;
    } catch (e) {
      debugPrint('[FffSync] daily auto: $e');
      await _clearDailyAutoClaim();
      return null;
    }
  }

  Future<FffAdminSyncReport> _syncRankingScoresAndPronosInternal({
    required String source,
  }) async {
    // Classement d’abord (14 lignes) : les 182 matchs paginés ne doivent
    // pas bloquer le tableau si le téléphone coupe au milieu.
    final device = FffDeviceScoreSync.instance;
    device.resetHttpStats();
    final startedAt = DateTime.now();
    var rankingWrites = 0;
    try {
      rankingWrites = await refreshRankingsNow(force: true);
    } catch (e) {
      debugPrint('[FffSync] ranking: $e');
    }

    var scores = 0;
    var pronosScored = 0;
    try {
      scores = await FffDeviceScoreSync.instance.pullAndWriteScores();
    } catch (e) {
      debugPrint('[FffSync] scores: $e');
    }

    final pronoFuture = _scorePendingPronos();
    final refreshFuture = MatchController.instance.forceRefresh(force: true);
    try {
      pronosScored = await pronoFuture;
    } catch (e) {
      debugPrint('[FffSync] pronos: $e');
    }
    try {
      await refreshFuture;
    } catch (e) {
      debugPrint('[FffSync] match refresh: $e');
    }

    if (source == 'admin_button' && device.httpOk > 0) {
      await _markDailyAutoDone(source);
    }

    final ranking = device.lastRankingReport;
    final report = FffAdminSyncReport(
      scores: scores,
      rankingWrites: rankingWrites,
      journee: ranking?.journee ?? 0,
      reason: ranking?.reason ?? '',
      pronosScored: pronosScored,
      created: device.lastCreated,
      updated: device.lastUpdated,
      httpOk: device.httpOk,
      httpFail: device.httpFail,
    );
    await _recordStatus(
      report,
      source: source,
      errors: List<String>.from(device.httpErrors),
      duration: DateTime.now().difference(startedAt),
    );
    return report;
  }

  Future<void> _recordStatus(
    FffAdminSyncReport r, {
    required String source,
    required List<String> errors,
    required Duration duration,
  }) async {
    final ok = r.ok;
    final now = FieldValue.serverTimestamp();
    try {
      await FirebaseFirestore.instance.collection('app_config').doc(statusDoc).set(
        {
          'device': {
            'ok': ok,
            'reason': ok ? (r.httpFail > 0 ? 'partial' : 'ok') : 'fetch_failed',
            'source': source,
            'uid': FirebaseAuth.instance.currentUser?.uid,
            'matchesWritten': r.scores,
            'matchesNew': r.created,
            'matchesUpdated': r.updated,
            'rankingJournee': r.journee,
            'rankingWrites': r.rankingWrites,
            'pronosScored': r.pronosScored,
            'fetchFail': r.httpFail,
            'errors': errors,
            'durationMs': duration.inMilliseconds,
            'at': now,
          },
          'lastAt': now,
          'lastSource': 'device',
          'lastOk': ok,
          if (ok) 'lastOkAt': now,
          if (ok) 'lastOkSource': 'device',
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('[FffSync] status: $e');
    }
  }

  Future<int> _scorePendingPronos() async {
    Future<int> call(String region) async {
      final fn = FirebaseFunctions.instanceFor(region: region).httpsCallable(
        'scoreMatchPronos',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
      );
      final res = await fn.call();
      final data = Map<String, dynamic>.from(res.data as Map? ?? {});
      final n = data['scored'];
      return n is num ? n.round() : 0;
    }

    try {
      return await call('us-central1');
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found' || e.code == 'unimplemented') {
        try {
          return await call('europe-west1');
        } catch (e2) {
          debugPrint('[FffSync] pronos europe-west1: $e2');
          return 0;
        }
      }
      debugPrint('[FffSync] pronos: ${e.code} ${e.message}');
      return 0;
    } catch (e) {
      debugPrint('[FffSync] pronos: $e');
      return 0;
    }
  }

  Future<void> _refreshOnCalendarOpenInternal({
    required bool forceRankings,
    required bool forceMatches,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      await MatchController.instance.forceRefresh(force: forceMatches);
      return;
    }

    final roles = await UserService.getCurrentRoles();
    if (roles.contains(UserRole.admin)) {
      if (forceRankings) {
        await syncRankingScoresAndPronos(source: 'admin_button');
      } else {
        await runDailyAutoIfDue();
      }
    }

    await MatchController.instance.forceRefresh(force: forceMatches);
  }

  Future<int> _deviceRankingIfStaff({required bool force}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 0;
      final roles = await UserService.getCurrentRoles();
      if (!roles.contains(UserRole.admin)) return 0;

      final now = DateTime.now();
      if (!force &&
          _lastRankingAt != null &&
          now.difference(_lastRankingAt!) < _rankingCooldown) {
        return 0;
      }
      _lastRankingAt = now;
      final n = await FffDeviceScoreSync.instance.pullAndWriteRankings(
        allowLocalWrite: true,
        force: force,
      );
      if (kDebugMode && n > 0) {
        debugPrint('[FffSync] appareil ranking=$n');
      }
      return n;
    } catch (e) {
      if (kDebugMode) debugPrint('[FffSync] device ranking: $e');
      _lastRankingAt = null;
      return 0;
    }
  }

  DocumentReference<Map<String, dynamic>> get _dailyAutoRef =>
      FirebaseFirestore.instance.collection('app_config').doc(_dailyAutoDoc);

  Future<bool> _claimDailyAuto() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    try {
      return await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(_dailyAutoRef);
        final data = snap.data() ?? {};
        final now = DateTime.now();
        final last = (data['doneAt'] as Timestamp?)?.toDate();
        final claim = (data['claimAt'] as Timestamp?)?.toDate();
        if (!fffDailyAutoIsDue(
          last,
          now,
          claimAt: claim,
          every: fffAutoSyncInterval(now),
        )) {
          return false;
        }
        tx.set(
          _dailyAutoRef,
          {
            'claimAt': FieldValue.serverTimestamp(),
            'claimBy': user.uid,
          },
          SetOptions(merge: true),
        );
        return true;
      });
    } catch (e) {
      debugPrint('[FffSync] daily claim: $e');
      return false;
    }
  }

  Future<void> _markDailyAutoDone(String source) async {
    try {
      await _dailyAutoRef.set(
        {
          'doneAt': FieldValue.serverTimestamp(),
          'source': source,
          'claimAt': FieldValue.delete(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('[FffSync] daily stamp: $e');
    }
  }

  Future<void> _clearDailyAutoClaim() async {
    try {
      await _dailyAutoRef.set(
        {'claimAt': FieldValue.delete()},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('[FffSync] daily claim clear: $e');
    }
  }
}

class FffAdminSyncReport {
  /// Fiches match écrites (créées + corrigées), R1 / R2 / coupes.
  final int scores;
  final int rankingWrites;
  final int journee;
  final String reason;
  final int pronosScored;
  final int created;
  final int updated;
  final int httpOk;
  final int httpFail;

  const FffAdminSyncReport({
    this.scores = 0,
    this.rankingWrites = 0,
    this.journee = 0,
    this.reason = '',
    this.pronosScored = 0,
    this.created = 0,
    this.updated = 0,
    this.httpOk = 1,
    this.httpFail = 0,
  });

  /// L’API FFF a répondu au moins une fois.
  bool get ok => httpOk > 0;
}

/// Fréquence de l’auto-sync admin : les scores FFF tombent surtout le
/// week-end (samedi soir → dimanche soir).
@visibleForTesting
Duration fffAutoSyncInterval(DateTime now) {
  final weekend =
      now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
  final mondayMorning = now.weekday == DateTime.monday && now.hour < 12;
  return weekend || mondayMorning
      ? const Duration(hours: 1)
      : const Duration(hours: 6);
}

/// True si on doit relancer la pipeline FFF (1er allumage admin du jour).
@visibleForTesting
bool fffDailyAutoIsDue(
  DateTime? lastDone,
  DateTime now, {
  DateTime? claimAt,
  Duration every = FffSyncService.dailyAutoEvery,
  Duration claimTtl = FffSyncService.dailyAutoClaimTtl,
}) {
  if (claimAt != null && now.difference(claimAt) < claimTtl) return false;
  if (lastDone == null) return true;
  return now.difference(lastDone) >= every;
}

String fffAdminSyncSnackMessage(FffAdminSyncReport r) {
  if (!r.ok) {
    return 'API FFF injoignable depuis cet appareil (${r.httpFail} erreur'
        '${r.httpFail > 1 ? 's' : ''}). Rien n’a été modifié — réessaie plus tard.';
  }
  final bits = <String>[];
  if (r.scores > 0) {
    bits.add('${r.scores} fiche${r.scores > 1 ? 's' : ''} match R1/R2');
  }
  if (r.reason == 'matches' && r.rankingWrites > 0) {
    bits.add(
      r.journee > 0
          ? 'classement recalculé (J${r.journee})'
          : 'classement recalculé',
    );
  } else if (r.rankingWrites > 0) {
    bits.add(
      r.journee > 0 ? 'classement FFF J${r.journee}' : 'classement sync',
    );
  }
  if (r.pronosScored > 0) {
    bits.add(
      '${r.pronosScored} match${r.pronosScored > 1 ? 's' : ''} prono',
    );
  }
  if (bits.isNotEmpty) return bits.join(' · ');
  if (r.reason == 'incomplete') {
    return 'La FFF n’a pas encore publié le classement complet de la journée.';
  }
  if (r.journee > 0) {
    return 'Rien de nouveau (J${r.journee}). Scores et pronos déjà à jour, ou pas encore sur l’API FFF.';
  }
  return 'Pas de nouveau score, classement ou prono pour l’instant.';
}
