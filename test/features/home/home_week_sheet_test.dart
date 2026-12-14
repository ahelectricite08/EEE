import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/domain/home_week_sheet.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Mercredi 13 janv. 2027, 10:00 à Paris.
final _now = DateTime.utc(2027, 1, 13, 9);

/// Samedi 16 janv. 2027 à Paris (heure d’hiver : UTC+1).
DateTime _sat(int hour, [int minute = 0]) =>
    DateTime.utc(2027, 1, 16, hour - 1, minute);

MatchModel _m(
  String id,
  DateTime date, {
  String t1 = 'Sedan Ardennes CS',
  String t2 = 'Epernay Champagne RC',
  MatchStatus status = MatchStatus.upcoming,
  int? s1,
  int? s2,
}) =>
    MatchModel(
      id: id,
      team1: t1,
      team2: t2,
      date: date,
      competition: 'Régional 1',
      status: status,
      score1: s1,
      score2: s2,
    );

CalendarEvent _ev(String id, DateTime start) => CalendarEvent(
      id: id,
      title: 'Le Débrief DVCR',
      category: 'emission',
      startsAt: start,
      youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
    );

HomeWeekDay _day(List<MatchModel> matches, [List<CalendarEvent> events = const []]) =>
    buildHomeWeek(now: _now, matches: matches, events: events)[5];

