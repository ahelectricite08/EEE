import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../features/home/domain/home_calendar_event.dart';
import '../../../models/match_model.dart';
import '../../../services/calendar_events_service.dart';
import '../../../services/match_service.dart';
import 'calendar_v2_logic.dart';

/// Accès données du calendrier — remplaçable en test / aperçu.
abstract class CalendarV2Source {
  Stream<List<MatchModel>> watchMonth(int year, int month, {required bool r2});

  List<MatchModel>? lastKnownMonth(int year, int month, {required bool r2});

  /// Notifie quand événements / catégories changent.
  Listenable get eventsChanged;

  List<CalendarEvent> get events;

  List<CalendarCategory> get categories;

  Future<void> ensureEvents({bool force = false});
}

/// Production : `matches`, `matches_r2` (MatchService) et `calendar_events`
/// (CalendarEventsService, lectures ponctuelles).
class FirebaseCalendarV2Source implements CalendarV2Source {
  const FirebaseCalendarV2Source();

  @override
  Stream<List<MatchModel>> watchMonth(int year, int month,
          {required bool r2}) =>
      r2
          ? MatchService.forMonthR2(year, month)
          : MatchService.forMonth(year, month);

  @override
  List<MatchModel>? lastKnownMonth(int year, int month, {required bool r2}) =>
      r2
          ? MatchService.lastKnownForMonthR2(year, month)
          : MatchService.lastKnownForMonth(year, month);

  @override
  Listenable get eventsChanged => CalendarEventsService.instance;

  @override
  List<CalendarEvent> get events => CalendarEventsService.instance.events;

  @override
  List<CalendarCategory> get categories =>
      CalendarEventsService.instance.categories;

  @override
  Future<void> ensureEvents({bool force = false}) =>
      CalendarEventsService.instance.ensureLoaded(force: force);
}

/// Cache mensuel borné. Seul le mois en cours reste à l’écoute (scores live) ;
/// les autres mois sont lus une fois puis gardés (au plus [maxMonths]).
class CalendarV2Feed extends ChangeNotifier {
  final CalendarV2Source source;
  final DateTime Function() now;
  final int maxMonths;

  CalendarV2Feed(this.source, {DateTime Function()? now, this.maxMonths = 10})
      : now = now ?? DateTime.now {
    source.eventsChanged.addListener(_onEvents);
    unawaited(source.ensureEvents());
  }

  final Map<String, List<MatchModel>> _months = {};
  final Map<String, StreamSubscription<List<MatchModel>>> _live = {};
  final Set<String> _pending = {};
  final Set<String> _failed = {};
  final List<String> _lru = [];
  bool _disposed = false;

  static String _key(int y, int m, bool r2) => '${r2 ? 'r2' : 'r1'}:$y-$m';

  bool _isCurrentMonth(int y, int m) {
    final today = parisDay(now());
    return today.year == y && today.month == m;
  }

  void _onEvents() {
    if (!_disposed) notifyListeners();
  }

  /// Lance la lecture du mois si besoin (idempotent).
  void request(int year, int month, {required bool r2}) {
    final k = _key(year, month, r2);
    if (_live.containsKey(k) || _pending.contains(k)) return;
    if (_isCurrentMonth(year, month)) {
      final cached = source.lastKnownMonth(year, month, r2: r2);
      if (cached != null) _months.putIfAbsent(k, () => cached);
      _live[k] = source.watchMonth(year, month, r2: r2).listen(
            (list) => _put(k, list),
            onError: (_) => _fail(k),
          );
      return;
    }
    if (_months.containsKey(k)) {
      _touch(k);
      return;
    }
    final cached = source.lastKnownMonth(year, month, r2: r2);
    if (cached != null) {
      _put(k, cached, notify: false);
      return;
    }
    _pending.add(k);
    source.watchMonth(year, month, r2: r2).first.then(
      (list) {
        _pending.remove(k);
        _put(k, list);
      },
      onError: (_) {
        _pending.remove(k);
        _fail(k);
      },
    );
  }

  void requestFor(int year, int month, String tab) {
    if (calendarTabNeedsR1(tab)) request(year, month, r2: false);
    if (calendarTabNeedsR2(tab)) request(year, month, r2: true);
  }

  bool isReady(int year, int month, String tab) {
    bool ok(bool r2) {
      final k = _key(year, month, r2);
      return _months.containsKey(k) || _failed.contains(k);
    }

    return (!calendarTabNeedsR1(tab) || ok(false)) &&
        (!calendarTabNeedsR2(tab) || ok(true));
  }

  bool hasFailed(int year, int month, String tab) =>
      (calendarTabNeedsR1(tab) && _failed.contains(_key(year, month, false))) ||
      (calendarTabNeedsR2(tab) && _failed.contains(_key(year, month, true)));

  List<CalendarCategory> get categories => source.categories;

  /// Toutes les entrées connues du mois (avant filtre d’onglet).
  List<CalendarEntry> entriesForMonth(int year, int month, String tab) {
    final r1 = calendarTabNeedsR1(tab)
        ? _months[_key(year, month, false)] ?? const <MatchModel>[]
        : const <MatchModel>[];
    final r2 = calendarTabNeedsR2(tab)
        ? _months[_key(year, month, true)] ?? const <MatchModel>[]
        : const <MatchModel>[];
    final events = source.events.where((e) {
      final d = parisDay(e.startsAt);
      return d.year == year && d.month == month;
    });
    return calendarEntriesFrom(
      r1: r1,
      r2: r2,
      events: events,
      categories: source.categories,
    );
  }

  /// Catégories de match présentes dans le cache (onglets Amicaux / Autres).
  Set<String> get presentMatchCategories => {
        for (final e in _months.entries)
          for (final m in e.value)
            calendarMatchCategory(m, fromR2: e.key.startsWith('r2:')),
      };

  /// Équipes / compétitions connues (feuille filtres).
  String? favoriteLogo(String? favorite) => calendarFavoriteLogo(
        [for (final list in _months.values) ...list],
        favorite,
      );

  /// Clubs vus dans les mois déjà chargés (avec écusson) — pour la feuille
  /// « Mon équipe favorite ».
  List<CalendarTeamOption> knownTeams({Iterable<String> extra = const []}) {
    return calendarTeamDirectory(
      [
        for (final e in _months.entries)
          for (final m in e.value)
            if (e.key.startsWith('r2:') || calendarKeepR1Doc(m)) m,
      ],
      extra: extra,
    );
  }

  Future<void> refresh() async {
    final keep = _live.keys.toSet();
    _months.removeWhere((k, _) => !keep.contains(k));
    _lru.removeWhere((k) => !keep.contains(k));
    _failed.clear();
    await source.ensureEvents(force: true);
    if (!_disposed) notifyListeners();
  }

  void _put(String k, List<MatchModel> list, {bool notify = true}) {
    _months[k] = list;
    _failed.remove(k);
    _touch(k);
    while (_lru.length > maxMonths) {
      final victim = _lru.firstWhere(
        (x) => !_live.containsKey(x),
        orElse: () => '',
      );
      if (victim.isEmpty) break;
      _lru.remove(victim);
      _months.remove(victim);
    }
    if (notify && !_disposed) notifyListeners();
  }

  void _touch(String k) {
    _lru
      ..remove(k)
      ..add(k);
  }

  void _fail(String k) {
    _failed.add(k);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    source.eventsChanged.removeListener(_onEvents);
    for (final s in _live.values) {
      s.cancel();
    }
    _live.clear();
    super.dispose();
  }
}
