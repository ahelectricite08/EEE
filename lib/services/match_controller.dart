import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fff_season_config.dart';
import '../models/match_model.dart';
import '../utils/match_calendar_filter.dart';
import 'match_service.dart';
import 'match_stats_service.dart';
import 'android_runtime_profile.dart';
import 'season_config_service.dart';

class MatchController extends ChangeNotifier {
  MatchController._();
  static final instance = MatchController._();

  List<MatchModel> upcoming = [];
  List<MatchModel> results = [];

  bool _initialized = false;
  Future<void>? _initFuture;
  Future<void>? _refreshFuture;
  Future<void>? _diskWarm;
  bool _idleEnrichScheduled = false;
  DateTime? _lastSnapshotAt;

  /// Les listeners Firestore poussent déjà les diffs. Inutile de recréer
  /// la requête (nouveau `Timestamp.now()` = cache miss) à chaque onglet.
  static const _listenerFresh = Duration(minutes: 15);

  StreamSubscription<List<MatchModel>>? _upcomingEnrichedSub;
  StreamSubscription<List<MatchModel>>? _resultsSub;
  StreamSubscription<List<MatchModel>>? _resultsEnrichedSub;
  StreamSubscription<FffSeasonConfig>? _seasonSub;

  String _seasonLabel = FffSeasonConfig.defaults.seasonLabel;

  static const _keyUpcoming = 'cache_upcoming_v4_sedan';
  static const _keyResults = 'cache_results_v4_sedan_any_season';

  /// Disque seul, sans Firebase : l’accueil peut peindre les matchs
  /// déjà vus avant que les listeners partent.
  Future<void> warmDiskCache() {
    final pending = _diskWarm;
    if (pending != null) return pending;
    final future = _loadFromCache();
    _diskWarm = future.whenComplete(() => _diskWarm = null);
    return _diskWarm!;
  }

  Future<void> init() {
    final pending = _initFuture;
    if (pending != null) {
      return pending;
    }
    final future = _initInternal();
    _initFuture = future.catchError((Object error) {
      _initFuture = null;
      throw error;
    });
    return _initFuture!;
  }

  Future<void> _initInternal() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    try {
      _seasonLabel = (await SeasonConfigService.getCurrent()).seasonLabel;
    } catch (_) {}

    await _loadFromCache();

    await _upcomingEnrichedSub?.cancel();
    await _resultsSub?.cancel();
    await _resultsEnrichedSub?.cancel();
    await _seasonSub?.cancel();

    _seasonSub = SeasonConfigService.stream().listen((cfg) {
      final next = cfg.seasonLabel;
      if (next == _seasonLabel) return;
      _seasonLabel = next;
      _replaceUpcoming(_filterUpcoming(upcoming), save: true);
      // Résultats : pas de filtre saison — garder les derniers matchs terminés Sedan.
      _replaceResults(_filterResults(results), save: true);
    });

    _upcomingEnrichedSub = MatchService.upcoming().listen(
      (data) {
        _lastSnapshotAt = DateTime.now();
        _replaceUpcoming(_filterUpcoming(data), save: true);
        _scheduleIdleEnrich();
      },
      onError: (_) {},
    );