void main() {
  group('phase d’un match', () {
    test('à venir / direct / terminé', () {
      expect(homeMatchPhase(_m('a', _sat(18, 30)), now: _now),
          HomeMatchPhase.upcoming);
      expect(
        homeMatchPhase(_m('b', _sat(18), status: MatchStatus.live), now: _now),
        HomeMatchPhase.live,
      );
      expect(
        homeMatchPhase(
          _m('c', _sat(18), status: MatchStatus.finished, s1: 2, s2: 1),
          now: _now,
        ),
        HomeMatchPhase.result,
      );
    });

    test('resté « à venir » longtemps après le coup d’envoi → résultat', () {
      final m = _m('a', _sat(18));
      expect(homeMatchPhase(m, now: _sat(19)), HomeMatchPhase.upcoming);
      expect(homeMatchPhase(m, now: _sat(21)), HomeMatchPhase.result);
    });
  });

  group('titre de la feuille du jour', () {
    test('un seul match → titre d’état', () {
      expect(
        homeWeekSheetTitle(_day([_m('a', _sat(18, 30))]), now: _now),
        'MATCH À VENIR',
      );
      expect(
        homeWeekSheetTitle(
          _day([_m('a', _sat(18), status: MatchStatus.live)]),
          now: _now,
        ),
        'EN DIRECT',
      );
      expect(
        homeWeekSheetTitle(
          _day([_m('a', _sat(18), status: MatchStatus.finished, s1: 1, s2: 0)]),
          now: _now,
        ),
        'RÉSULTAT',
      );
    });

    test('un seul événement → catégorie', () {
      expect(
        homeWeekSheetTitle(_day(const [], [_ev('e', _sat(20))]), now: _now),
        'ÉMISSION',
      );
    });

    test('plusieurs éléments → le jour', () {
      final day = _day(
        [
          _m('a', _sat(18, 30)),
          _m('b', _sat(18, 30), t1: 'Reims Sainte-Anne', t2: 'Bogny RC'),
        ],
        [_ev('e', _sat(20))],
      );
      expect(homeWeekSheetTitle(day, now: _now), 'SAMEDI 16 JANV.');
      final entries = homeWeekSheetEntries(day);
      expect(entries.map((e) => e.match?.id ?? e.event!.id), ['a', 'b', 'e']);
    });
  });

  group('carte riche', () {
    test('à venir : jour + heure de Paris, pas de score', () {
      final d = DvcrMatchCardData.fromMatch(_m('a', _sat(18, 30)), now: _now);
      expect(d.kicker, 'SAMEDI');
      expect(d.hour, '18:30');
      expect(d.dateLabel, 'SAM 16 JANV.');
      expect(d.hasScore, isFalse);
    });

    test('score jamais inventé', () {
      final played = DvcrMatchCardData.fromMatch(
        _m('a', _sat(18), status: MatchStatus.finished),
        now: _now,
      );
      expect(played.hasScore, isFalse);
      expect(played.subline, 'Score non communiqué');
      final upcomingWithStale = DvcrMatchCardData.fromMatch(
        _m('b', _sat(18), s1: 0, s2: 0),
        now: _now,
      );
      expect(upcomingWithStale.hasScore, isFalse);
    });

    test('live/current lancé : DIRECT, pas l’heure, pas de score inventé', () {
      final upcoming = _m('a', _sat(18, 30));
      final hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'a',
        scoreHome: 0,
        scoreAway: 0,
      );
      expect(homeMatchBroadcastLive(upcoming, hub), isTrue);
      expect(
        homeMatchPhase(upcoming, now: _now, hub: hub),
        HomeMatchPhase.live,
      );
      expect(
        homeWeekSheetTitle(_day([upcoming]), now: _now, hub: hub),
        'EN DIRECT',
      );
      final card = DvcrMatchCardData.fromMatch(upcoming, now: _now, hub: hub);
      expect(card.phase, HomeMatchPhase.live);
      expect(card.kicker, 'EN CE MOMENT');
      expect(card.hasScore, isFalse);
      final other = _m('b', _sat(20));
      expect(homeMatchPhase(other, now: _now, hub: hub), HomeMatchPhase.upcoming);
      final idle = DvcrMatchCardData.fromMatch(upcoming, now: _now);
      expect(idle.phase, HomeMatchPhase.upcoming);
      expect(idle.hour, '18:30');
    });
  });

  group('HomeWeekDaySheetBody', () {
    setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

    Future<void> pump(WidgetTester tester, HomeWeekDay day) {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: HomeWeekDaySheetBody(
                day: day,
                now: _now,
                detailBuilder: (_, e) => Text('détail ${e.match?.id}'),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('un match : détail direct, titre d’état', (tester) async {
      await pump(tester, _day([_m('a', _sat(18, 30))]));
      expect(find.text('MATCH À VENIR'), findsOneWidget);
      expect(find.text('détail a'), findsOneWidget);
      expect(find.byTooltip('Retour à la journée'), findsNothing);
    });

    testWidgets('plusieurs : pile → détail → retour', (tester) async {
      await pump(
        tester,
        _day([
          _m('a', _sat(18, 30)),
          _m('b', _sat(20), t1: 'Reims Sainte-Anne', t2: 'Bogny RC'),
        ]),
      );
      expect(find.text('SAMEDI 16 JANV.'), findsOneWidget);
      expect(find.byType(DvcrMatchCard), findsNWidgets(2));

      await tester.tap(find.byType(DvcrMatchCard).first);
      await tester.pumpAndSettle();
      expect(find.text('MATCH À VENIR'), findsOneWidget);
      expect(find.text('détail a'), findsOneWidget);

      await tester.tap(find.byTooltip('Retour à la journée'));
      await tester.pumpAndSettle();
      expect(find.text('SAMEDI 16 JANV.'), findsOneWidget);
      expect(find.byType(DvcrMatchCard), findsNWidgets(2));
    });

    testWidgets('feuille : match à venir lancé → EN DIRECT, pas l’heure',
        (tester) async {
      final day = _day([_m('a', _sat(18, 30))]);
      final hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'a',
        scoreHome: 0,
        scoreAway: 0,
      );
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeWeekDaySheetBody(
              day: day,
              now: _now,
              liveHub: hub,
            ),
          ),
        ),
      );
      expect(find.text('EN DIRECT'), findsOneWidget);
      expect(find.text('DIRECT'), findsOneWidget);
      expect(find.text('18:30'), findsNothing);
      expect(find.text('0 – 0'), findsNothing);
      expect(find.text('0-0'), findsNothing);
    });
  });

  testWidgets('pastille semaine : DIRECT si lancé, heure si à venir',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(390 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final match = _m('a', _sat(18, 30));
    final controller = PageController(initialPage: homeWeekPageForOffset(0));
    addTearDown(controller.dispose);

    Future<void> pump({required LiveHubState hub}) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeWeekStrip(
              weekOffset: 0,
              monday: homeWeekMondayAt(_now, 0),
              controller: controller,
              weekAt: (o) => o == 0
                  ? buildHomeWeek(now: _now, matches: [match])
                  : buildHomeWeek(now: _now, matches: const [], weekOffset: o),
              filter: HomeWeekFilter.tous,
              onFilterChanged: (_) {},
              liveHub: hub,
              dataRevision: hub.liveMatchId.hashCode,
            ),
          ),
        ),
      );
    }

    await pump(hub: LiveHubState.empty);
    await tester.pump();
    expect(find.text('18:30'), findsOneWidget);
    expect(find.text('DIRECT'), findsNothing);

    await pump(
      hub: const LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'a',
        scoreHome: 0,
        scoreAway: 0,
      ),
    );
    await tester.pump();
    expect(find.text('DIRECT'), findsOneWidget);
    expect(find.text('18:30'), findsNothing);
  });
}
