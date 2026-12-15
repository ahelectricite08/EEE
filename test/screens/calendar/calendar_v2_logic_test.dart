import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/sedan_squad.dart';
import 'package:dvcr/screens/calendar/theme/calendar_theme.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_logic.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_style.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/calendar_v2_fixtures.dart';

void main() {
  group('heure de Paris', () {
    test('bascules été / hiver 2026 à 01:00 UTC', () {
      expect(isParisSummerTime(DateTime.utc(2026, 3, 29, 0, 59)), isFalse);
      expect(isParisSummerTime(DateTime.utc(2026, 3, 29, 1)), isTrue);
      expect(isParisSummerTime(DateTime.utc(2026, 10, 25, 0, 59)), isTrue);
      expect(isParisSummerTime(DateTime.utc(2026, 10, 25, 1)), isFalse);
    });

    test('jour et heure lus à Paris, pas dans le fuseau du téléphone', () {
      // 23 h 30 UTC un 14 décembre = 0 h 30 le 15 à Paris.
      final lateNight = DateTime.utc(2026, 12, 14, 23, 30);
      expect(parisDay(lateNight), DateTime.utc(2026, 12, 15));
      expect(calendarClock(lateNight), '00:30');
      // Été : UTC+2.
      final summer = DateTime.utc(2026, 6, 30, 22, 30);
      expect(parisDay(summer), DateTime.utc(2026, 7, 1));
      expect(calendarHourShort(DateTime.utc(2026, 8, 22, 16)), '18h');
      expect(calendarHourShort(DateTime.utc(2026, 12, 19, 17, 30)), '18h30');
    });

    test('calendarDayToneMarks : favori + autre R1 = deux tons', () {
      final favEntry = CalendarEntry.match(
        fixtureMatch(
          's',
          'CS Sedan Ardennes',
          'Thaon',
          DateTime.utc(2026, 12, 20, 13, 30),
        ),
        category: CalendarCat.r1,
      );
      final other = CalendarEntry.match(
        fixtureMatch(
          'o',
          'Metz C',
          'Amnéville',
          DateTime.utc(2026, 12, 20, 14),
        ),
        category: CalendarCat.r1,
      );
      final marks = calendarDayToneMarks([other, favEntry]);
      expect(marks.map((e) => e.id), ['m:s', 'm:o']);
      expect(
        calendarMatchMarkColor(
          isCup: false,
          isFavorite: true,
          fallback: CalendarV2Palette.r1,
        ),
        CalendarTheme.green,
      );
      expect(
        calendarMatchMarkColor(
          isCup: false,
          isFavorite: false,
          fallback: CalendarV2Palette.r1,
        ),
        CalendarV2Palette.otherTeam,
      );
      expect(
        calendarMatchMarkColor(
          isCup: true,
          isFavorite: true,
          fallback: CalendarV2Palette.r1,
        ),
        homeCupBlue,
      );
      expect(CalendarV2Palette.coupeMark, homeCupBlue);
    });

    test('calendarDayHourSummary : une heure +N', () {
      final a = CalendarEntry.match(
        fixtureMatch(
          'a',
          'A',
          'B',
          DateTime.utc(2026, 12, 20, 13, 30),
        ),
        category: CalendarCat.r1,
      );
      final b = CalendarEntry.match(
        fixtureMatch(
          'b',
          'C',
          'D',
          DateTime.utc(2026, 12, 20, 15),
        ),
        category: CalendarCat.r1,
      );
      expect(calendarDayHourSummary([a]), '14h30');
      expect(calendarDayHourSummary([a, b]), '14h30 +1');
      expect(calendarDayHourSummary([a, b, b]), '14h30 +2');
    });
  });

  group('en-têtes de jour', () {
    final today = DateTime.utc(2026, 12, 14);

    test('aujourd’hui / demain / hier / date courte', () {
      expect(calendarDayHeaderLabel(today, today), "AUJOURD'HUI");
      expect(
          calendarDayHeaderLabel(DateTime.utc(2026, 12, 15), today), 'DEMAIN');
      expect(calendarDayHeaderLabel(DateTime.utc(2026, 12, 13), today), 'HIER');
      expect(
        calendarDayHeaderLabel(DateTime.utc(2026, 12, 17), today),
        'JEU 17 DÉC',
      );
      expect(
        calendarDayHeaderLabel(DateTime.utc(2027, 1, 1), today),
        'VEN 1 JANV 2027',
      );
    });

    test('kicker de carte : jour de semaine dans les 6 jours', () {
      expect(calendarCardDayKicker(DateTime.utc(2026, 12, 17), today), 'JEUDI');
      expect(
        calendarCardDayKicker(DateTime.utc(2026, 12, 24), today),
        'JEU 24 DÉC',
      );
    });

    test('groupes par jour parisien, croissant / décroissant', () {
      final entries = [
        CalendarEntry.match(
          fixtureMatch('a', sedan, 'X', DateTime.utc(2026, 12, 14, 23, 30)),
          category: CalendarCat.r1,
        ),
        CalendarEntry.match(
          fixtureMatch('b', 'Y', 'Z', DateTime.utc(2026, 12, 15, 13)),
          category: CalendarCat.r1,
        ),
        CalendarEntry.match(
          fixtureMatch('c', sedan, 'W', DateTime.utc(2026, 12, 15, 17)),
          category: CalendarCat.r1,
        ),
        CalendarEntry.match(
          fixtureMatch('d', 'Q', sedan, DateTime.utc(2026, 12, 13, 14)),
          category: CalendarCat.r1,
        ),
      ];
      final asc = groupCalendarEntriesByDay(entries, descending: false);
      expect(asc.map((g) => g.day), [
        DateTime.utc(2026, 12, 13),
        DateTime.utc(2026, 12, 15),
      ]);
      // Le 15 : CSSA d’abord (a puis c), puis le match sans Sedan.
      expect(asc[1].entries.map((e) => e.match!.id), ['a', 'c', 'b']);

      final desc = groupCalendarEntriesByDay(entries, descending: true);
      expect(desc.first.day, DateTime.utc(2026, 12, 15));
      expect(desc.first.entries.map((e) => e.match!.id), ['c', 'a', 'b']);
    });
  });

  group('À venir / Passés', () {
    final now = paris(2026, 12, 12, 18, 35);

    test('live/current : à venir mais lancé = en direct', () {
      final now = paris(2026, 12, 14, 10);
      final launched = fixtureMatch(
        'demain',
        sedan,
        'Épinal',
        paris(2026, 12, 15, 2, 28),
      );
      final other = fixtureMatch('autre', 'A', 'B', paris(2026, 12, 15, 16));
      final hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'demain',
      );
      final onAir = CalendarEntry.match(launched, category: CalendarCat.r1);
      final idle = CalendarEntry.match(other, category: CalendarCat.r1);
      expect(onAir.isLive(now), isFalse);
      expect(onAir.isLive(now, hub: hub), isTrue);
      expect(idle.isLive(now, hub: hub), isFalse);
      expect(onAir.isUpcoming(now), isTrue);
    });

    test('live en à venir, coup d’envoi passé en passés', () {
      final live = fixtureMatch(
        'live',
        'Bar',
        sedan,
        paris(2026, 12, 12, 18),
        status: MatchStatus.live,
      );
      final staleUpcoming =
          fixtureMatch('stale', sedan, 'X', paris(2026, 12, 12, 15));
      final finishedEarly = fixtureMatch(
        'fin',
        sedan,
        'Y',
        paris(2026, 12, 5, 18),
        status: MatchStatus.finished,
        score1: 2,
        score2: 0,
      );
      final later = fixtureMatch('later', sedan, 'Z', paris(2026, 12, 19, 18));
      final entries = [
        for (final m in [later, finishedEarly, live, staleUpcoming])
          CalendarEntry.match(m, category: CalendarCat.r1),
      ];
      final split = splitCalendarEntries(entries, now);
      expect(split.upcoming.map((e) => e.match!.id), ['live', 'later']);
      expect(split.past.map((e) => e.match!.id), ['stale', 'fin']);
    });

    test('événement : à venir tant que la fenêtre de direct court', () {
      final onAir = CalendarEvent(
        id: 'e1',
        title: 'Direct',
        category: 'emission',
        startsAt: paris(2026, 12, 12, 17),
        youtubeUrl: 'https://youtu.be/x',
      );
      final done = CalendarEvent(
        id: 'e2',
        title: 'Hier',
        category: 'emission',
        startsAt: paris(2026, 12, 11, 20),
        endsAt: paris(2026, 12, 11, 21),
      );
      final split = splitCalendarEntries(
        [CalendarEntry.event(onAir), CalendarEntry.event(done)],
        now,
      );
      expect(split.upcoming.single.event!.id, 'e1');
      expect(split.upcoming.single.isLive(now), isTrue);
      expect(split.past.single.event!.id, 'e2');
    });
  });

  group('catégories et filtre', () {
    final entries = calendarEntriesFrom(
      r1: fixtureR1(),
      r2: fixtureR2(),
      events: fixtureEvents(),
    );

    List<String> ids(CalendarFilter f) => [
          for (final e in entries)
            if (calendarEntryPasses(e, f)) e.match?.id ?? e.event!.id,
        ];

    test('catégorie déduite de la compétition / collection', () {
      expect(
        calendarMatchCategory(fixtureMatch('x', sedan, 'A', fixtureNow)),
        CalendarCat.r1,
      );
      expect(
        calendarMatchCategory(
          fixtureMatch('x', sedan, 'A', fixtureNow,
              competition: 'Coupe de France'),
        ),
        CalendarCat.coupe,
      );
      expect(
        calendarMatchCategory(
          fixtureMatch('x', sedan, 'A', fixtureNow,
              competition: 'Match Amical'),
        ),
        CalendarCat.amical,
      );
      expect(
        calendarMatchCategory(
          fixtureMatch('x', sedanB, 'A', fixtureNow, competition: ''),
          fromR2: true,
        ),
        CalendarCat.r2,
      );
    });

    test('Tous : toutes équipes + événements ; R2 Sedan incluse', () {
      final all = ids(const CalendarFilter(tab: CalendarCat.tous));
      expect(all, containsAll(['r1_bar', 'r1_reims_amn', 'cup_prix', 'ev_fc']));
      expect(all, containsAll(['fff_r2_givet', 'fff_r2_charleville']));
      final foreignR2 = CalendarEntry.match(
        fixtureMatch(
          'r2_foreign',
          'Bogny FC',
          'Prix B',
          paris(2026, 12, 20, 15),
          competition: 'Régional 2',
        ),
        category: CalendarCat.r2,
      );
      expect(
        calendarEntryPasses(
          foreignR2,
          const CalendarFilter(tab: CalendarCat.tous),
        ),
        isFalse,
      );
      expect(
        calendarEntryPasses(
          foreignR2,
          const CalendarFilter(tab: CalendarCat.planning),
        ),
        isTrue,
      );
    });

    test('planning : R1, R2 hors Sedan, coupes et événements', () {
      final all = ids(const CalendarFilter(tab: CalendarCat.planning));
      expect(
        all,
        containsAll([
          'r1_bar',
          'r1_reims_amn',
          'cup_prix',
          'fff_r2_givet',
          'fff_r2_charleville',
          'ev_fc',
          'ev_avant',
        ]),
      );
      expect(
        calendarEntryPasses(
          CalendarEntry.match(
            fixtureMatch(
              'r2_foreign',
              'Bogny FC',
              'Prix B',
              paris(2026, 12, 20, 15),
              competition: 'Régional 2',
            ),
            category: CalendarCat.r2,
          ),
          const CalendarFilter(tab: CalendarCat.planning),
        ),
        isTrue,
      );
      expect(calendarTabNeedsR1(CalendarCat.planning), isTrue);
      expect(calendarTabNeedsR2(CalendarCat.planning), isTrue);
    });

    test('★ Favoris sans équipe : vide', () {
      expect(ids(const CalendarFilter(tab: CalendarCat.favoris)), isEmpty);
    });

    test('★ Favoris : uniquement l’équipe choisie, sans événements', () {
      final sedan = ids(
        const CalendarFilter(
          tab: CalendarCat.favoris,
          favoriteTeam: 'CS Sedan Ardennes',
        ),
      );
      expect(sedan, containsAll(['r1_bar', 'cup_prix', 'fff_r2_givet']));
      expect(sedan, isNot(contains('r1_reims_amn')));
      expect(sedan, isNot(contains('ev_fc')));

      final reims = ids(
        const CalendarFilter(
          tab: CalendarCat.favoris,
          favoriteTeam: 'Reims Sainte-Anne',
        ),
      );
      expect(reims, contains('r1_reims_amn'));
      expect(reims, isNot(contains('r1_bar')));
    });

    test('R1 / R2 / Coupes / événement = catégorie seule', () {
      final r1 = ids(const CalendarFilter(tab: CalendarCat.r1));
      expect(r1, containsAll(['r1_bar', 'r1_epinal', 'r1_reims_amn']));
      expect(r1, isNot(contains('cup_prix')));
      expect(r1, isNot(contains('ev_avant')));
      expect(
        ids(const CalendarFilter(tab: CalendarCat.r2)),
        ['fff_r2_givet', 'fff_r2_charleville'],
      );
      expect(ids(const CalendarFilter(tab: CalendarCat.coupe)), ['cup_prix']);
      expect(
        ids(const CalendarFilter(tab: 'emission')),
        ['ev_debrief_7', 'ev_debrief_14', 'ev_avant'],
      );
    });

    test('événement d’une catégorie désactivée masqué', () {
      final hidden = calendarEntriesFrom(
        events: fixtureEvents(),
        categories: const [
          CalendarCategory(
            key: 'emission',
            label: 'Émission',
            colorHex: '#3D6489',
            enabled: false,
          ),
        ],
      );
      expect(hidden.map((e) => e.event!.id), ['ev_fc']);
    });

    test('onglets : Tous + Favoris + R1/R2/Coupes, jamais Émission/DVCR FC',
        () {
      expect(
        calendarTabKeys(eventCategories: kDefaultCalendarCategories),
        ['favoris', 'r1', 'r2', 'coupe'],
      );
      expect(
        calendarTabKeys(
          eventCategories: const [
            CalendarCategory(key: 'emission', label: 'É', colorHex: '#3D6489'),
            CalendarCategory(
              key: 'dvcr_fc',
              label: 'FC',
              colorHex: '#C0682C',
            ),
          ],
          presentMatchCategories: {CalendarCat.amical},
        ),
        ['favoris', 'r1', 'r2', 'coupe'],
      );
      expect(calendarTabShowsClassement(CalendarCat.r1), isTrue);
      expect(calendarTabShowsClassement(CalendarCat.r2), isTrue);
      expect(calendarTabShowsClassement(CalendarCat.coupe), isFalse);
      expect(calendarTabShowsClassement(CalendarCat.favoris), isFalse);
      expect(calendarTabShowsClassement(CalendarCat.tous), isFalse);
      expect(calendarTabShowsEffectif(CalendarCat.r1), isTrue);
      expect(calendarTabShowsEffectif(CalendarCat.r2), isTrue);
      expect(calendarTabShowsEffectif(CalendarCat.coupe), isFalse);
      expect(calendarTabShowsEffectif(CalendarCat.favoris), isFalse);
      expect(calendarEffectifTeamForTab(CalendarCat.r1), SedanSquadTeam.r1);
      expect(calendarEffectifTeamForTab(CalendarCat.r2), SedanSquadTeam.r2);
    });
  });

  group('actions carte (rappel / prono)', () {
    test('Sedan R1 à venir : rappel + prono', () {
      final m = fixtureMatch(
        's',
        sedan,
        'Bar-le-Duc FC',
        paris(2026, 12, 19, 18),
      );
      final a = calendarMatchActions(m, now: fixtureNow);
      expect(a.reminder, isTrue);
      expect(a.pronoEligible, isTrue);
      expect(a.pronoCanStart, isTrue);
      expect(a.compo, isTrue);
    });

    test('trop tôt (avant J-7) : countdown visible, pas encore jouable', () {
      final m = fixtureMatch(
        'far',
        sedan,
        'Épinal',
        paris(2027, 1, 16, 18),
      );
      final a = calendarMatchActions(m, now: fixtureNow);
      expect(a.pronoEligible, isTrue);
      expect(a.pronoCanStart, isFalse);
      expect(a.pronoSoon, isTrue);
      expect(a.compoCanStart, isFalse);
      expect(a.compoSoon, isTrue);
      expect(a.compo, isTrue);
      expect(a.reminder, isTrue);
    });

    test('compo fermée 24 h avant, prono encore ouvert', () {
      final kickoff = fixtureNow.add(const Duration(hours: 20));
      final m = fixtureMatch('soon', sedan, 'Thaon ES', kickoff);
      final a = calendarMatchActions(m, now: fixtureNow);
      expect(a.pronoCanStart, isTrue);
      expect(a.compoCanStart, isFalse);
      expect(a.compoSoon, isFalse);
      expect(a.compo, isFalse);
    });

    test('autre club R1 : prono score oui, rappel/compo non', () {
      final m = fixtureMatch(
        'o',
        'Hettange GDE FC',
        'Villerupt Thil ES',
        paris(2026, 12, 19, 14, 30),
      );
      final a = calendarMatchActions(m, now: fixtureNow);
      expect(a.reminder, isFalse);
      expect(a.pronoEligible, isTrue);
      expect(a.pronoCanStart, isTrue);
      expect(a.compo, isFalse);
    });

    test('R2 : jamais de prono, rappel seulement Sedan', () {
      final sedanR2 = fixtureMatch(
        'r2s',
        sedanB,
        'Givet AS',
        paris(2026, 12, 20, 15),
        competition: 'Régional 2',
      );
      final otherR2 = fixtureMatch(
        'r2o',
        'Charleville B',
        'Bogny FC',
        paris(2026, 12, 20, 15),
        competition: 'Régional 2',
      );
      expect(calendarMatchActions(sedanR2, now: fixtureNow).reminder, isTrue);
      expect(calendarMatchActions(sedanR2, now: fixtureNow).compo, isFalse);
      expect(
        calendarMatchActions(sedanR2, now: fixtureNow).pronoEligible,
        isFalse,
      );
      expect(calendarMatchActions(otherR2, now: fixtureNow).reminder, isFalse);
      expect(
        calendarMatchActions(otherR2, now: fixtureNow).pronoEligible,
        isFalse,
      );
    });

    test('direct avant le coup d’envoi : plus de nouveau prono', () {
      final m = fixtureMatch(
        'demain',
        sedan,
        'Épinal',
        paris(2026, 12, 16, 20),
      );
      final open = calendarMatchActions(m, now: fixtureNow);
      expect(open.pronoCanStart, isTrue);
      expect(open.reminder, isTrue);
      final onAir = calendarMatchActions(
        m,
        now: fixtureNow,
        hub: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          liveMatchId: 'demain',
        ),
      );
      expect(onAir.pronoCanStart, isFalse);
      expect(onAir.reminder, isFalse);
      expect(
        calendarMatchActions(
          m,
          now: fixtureNow,
          hub: const LiveHubState(
            isMatchLive: true,
            isEmissionLive: false,
            liveMatchId: 'autre',
          ),
        ).pronoCanStart,
        isTrue,
      );
      final statusLive = fixtureMatch(
        'demain',
        sedan,
        'Épinal',
        paris(2026, 12, 16, 20),
        status: MatchStatus.live,
      );
      expect(
        calendarMatchActions(statusLive, now: fixtureNow).pronoCanStart,
        isFalse,
      );
      expect(
        calendarMatchActions(statusLive, now: fixtureNow).reminder,
        isFalse,
      );
    });

    test('partage du direct : YouTube d’abord, sinon rien', () {
      final m = fixtureMatch(
        'demain',
        sedan,
        'Épinal',
        paris(2026, 12, 16, 20),
        youtubeUrl: 'https://youtu.be/abcdefghijk',
      );
      expect(calendarLiveShareUrl(m), isNull);

      final hubOnly = calendarLiveShareUrl(
        fixtureMatch('demain', sedan, 'Épinal', paris(2026, 12, 16, 20)),
        hub: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          liveMatchId: 'demain',
          matchStreamUrl: 'https://www.youtube.com/watch?v=abcdefghijk&si=track',
        ),
      );
      expect(hubOnly, 'https://www.youtube.com/watch?v=abcdefghijk');

      final preferYoutube = calendarLiveShareUrl(
        m,
        hub: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          liveMatchId: 'demain',
          matchStreamUrl: 'https://live.dvcr.fr/dvcr/index.m3u8',
        ),
      );
      expect(preferYoutube, 'https://www.youtube.com/watch?v=abcdefghijk');
      expect(
        calendarLiveShareText(m, preferYoutube!),
        'En direct : $sedan – Épinal · Régional 1\n$preferYoutube',
      );

      final hls = calendarLiveShareUrl(
        fixtureMatch('demain', sedan, 'Épinal', paris(2026, 12, 16, 20)),
        hub: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          liveMatchId: 'demain',
          matchStreamUrl: 'https://live.dvcr.fr/dvcr/index.m3u8',
        ),
      );
      expect(hls, 'https://live.dvcr.fr/dvcr/index.m3u8');
      expect(calendarShareUrlIsYoutube(hls!), isFalse);

      expect(
        calendarLiveShareUrl(
          fixtureMatch('demain', sedan, 'Épinal', paris(2026, 12, 16, 20)),
          hub: const LiveHubState(
            isMatchLive: true,
            isEmissionLive: false,
            liveMatchId: 'demain',
            matchStreamBroadcast: false,
            matchStreamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
          ),
        ),
        isNull,
      );
    });

    test('après coup d’envoi : plus de rappel ni de nouveau prono', () {
      final m = fixtureMatch(
        'past',
        sedan,
        'Thaon ES',
        paris(2026, 12, 5, 18),
        status: MatchStatus.finished,
        score1: 2,
        score2: 0,
      );
      final a = calendarMatchActions(m, now: fixtureNow);
      expect(a.reminder, isFalse);
      expect(a.pronoEligible, isTrue);
      expect(a.pronoCanStart, isFalse);
      expect(a.compo, isFalse);
    });
  });

  group('grille mensuelle', () {
    void expectContiguous(List<CalendarGridDay> cells) {
      for (var i = 1; i < cells.length; i++) {
        expect(
          cells[i].date.difference(cells[i - 1].date),
          const Duration(days: 1),
        );
      }
      expect(cells.first.date.weekday, DateTime.monday);
      expect(cells.last.date.weekday, DateTime.sunday);
    }

    test('décembre 2026 : lundi 30 nov en tête, 1–3 janvier en queue', () {
      final cells = calendarMonthGrid(2026, 12);
      expect(cells, hasLength(35));
      expect(cells.first.date, DateTime.utc(2026, 11, 30));
      expect(cells.first.inMonth, isFalse);
      expect(cells[1].date, DateTime.utc(2026, 12, 1));
      expect(cells.where((c) => c.inMonth), hasLength(31));
      expect(
        cells.where((c) => !c.inMonth).map((c) => c.date.day),
        [30, 1, 2, 3],
      );
      expectContiguous(cells);
    });

    test('mars 2026 (heure d’été le 29) : 6 semaines, ni trou ni doublon', () {
      final cells = calendarMonthGrid(2026, 3);
      expect(cells, hasLength(42));
      final inMonth = cells.where((c) => c.inMonth).map((c) => c.date.day);
      expect(inMonth, List.generate(31, (i) => i + 1));
      expectContiguous(cells);
    });

    test('octobre 2026 (heure d’hiver le 25)', () {
      final cells = calendarMonthGrid(2026, 10);
      expect(cells, hasLength(35));
      expect(
        cells.where((c) => c.inMonth).map((c) => c.date.day),
        List.generate(31, (i) => i + 1),
      );
      expectContiguous(cells);
    });

    test('février 2027 commence un lundi : 4 semaines pile', () {
      final cells = calendarMonthGrid(2027, 2);
      expect(cells, hasLength(28));
      expect(cells.every((c) => c.inMonth), isTrue);
      expect(calendarMonthWeekCount(2027, 2), 4);
    });

    test('plage bornée de mois autour d’aujourd’hui, à cheval sur l’année', () {
      final months = calendarMonthRange(DateTime.utc(2026, 12, 14));
      expect(months, hasLength(13));
      expect(months.first, DateTime.utc(2026, 6, 1));
      expect(months[6], DateTime.utc(2026, 12, 1));
      expect(months.last, DateTime.utc(2027, 6, 1));
    });
  });

  group('clubs R1 saison en cours', () {
    test('uniquement le classement de la saison demandée, sans Sedan', () {
      final clubs = calendarCurrentR1Clubs(
        const [
          CalendarRankingRow(
            'Épernay Champagne RC',
            season: '2026-2027',
            logo: 'e',
          ),
          CalendarRankingRow('Amnéville CSO', season: '2026-2027'),
          CalendarRankingRow('CS Sedan Ardennes', season: '2026-2027'),
          CalendarRankingRow('Bogny FC', season: '2025-2026'),
          CalendarRankingRow('Bourges FC', season: '2024-2025'),
          CalendarRankingRow('Cormontreuil FC'),
        ],
        season: '2026-2027',
      );
      expect(
        clubs.map((c) => c.name),
        ['Amnéville CSO', 'Épernay Champagne RC'],
      );
      expect(clubs.last.logo, 'e');
    });

    test('saison choisie = calendaire si elle est dans le tableau', () {
      expect(
        calendarRankingSeason(
          const ['2025-2026', '2026-2027'],
          now: DateTime.utc(2026, 12, 14),
        ),
        '2026-2027',
      );
    });
  });

  group('adversaire et score', () {
    test('adversaire vu du CSSA', () {
      final away = fixtureMatch('x', 'Bar', sedan, fixtureNow, logo1: ' u ');
      final opp = calendarOpponent(away);
      expect(opp.name, 'Bar');
      expect(opp.home, isFalse);
      expect(opp.logo, 'u');
      final neutral = calendarOpponent(fixtureMatch('y', 'A', 'B', fixtureNow));
      expect(neutral.home, isNull);
    });

    test('score seulement s’il existe en data', () {
      expect(calendarScoreLabel(fixtureMatch('x', sedan, 'A', fixtureNow)),
          isNull);
      expect(
        calendarScoreLabel(
          fixtureMatch('x', sedan, 'A', fixtureNow, score1: 2, score2: 0),
        ),
        '2 – 0',
      );
    });
  });
}
