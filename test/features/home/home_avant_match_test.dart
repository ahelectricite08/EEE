import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Samedi 19 déc. 2026, 15:00 à Paris.
final _kickoff = DateTime.utc(2026, 12, 19, 14);

MatchModel _match({MatchStatus status = MatchStatus.upcoming}) => MatchModel(
      id: 'r1_j14',
      team1: 'CS Sedan Ardennes',
      team2: 'ASPTT Châlons',
      date: _kickoff,
      competition: 'Régional 1',
      status: status,
    );

void main() {
  group('homeAvantMatchFor', () {
    test('match à venir → affiché, H-30 à l’heure de Paris', () {
      final a = homeAvantMatchFor(
        HomeAfficheState.next(match: _match()),
        now: DateTime.utc(2026, 12, 16, 9),
      );
      expect(a, isNotNull);
      expect(a!.onAir, isFalse);
      expect(a.startsAt, _kickoff.subtract(const Duration(minutes: 30)));
      expect(a.subtitle, 'Dès 14:30 · YouTube');
    });

    test('dans la fenêtre H-30 → en cours', () {
      final a = homeAvantMatchFor(
        HomeAfficheState.next(match: _match()),
        now: _kickoff.subtract(const Duration(minutes: 10)),
      );
      expect(a?.onAir, isTrue);
      expect(a?.subtitle, 'En ce moment · YouTube');
    });

    test('coup d’envoi passé → masqué', () {
      expect(
        homeAvantMatchFor(
          HomeAfficheState.next(match: _match()),
          now: _kickoff,
        ),
        isNull,
      );
    });

    test('match en direct → masqué', () {
      expect(
        homeAvantMatchFor(
          HomeAfficheState.live(
            match: _match(status: MatchStatus.live),
            scoreHome: 1,
            scoreAway: 0,
          ),
          now: _kickoff.subtract(const Duration(hours: 1)),
        ),
        isNull,
      );
    });

    test('match terminé → masqué', () {
      expect(
        homeAvantMatchFor(
          HomeAfficheState.next(match: _match(status: MatchStatus.finished)),
          now: _kickoff.subtract(const Duration(hours: 1)),
        ),
        isNull,
      );
    });

    test('événement du calendrier en direct → masqué', () {
      final event = CalendarEvent(
        id: 'debrief',
        title: 'Le Débrief',
        category: 'emission',
        startsAt: _kickoff.subtract(const Duration(days: 1)),
      );
      expect(
        homeAvantMatchFor(
          HomeAfficheState.event(
            event: event,
            eventCategory: kDefaultCalendarCategories.first,
          ),
          now: event.startsAt,
        ),
        isNull,
      );
    });
  });

  group('HomeAfficheCard · avant-match', () {
    setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

    Future<void> pump(WidgetTester tester, HomeAfficheState state,
        {VoidCallback? onTap}) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeAfficheCard(
              state: state,
              now: DateTime.utc(2026, 12, 16, 9),
              onTap: () {},
              onAvantMatchTap: onTap,
            ),
          ),
        ),
      );
    }

    testWidgets('à venir : ligne dans la carte, tap dédié', (tester) async {
      var taps = 0;
      await pump(
        tester,
        HomeAfficheState.next(match: _match()),
        onTap: () => taps++,
      );
      expect(find.text('L’avant-match DVCR'), findsOneWidget);
      expect(find.text('Dès 14:30 · YouTube'), findsOneWidget);
      expect(find.text('Billetterie'), findsNothing);
      await tester.tap(find.text('L’avant-match DVCR'));
      expect(taps, 1);
    });

    testWidgets('à venir + billetterie : zone coupée en 2', (tester) async {
      var avant = 0;
      var billets = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeAfficheCard(
              state: HomeAfficheState.next(match: _match()),
              now: DateTime.utc(2026, 12, 16, 9),
              onTap: () {},
              onAvantMatchTap: () => avant++,
              onBilletterieTap: () => billets++,
            ),
          ),
        ),
      );
      expect(find.text('Avant-match DVCR'), findsOneWidget);
      expect(find.text('Billetterie'), findsOneWidget);
      await tester.tap(find.text('Avant-match DVCR'));
      await tester.tap(find.text('Billetterie'));
      expect(avant, 1);
      expect(billets, 1);
    });

    testWidgets('en direct : pas de ligne avant-match', (tester) async {
      await pump(
        tester,
        HomeAfficheState.live(
          match: _match(status: MatchStatus.live),
          scoreHome: 1,
          scoreAway: 0,
        ),
        onTap: () {},
      );
      expect(find.text('L’avant-match DVCR'), findsNothing);
    });
  });
}
