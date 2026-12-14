import 'dart:async';

import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_feed.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/calendar_v2_fixtures.dart';

/// Compte les écoutes ouvertes par mois / collection.
class _CountingSource implements CalendarV2Source {
  final open = <String, int>{};
  final controllers = <String, StreamController<List<MatchModel>>>{};

  @override
  Stream<List<MatchModel>> watchMonth(int year, int month, {required bool r2}) {
    final key = '${r2 ? 'r2' : 'r1'}:$year-$month';
    final c = StreamController<List<MatchModel>>(
      onListen: () => open[key] = (open[key] ?? 0) + 1,
      onCancel: () => open[key] = open[key]! - 1,
    );
    controllers[key] = c;
    scheduleMicrotask(() {
      c.add([
        fixtureMatch('$key-1', sedan, 'X', paris(year, month, 10, 18)),
      ]);
    });
    return c.stream;
  }

  @override
  List<MatchModel>? lastKnownMonth(int year, int month, {required bool r2}) =>
      null;

  @override
  final Listenable eventsChanged = ChangeNotifier();

  @override
  List<CalendarEvent> get events => const [];

  @override
  List<CalendarCategory> get categories => kDefaultCalendarCategories;

  @override
  Future<void> ensureEvents({bool force = false}) => Future.value();
}

void main() {
  test('seul le mois en cours reste à l’écoute ; R2 lu seulement si utile',
      () async {
    final source = _CountingSource();
    final feed = CalendarV2Feed(source, now: () => fixtureNow);

    feed.requestFor(2026, 12, CalendarCat.r1);
    feed.requestFor(2026, 11, CalendarCat.r1);
    feed.requestFor(2027, 1, CalendarCat.r1);
    expect(feed.isReady(2026, 11, CalendarCat.r1), isFalse);
    await flushStreams();
    await flushStreams();

    expect(source.open['r1:2026-12'], 1, reason: 'mois courant : live');
    expect(source.open['r1:2026-11'], 0, reason: 'lecture ponctuelle');
    expect(source.open['r1:2027-1'], 0);
    expect(source.open.containsKey('r2:2026-12'), isFalse);
    expect(feed.isReady(2026, 11, CalendarCat.r1), isTrue);
    expect(feed.entriesForMonth(2026, 11, CalendarCat.r1), hasLength(1));

    feed.requestFor(2026, 12, CalendarCat.favoris);
    await flushStreams();
    expect(source.open['r2:2026-12'], 1);

    feed.dispose();
    expect(source.open['r1:2026-12'], 0);
    expect(source.open['r2:2026-12'], 0);
  });

  test('cache borné : les vieux mois sont évincés, jamais le mois live',
      () async {
    final source = _CountingSource();
    final feed = CalendarV2Feed(source, now: () => fixtureNow, maxMonths: 3);
    feed.requestFor(2026, 12, CalendarCat.r1);
    for (final m in [7, 8, 9, 10, 11]) {
      feed.requestFor(2026, m, CalendarCat.r1);
      await flushStreams();
      await flushStreams();
    }
    expect(feed.isReady(2026, 12, CalendarCat.r1), isTrue);
    expect(feed.isReady(2026, 11, CalendarCat.r1), isTrue);
    expect(feed.isReady(2026, 7, CalendarCat.r1), isFalse);
    feed.dispose();
  });

  test('entrées du mois : matchs + événements du mois parisien', () {
    final feed = CalendarV2Feed(FakeCalendarSource(), now: () => fixtureNow);
    feed.requestFor(2026, 12, CalendarCat.tous);
    final ids = feed
        .entriesForMonth(2026, 12, CalendarCat.tous)
        .map((e) => e.id)
        .toSet();
    expect(ids, containsAll(['m:r1_bar', 'm:fff_r2_charleville', 'e:ev_fc']));
    expect(ids, isNot(contains('m:r1_metz')));
    expect(feed.presentMatchCategories, contains(CalendarCat.coupe));
    final teams = feed.knownTeams().map((t) => t.name).toList();
    expect(teams, contains('Bar-le-Duc FC'));
    expect(teams, isNot(contains(sedan)));
    feed.dispose();
  });
}
