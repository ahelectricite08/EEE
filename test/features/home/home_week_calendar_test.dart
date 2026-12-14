import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEvent _ev(
  String id,
  DateTime start, {
  String category = 'emission',
  DateTime? end,
  String? yt = 'https://www.youtube.com/watch?v=abcdefghijk',
  bool published = true,
}) =>
    CalendarEvent(
      id: id,
      title: 'Événement $id',
      category: category,
      startsAt: start,
      endsAt: end,
      youtubeUrl: yt,
      published: published,
    );

void main() {
  group('pagination semaine (heure de Paris)', () {
    // Mercredi 16 déc. 2026, 10:00 Paris.
    final now = DateTime.utc(2026, 12, 16, 9);

    test('offset 0 / ±1 / +3 → lundis corrects', () {
      expect(homeWeekMondayAt(now, 0), DateTime.utc(2026, 12, 14));
      expect(homeWeekMondayAt(now, 1), DateTime.utc(2026, 12, 21));
      expect(homeWeekMondayAt(now, -1), DateTime.utc(2026, 12, 7));
      expect(homeWeekMondayAt(now, 3), DateTime.utc(2027, 1, 4));
    });

    test('passage d’année : semaine du 28 déc. 2026 → 3 janv. 2027', () {
      final monday = homeWeekMondayAt(now, 2);
      expect(monday, DateTime.utc(2026, 12, 28));
      final days = buildHomeWeek(now: now, matches: const [], weekOffset: 2);
      expect(days.first.day, DateTime.utc(2026, 12, 28));
      expect(days.last.day, DateTime.utc(2027, 1, 3));
      expect(days.every((d) => !d.isToday && !d.isPast), isTrue);
      expect(homeWeekRangeLabel(monday), '28 déc. – 3 janv. 2027');
    });

    test('changement d’heure (mars) : lundi → dimanche sans décalage', () {
      // Jeudi 19 mars 2026 ; heure d’été le dimanche 29 mars.
      final march = DateTime.utc(2026, 3, 19, 12);
      final days = buildHomeWeek(
        now: march,
        weekOffset: 1,
        matches: [
          // Dimanche 29 mars 23:30 Paris (UTC+2) = 21:30 UTC.
          MatchModel(
            id: 'late',
            team1: 'CS Sedan Ardennes',
            team2: 'Reims',
            date: DateTime.utc(2026, 3, 29, 21, 30),
            competition: 'Régional 1',
            status: MatchStatus.upcoming,
          ),
          // Lundi 23 mars 00:30 Paris (UTC+1) = dimanche 22 mars 23:30 UTC.
          MatchModel(
            id: 'early',
            team1: 'CS Sedan Ardennes',
            team2: 'Metz',
            date: DateTime.utc(2026, 3, 22, 23, 30),
            competition: 'Régional 1',
            status: MatchStatus.upcoming,
          ),
        ],
      );
      expect(days.first.day, DateTime.utc(2026, 3, 23));
      expect(days.first.matches.map((m) => m.id), ['early']);
      expect(days.last.day, DateTime.utc(2026, 3, 29));
      expect(days.last.matches.map((m) => m.id), ['late']);
    });

    test('changement d’heure (octobre) : semaine du 26 oct. 2026', () {
      final oct = DateTime.utc(2026, 10, 21, 10);
      expect(homeWeekMondayAt(oct, 1), DateTime.utc(2026, 10, 26));
      expect(homeWeekMondayAt(oct, 0), DateTime.utc(2026, 10, 19));
    });

    test('pages ↔ offsets et bornes −8 / +12', () {
      expect(homeWeekPageCount, 21);
      expect(homeWeekPageForOffset(0), 8);
      expect(homeWeekOffsetForPage(0), homeWeekMinOffset);
      expect(homeWeekOffsetForPage(homeWeekPageCount - 1), homeWeekMaxOffset);
    });

    test('titres', () {
      expect(homeWeekTitle(0, homeWeekMondayAt(now, 0)), 'CETTE SEMAINE');
      expect(homeWeekTitle(1, homeWeekMondayAt(now, 1)), 'SEMAINE PROCHAINE');
      expect(homeWeekTitle(-1, homeWeekMondayAt(now, -1)), 'SEMAINE DERNIÈRE');
      expect(homeWeekTitle(2, homeWeekMondayAt(now, 2)), 'SEMAINE DU 28 DÉC');
      expect(homeWeekTitle(3, homeWeekMondayAt(now, 3)), 'SEMAINE DU 4 JANV');
      expect(homeWeekRangeLabel(homeWeekMondayAt(now, 0)), '14 – 20 déc.');
    });

    test('bornes de lecture couvrent minuit Paris été comme hiver', () {
      final winter = homeWeekFetchRange(DateTime.utc(2026, 12, 14));
      // Lun 14 déc. 00:00 Paris = 13 déc. 23:00 UTC.
      expect(winter.start.isBefore(DateTime.utc(2026, 12, 13, 23)), isTrue);
      // Lun 21 déc. 00:00 Paris = 20 déc. 23:00 UTC.
      expect(winter.end.isAfter(DateTime.utc(2026, 12, 20, 23)), isTrue);
      final summer = homeWeekFetchRange(DateTime.utc(2026, 6, 15));
      expect(summer.start.isBefore(DateTime.utc(2026, 6, 14, 22)), isTrue);
      expect(summer.end.isAfter(DateTime.utc(2026, 6, 21, 22)), isTrue);
    });
  });

  group('événements du calendrier', () {
    final now = DateTime.utc(2026, 12, 16, 19, 30); // 20:30 Paris

    test('fenêtre du direct : fin explicite sinon début + 3 h', () {
      final a = _ev('a', DateTime.utc(2026, 12, 16, 19));
      expect(a.isOnAirAt(now), isTrue);
      expect(a.isOnAirAt(DateTime.utc(2026, 12, 16, 22)), isTrue);
      expect(a.isOnAirAt(DateTime.utc(2026, 12, 16, 22, 1)), isFalse);
      expect(a.isOnAirAt(DateTime.utc(2026, 12, 16, 18, 59)), isFalse);
      final b = _ev(
        'b',
        DateTime.utc(2026, 12, 16, 19),
        end: DateTime.utc(2026, 12, 16, 19, 20),
      );
      expect(b.isOnAirAt(now), isFalse);
    });

    test('direct retenu : lien YouTube, publié, catégorie active', () {
      final start = DateTime.utc(2026, 12, 16, 19);
      expect(liveCalendarEvent([_ev('x', start, yt: null)], now), isNull);
      expect(
        liveCalendarEvent([_ev('x', start, published: false)], now),
        isNull,
      );
      expect(
        liveCalendarEvent(
          [_ev('x', start)],
          now,
          categories: const [
            CalendarCategory(
              key: 'emission',
              label: 'Émission',
              colorHex: '#3D6489',
              enabled: false,
            ),
          ],
        ),
        isNull,
      );
      final older = _ev('old', DateTime.utc(2026, 12, 16, 18));
      final newer = _ev('new', start);
      expect(liveCalendarEvent([older, newer], now)!.id, 'new');
    });

    test('À l’affiche : le direct Sedan gagne toujours sur l’émission', () {
      final emission = _ev('e1', DateTime.utc(2026, 12, 16, 19));
      final next = MatchModel(
        id: 'r1_next',
        team1: 'CS Sedan Ardennes',
        team2: 'Châlons',
        date: DateTime.utc(2026, 12, 19, 14),
        competition: 'Régional 1',
        status: MatchStatus.upcoming,
      );
      final withEvent = resolveHomeAffiche(
        upcoming: [next],
        results: const [],
        hub: LiveHubState.empty,
        now: now,
        events: [emission],
      );
      expect(withEvent.isEvent, isTrue);
      expect(withEvent.isLive, isTrue);
      expect(withEvent.eventCategory!.label, 'Émission');
      expect(withEvent.canWatch, isTrue);

      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'r1_next',
        matchTeam1: 'CS Sedan Ardennes',
        matchTeam2: 'Châlons',
      );
      final withMatch = resolveHomeAffiche(
        upcoming: [next],
        results: const [],
        hub: hub,
        now: now,
        events: [emission],
      );
      expect(withMatch.isEvent, isFalse);
      expect(withMatch.match!.id, 'r1_next');
    });

    test(
        'semaine : événements rangés par jour Paris, légende = catégories présentes',
        () {
      final weekNow = DateTime.utc(2026, 12, 16, 9);
      final days = buildHomeWeek(
        now: weekNow,
        matches: const [],
        events: [
          // Jeudi 17 déc. 20:00 Paris.
          _ev('emi', DateTime.utc(2026, 12, 17, 19)),
          // Samedi 19 déc. 00:30 Paris = vendredi 23:30 UTC.
          _ev('fc', DateTime.utc(2026, 12, 18, 23, 30), category: 'dvcr_fc'),
          _ev('draft', DateTime.utc(2026, 12, 17, 18), published: false),
          // Semaine suivante : hors bandeau.
          _ev('later', DateTime.utc(2026, 12, 22, 19), category: 'coupe'),
        ],
      );
      expect(days[3].events.map((e) => e.id), ['emi']);
      expect(days[5].events.map((e) => e.id), ['fc']);
      expect(days[4].isEmpty, isTrue);
      final legend = homeWeekEventCategories(days, kDefaultCalendarCategories);
      expect(legend.map((c) => c.key), ['emission', 'dvcr_fc']);
    });

    test('catégories : lecture config, couleur invalide → encre, clé inconnue',
        () {
      final cats = parseCalendarCategories([
        {'key': 'emission', 'label': 'Émission', 'color': '#3D6489'},
        {'key': 'live', 'label': 'Live', 'color': 'rose fluo'},
        {'key': 'emission', 'label': 'Doublon'},
        {'label': 'sans clé'},
      ]);
      expect(cats.map((c) => c.key), ['emission', 'live']);
      expect(cats[1].colorHex, '#0A1C18');
      expect(parseCalendarCategories(null), kDefaultCalendarCategories);
      expect(calendarCategoryFor('mystere', cats).label, 'MYSTERE');
      expect(calendarColorFromHex('#3D6489'), 0xFF3D6489);
    });
  });
}