    _resultsSub = MatchService.results().listen(
      (data) {
        _lastSnapshotAt = DateTime.now();
        _replaceResults(_filterResults(data), save: true);
      },
      onError: (_) {},
    );
  }

  void _scheduleIdleEnrich() {
    if (_idleEnrichScheduled) return;
    _idleEnrichScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 1800), () async {
      try {
        await _enrichUpcomingIdle();
      } finally {
        _idleEnrichScheduled = false;
      }
    });
  }

  Future<void> _enrichUpcomingIdle() async {
    final take = AndroidRuntimeProfile.upcomingEnrichLimit;
    final slice = upcoming.take(take).toList();
    if (slice.isEmpty) return;
    try {
      final enriched = await MatchStatsService.enrichAll(slice);
      if (enriched.isEmpty) return;
      final byId = {for (final m in enriched) m.id: m};
      final merged = upcoming.map((m) => byId[m.id] ?? m).toList();
      _replaceUpcoming(merged, save: true);
    } catch (e) {
      debugPrint('[MatchController] idle enrich: $e');
    }
  }

  List<MatchModel> _filterUpcoming(List<MatchModel> data) {
    final calendar = FffSeasonConfig.frenchFootballSeasonLabel();
    return MatchCalendarFilter.apply(
      data,
      displaySeason: calendar,
      activeSeasonLabel: _seasonLabel,
    );
  }

  List<MatchModel> _filterResults(List<MatchModel> data) {
    return MatchCalendarFilter.applyFinishedAcrossSeasons(data);
  }

  /// [force] : pull-to-refresh / sync admin. Sinon, si les listeners ont
  /// parlé il y a moins de 15 min, on ne relance pas la collection.
  Future<void> forceRefresh({bool force = false}) {
    if (!force && _listenersAreFresh) {
      return Future<void>.value();
    }
    final pending = _refreshFuture;
    if (pending != null) {
      return pending;
    }

    final future = _forceRefreshInternal(force: force);
    _refreshFuture = future.whenComplete(() {
      _refreshFuture = null;
    });
    return _refreshFuture!;
  }

  bool get _listenersAreFresh {
    if (!_initialized || _upcomingEnrichedSub == null) return false;
    final at = _lastSnapshotAt;
    if (at == null) return false;
    return DateTime.now().difference(at) < _listenerFresh;
  }

  Future<void> _forceRefreshInternal({required bool force}) async {
    if (force) MatchStatsService.clearCache();
    _idleEnrichScheduled = false;

    try {
      final fresh = await MatchService.upcoming().first;
      final freshResults = await MatchService.results().first;
      _replaceUpcoming(_filterUpcoming(fresh), save: true);
      _replaceResults(_filterResults(freshResults), save: true);
      _scheduleIdleEnrich();
    } catch (e) {
      debugPrint('[MatchController] forceRefresh error: $e');
    }
  }

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final upJson = prefs.getString(_keyUpcoming);
      final reJson = prefs.getString(_keyResults);
      if (upJson != null) {
        final list = (jsonDecode(upJson) as List)
            .map((e) => MatchModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          upcoming = _filterUpcoming(list);
        }
      }
      if (reJson != null) {
        final list = (jsonDecode(reJson) as List)
            .map((e) => MatchModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          results = _filterResults(list);
        }
      }
      if (upcoming.isNotEmpty || results.isNotEmpty) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MatchController] cache load error: $e');
    }
  }

  void _replaceUpcoming(List<MatchModel> data, {bool save = false}) {
    if (_sameMatches(upcoming, data)) {
      if (save) {
        unawaited(_saveUpcoming(data));
      }
      return;
    }
    upcoming = data;
    if (save) {
      unawaited(_saveUpcoming(data));
    }
    notifyListeners();
  }

  void _replaceResults(List<MatchModel> data, {bool save = false}) {
    if (_sameMatches(results, data)) {
      if (save) {
        unawaited(_saveResults(data));
      }
      return;
    }
    results = data;
    if (save) {
      unawaited(_saveResults(data));
    }
    notifyListeners();
  }

  bool _sameMatches(List<MatchModel> left, List<MatchModel> right) {
    if (identical(left, right)) {
      return true;
    }
    if (left.length != right.length) {
      return false;
    }
    for (var i = 0; i < left.length; i++) {
      if (!_sameMatch(left[i], right[i])) {
        return false;
      }
    }
    return true;
  }

  bool _sameMatch(MatchModel a, MatchModel b) {
    return mapEquals(a.toJson(), b.toJson());
  }

  Future<void> _saveUpcoming(List<MatchModel> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyUpcoming,
        jsonEncode(data.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _saveResults(List<MatchModel> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyResults,
        jsonEncode(data.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }
}
