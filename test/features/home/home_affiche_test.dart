import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

MatchModel _m(
  String id,
  String t1,
  String t2,
  DateTime date, {
  String competition = 'Régional 1',
  MatchStatus status = MatchStatus.upcoming,
  String? youtubeUrl,
  int? s1,
  int? s2,
}) =>
    MatchModel(
      id: id,
      team1: t1,
      team2: t2,
      date: date,
      competition: competition,
      status: status,
      youtubeUrl: youtubeUrl,
      score1: s1,
      score2: s2,
    );

void main() {
  group('parisWallClock', () {
    test('suit la base tz Europe/Paris (hiver, été, bascules)', () {
      tz_data.initializeTimeZones();
      final paris = tz.getLocation('Europe/Paris');
      final probes = <DateTime>[
        DateTime.utc(2026, 1, 15, 12),
        DateTime.utc(2026, 3, 29, 0, 59),
        DateTime.utc(2026, 3, 29, 1, 0),
        DateTime.utc(2026, 7, 4, 18, 30),
        DateTime.utc(2026, 10, 25, 0, 59),
        DateTime.utc(2026, 10, 25, 1, 0),
        DateTime.utc(2026, 12, 13, 23, 30),
        DateTime.utc(2027, 3, 28, 1, 0),
      ];
      for (final p in probes) {
        final ref = tz.TZDateTime.from(p, paris);
        final got = parisWallClock(p);
        expect(
          [got.year, got.month, got.day, got.hour, got.minute],
          [ref.year, ref.month, ref.day, ref.hour, ref.minute],
          reason: p.toIso8601String(),
        );
      }
    });

    test('heure et jour relatif', () {
      final now = DateTime.utc(2026, 12, 16, 9); // mer. 10:00 Paris
      final kick = DateTime.utc(2026, 12, 19, 14); // sam. 15:00 Paris
      expect(homeKickoffHour(kick), '15:00');
      expect(homeAfficheDateLabel(kick), 'SAM 19 DÉC.');
      expect(homeCountdownLabel(kick, now: now), 'Dans 3 jours');
      expect(
        homeCountdownLabel(DateTime.utc(2026, 12, 16, 19), now: now),
        'Aujourd’hui',
      );
      // 23:30 UTC le 16 = 00:30 le 17 à Paris → Demain.
      expect(
        homeCountdownLabel(DateTime.utc(2026, 12, 16, 23, 30), now: now),
        'Demain',
      );
    });
  });

  group('resolveHomeAffiche', () {
    final now = DateTime.utc(2026, 12, 16, 9);
    final sedanNext = _m(
      's1',
      'CS Sedan Ardennes',
      'FC Chaumont',
      DateTime.utc(2026, 12, 19, 14),
      youtubeUrl: 'https://youtu.be/abcdefghijk?si=track',
    );
    final otherEarlier = _m(
      'o1',
      'Reims B',
      'Épernay',
      DateTime.utc(2026, 12, 18, 18),
    );

    test('direct : hub live ciblant le match → DIRECT, score du hub, flux hub', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 's1',
        scoreHome: 2,
        scoreAway: 1,
        minute: 67,
        chronoRunning: false,
        matchStreamUrl: 'https://www.youtube.com/watch?v=LIVE1234567&si=x',
      );
      final s = resolveHomeAffiche(
        upcoming: [otherEarlier, sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.live);
      expect(s.match!.id, 's1');
      expect(s.scoreHome, 2);
      expect(s.scoreAway, 1);
      expect(s.minuteLabel, isNotNull);
      expect(s.watchUrl, 'https://www.youtube.com/watch?v=LIVE1234567');
    });

    test('direct sans diffusion hub → retombe sur youtubeUrl du match', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 's1',
        matchStreamBroadcast: false,
        matchStreamUrl: 'https://www.youtube.com/watch?v=LIVE1234567',
      );
      final s = resolveHomeAffiche(
        upcoming: [sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      expect(s.isLive, isTrue);
      expect(s.watchUrl, 'https://www.youtube.com/watch?v=abcdefghijk');
    });

    test('hub isTestLive → accueil ignore le direct (prochain Sedan)', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        isTestLive: true,
        liveMatchId: 'test_admin_live',
        scoreHome: 3,
        scoreAway: 0,
        matchTeam1: 'US Carton Jaune',
        matchTeam2: 'Olympique Bidon',
      );
      final s = resolveHomeAffiche(
        upcoming: [otherEarlier, sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.next);
      expect(s.match!.id, 's1');
    });

    test('hub isTestLive + includeTestLive → admin voit le sandbox', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        isTestLive: true,
        liveMatchId: 'test_admin_live',
        scoreHome: 3,
        scoreAway: 0,
        matchTeam1: 'US Carton Jaune',
        matchTeam2: 'Olympique Bidon',
      );
      final s = resolveHomeAffiche(
        upcoming: [otherEarlier, sedanNext],
        results: const [],
        hub: hub,
        now: now,
        includeTestLive: true,
      );
      expect(s.kind, HomeAfficheKind.live);
      expect(s.match!.id, 'test_admin_live');
      expect(s.scoreHome, 3);
    });

    test('pas de direct → prochain match Sedan (ignore les autres clubs)', () {
      final s = resolveHomeAffiche(
        upcoming: [otherEarlier, sedanNext],
        results: const [],
        hub: LiveHubState.empty,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.next);
      expect(s.match!.id, 's1');
      expect(s.hasScore, isFalse);
      expect(s.canWatch, isTrue);
    });

    test('hub live hors cache → direct reconstitué du hub, jamais un autre match', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'fff_r2_99',
        matchTeam1: 'CS Sedan Ardennes 2',
        matchTeam2: 'Revin',
        scoreHome: 0,
        scoreAway: 0,
      );
      final s = resolveHomeAffiche(
        upcoming: [sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.live);
      expect(s.match!.id, 'fff_r2_99');
      expect(s.match!.team2, 'Revin');
    });

    test('hub live sans équipes ni match connu → pas de faux direct', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'ghost',
      );
      final s = resolveHomeAffiche(
        upcoming: [sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.next);
    });

    test('détails du direct : faits de jeu par côté, cartons, raccourcis', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 's1',
        matchTeam1: 'CS Sedan Ardennes',
        matchTeam2: 'FC Chaumont',
        yellowAway: 2,
        liveStatsToggleOn: true,
        liveLineupOnCard: true,
        matchStreamBroadcast: false,
        timelineEvents: [
          {'type': 'goal', 'minute': 12, 'player': 'Diallo', 'isHome': true},
          {'type': 'goal', 'minute': 54, 'player': 'Martin', 'team': 'CS Sedan'},
          {'type': 'goal', 'minute': 61, 'player': 'Roux', 'side': 'away'},
          {'type': 'goal', 'minute': 70, 'player': 'Bah', 'isHome': true},
          {'type': 'comment', 'minute': 71},
        ],
      );
      final s = resolveHomeAffiche(
        upcoming: [sedanNext],
        results: const [],
        hub: hub,
        now: now,
      );
      final d = s.liveDetails!;
      expect(
        d.events.where((e) => e.homeSide).map((e) => e.label),
        ['Bah', 'Martin'],
      );
      expect(d.events.where((e) => !e.homeSide).map((e) => e.label), ['Roux']);
      expect(d.yellowAway, 2);
      expect(d.statsAvailable, isTrue);
      expect(d.lineupAvailable, isTrue);
      expect(d.noVideo, isTrue);
      expect(s.watchUrl, 'https://www.youtube.com/watch?v=abcdefghijk');
    });

    test('rien à l’affiche → none', () {
      final past = _m(
        'p',
        'CS Sedan Ardennes',
        'X',
        DateTime.utc(2026, 12, 1),
        status: MatchStatus.finished,
        s1: 1,
        s2: 0,
      );
      final s = resolveHomeAffiche(
        upcoming: [otherEarlier],
        results: [past],
        hub: LiveHubState.empty,
        now: now,
      );
      expect(s.kind, HomeAfficheKind.none);
      expect(s.match, isNull);
    });
  });

  group('buildHomeWeek', () {
    final now = DateTime.utc(2026, 12, 16, 9); // mercredi 16 déc.

    test('lundi → dimanche en heure de Paris, aujourd’hui / passé', () {
      final week = buildHomeWeek(
        now: now,
        matches: [
          // dim. 13 23:30 UTC = lun. 14 00:30 Paris → lundi
          _m('a', 'CS Sedan Ardennes', 'A', DateTime.utc(2026, 12, 13, 23, 30)),
          // dim. 20 23:30 UTC = lun. 21 Paris → semaine suivante
          _m('b', 'CS Sedan Ardennes', 'B', DateTime.utc(2026, 12, 20, 23, 30)),
          _m('c', 'Reims B', 'C', DateTime.utc(2026, 12, 19, 18)),
          _m('d', 'CS Sedan Ardennes', 'D', DateTime.utc(2026, 12, 19, 19)),
          _m('d', 'CS Sedan Ardennes', 'D', DateTime.utc(2026, 12, 19, 19)),
        ],
      );
      expect(week, hasLength(7));
      expect(week.first.day.weekday, DateTime.monday);
      expect(week.first.day.day, 14);
      expect(week.last.day.weekday, DateTime.sunday);
      expect(week.first.matches.map((m) => m.id), ['a']);
      expect(week[2].isToday, isTrue);
      expect(week[1].isPast, isTrue);
      expect(week[3].isPast, isFalse);
      // Samedi : dédoublonné, Sedan d’abord malgré l’heure plus tardive.
      expect(week[5].matches.map((m) => m.id), ['d', 'c']);
      expect(week.expand((d) => d.matches).any((m) => m.id == 'b'), isFalse);
    });

    test('bascule heure d’été : dim. 29 mars 22:30 UTC = lun. 30 Paris', () {
      final week = buildHomeWeek(
        now: DateTime.utc(2026, 3, 25, 10),
        matches: [
          _m('late', 'CS Sedan Ardennes', 'X', DateTime.utc(2026, 3, 29, 22, 30)),
          _m('sun', 'CS Sedan Ardennes', 'Y', DateTime.utc(2026, 3, 29, 13)),
        ],
      );
      expect(week.last.matches.map((m) => m.id), ['sun']);
      expect(homeKickoffHour(DateTime.utc(2026, 3, 29, 13)), '15:00');
    });
  });

  group('filterHomeWeekMatches', () {
    final d = DateTime.utc(2026, 12, 19, 14);
    final sedanR1 = _m('1', 'CS Sedan Ardennes', 'A', d);
    final otherR1 = _m('2', 'Reims B', 'B', d);
    final sedanR2 = _m('fff_r2_3', 'CS Sedan Ardennes 2', 'C', d,
        competition: 'Régional 2');
    final otherR2 = _m('fff_r2_4', 'Charleville 2', 'D', d,
        competition: 'Régional 2');
    final all = [sedanR1, otherR1, sedanR2, otherR2];

    test('Tous : R1 complet + R2 de Sedan seulement', () {
      final ids = filterHomeWeekMatches(all, HomeWeekFilter.tous)
          .map((m) => m.id);
      expect(ids, ['1', '2', 'fff_r2_3']);
    });

    test('Favoris : CSSA par défaut, sinon équipe du profil', () {
      expect(
        filterHomeWeekMatches(all, HomeWeekFilter.favoris).map((m) => m.id),
        ['1', 'fff_r2_3'],
      );
      expect(
        filterHomeWeekMatches(
          all,
          HomeWeekFilter.favoris,
          favoriteTeam: 'Reims B',
        ).map((m) => m.id),
        ['2'],
      );
    });

    test('teintes compétition', () {
      expect(homeCompetitionTone(sedanR1), HomeCompetitionTone.r1);
      expect(homeCompetitionTone(sedanR2), HomeCompetitionTone.r2);
      expect(
        homeCompetitionTone(_m('x', 'A', 'B', d, competition: 'Coupe de France')),
        HomeCompetitionTone.cup,
      );
    });

    test('bâtons semainier : favori / autre / coupe', () {
      expect(
        homeWeekMarkerTone(sedanR1),
        HomeWeekMarkerTone.favorite,
      );
      expect(
        homeWeekMarkerTone(otherR1),
        HomeWeekMarkerTone.other,
      );
      expect(
        homeWeekMarkerTone(
          _m('c', 'CS Sedan Ardennes', 'A', d, competition: 'Coupe de France'),
        ),
        HomeWeekMarkerTone.cup,
      );
      expect(
        homeWeekMarkerTone(otherR1, favoriteTeam: 'Reims B'),
        HomeWeekMarkerTone.favorite,
      );
      expect(
        homeWeekMarkerTone(sedanR1, favoriteTeam: 'Reims B'),
        HomeWeekMarkerTone.other,
      );
    });

    test('légende semainier : nom d’équipe / Régional 1 / Coupe', () {
      expect(homeWeekFavoriteLegendLabel(null), 'CSSA');
      expect(homeWeekFavoriteLegendLabel(''), 'CSSA');
      expect(homeWeekFavoriteLegendLabel('CS Sedan Ardennes'), 'CSSA');
      expect(homeWeekFavoriteLegendLabel('Reims B'), 'Reims B');
      expect(
        homeWeekMarkerShort(HomeWeekMarkerTone.favorite),
        'CSSA',
      );
      expect(
        homeWeekMarkerShort(
          HomeWeekMarkerTone.favorite,
          favoriteTeam: 'Thaon ES',
        ),
        'Thaon ES',
      );
      expect(
        homeWeekMarkerShort(HomeWeekMarkerTone.other),
        'Régional 1',
      );
      expect(
        homeWeekMarkerShort(HomeWeekMarkerTone.cup),
        'Coupe',
      );
    });

    test('jour multi-match : 2ᵉ entrée au ton distinct (vert+rouge)', () {
      final sedan = _m(
        's',
        'CS Sedan Ardennes',
        'Thaon',
        DateTime.utc(2026, 12, 20, 13, 30),
      );
      final other = _m(
        'o',
        'Metz C',
        'Amnéville',
        DateTime.utc(2026, 12, 20, 13, 30),
      );
      final cup = _m(
        'c',
        'Prix',
        'Reims',
        DateTime.utc(2026, 12, 20, 15),
        competition: 'Coupe de France',
      );
      final entries = <Object>[sedan, other, cup];
      final visible = homeWeekVisibleDayEntries(
        entries,
        crest: sedan,
        favoriteTeam: null,
      );
      expect(visible, [sedan, other]);
      expect(
        homeWeekDayMatchTones([sedan, other]),
        [HomeWeekMarkerTone.favorite, HomeWeekMarkerTone.other],
      );
      expect(
        homeWeekDayMatchTones([sedan, cup]),
        [HomeWeekMarkerTone.favorite, HomeWeekMarkerTone.cup],
      );
    });

    test('heure colonne : une seule, +N seulement si un bâton', () {
      final early = _m(
        'a',
        'Metz C',
        'Amnéville',
        DateTime.utc(2026, 12, 20, 11, 30),
      );
      final late = _m(
        'b',
        'CS Sedan Ardennes',
        'Thaon',
        DateTime.utc(2026, 12, 20, 13, 30),
      );
      expect(homeWeekDayLeadEntry([late, early]), early);
      // Deux tons → pas de +N.
      expect(
        homeWeekDayTimeSummary(
          [early, late],
          distinctMarkerTones: 2,
        ),
        '12:30',
      );
      // Un ton → +N OK.
      expect(
        homeWeekDayTimeSummary(
          [early, early, early, early],
          distinctMarkerTones: 1,
        ),
        '12:30 +3',
      );
    });
  });
}
