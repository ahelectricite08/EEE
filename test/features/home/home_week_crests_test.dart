import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Mercredi 16 déc. 2026, 10:00 à Paris.
final _now = DateTime.utc(2026, 12, 16, 9);

DateTime _paris(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour - 1, minute);

MatchModel _m(
  String id,
  String t1,
  String t2,
  DateTime date, {
  String competition = 'Régional 1',
  MatchStatus status = MatchStatus.upcoming,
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
      score1: s1,
      score2: s2,
    );

final _sedanMon = _m(
  'mon',
  'Reims Sainte-Anne',
  'CS Sedan Ardennes',
  _paris(14, 20),
  status: MatchStatus.finished,
  s1: 1,
  s2: 2,
);
final _otherTueA = _m('tue1', 'FC Metz C', 'Amnéville CSO', _paris(15, 8));
final _otherTueB = _m('tue2', 'Lunéville FC', 'Bar-le-Duc FC', _paris(15, 9));
final _otherTueC = _m('tue3', 'ASPV Strasbourg', 'Thionville', _paris(15, 11, 15));
final _otherTueD = _m('tue4', 'Prix-lès-Mézières', 'Fismes FC', _paris(15, 11, 45));
final _sedanWed = _m(
  'wed',
  'CS Sedan Ardennes',
  'FC Saint-Dizier',
  _paris(16, 20),
  status: MatchStatus.live,
);
final _sedanFriEarly = _m(
  'fri1',
  'CS Sedan Ardennes 2',
  'Revin Rocroi',
  _paris(18, 16),
  competition: 'Régional 2',
);
final _sedanFriLate = _m('fri2', 'CS Sedan Ardennes', 'US Raon', _paris(18, 17));
final _otherFriA = _m('fri3', 'FC Metz C', 'Amnéville CSO', _paris(18, 12, 30));
final _otherFriB = _m('fri4', 'Lunéville FC', 'Bar-le-Duc FC', _paris(18, 13, 30));
final _sedanSat = _m('sat1', 'CS Sedan Ardennes', 'ASPTT Châlons', _paris(19, 15));
final _otherSat = _m('sat2', 'FC Saint-Dizier', 'US Raon B', _paris(19, 18, 30));
final _sedanSun = _m(
  'sun1',
  'Reims Sainte-Anne',
  'CS Sedan Ardennes',
  _paris(20, 14, 30),
);

final _pool = [
  _sedanMon,
  _otherTueA,
  _otherTueB,
  _otherTueC,
  _otherTueD,
  _sedanWed,
  _sedanFriEarly,
  _sedanFriLate,
  _otherFriA,
  _otherFriB,
  _sedanSat,
  _otherSat,
  _sedanSun,
];

final _events = [
  // Jeudi : événement seul.
  CalendarEvent(
    id: 'debrief',
    title: 'Le Débrief',
    category: 'emission',
    startsAt: _paris(17, 21),
  ),
  // Dimanche : Sedan + une émission.
  CalendarEvent(
    id: 'dvcrfc',
    title: 'DVCR FC',
    category: 'dvcr_fc',
    startsAt: _paris(20, 10, 30),
  ),
];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('homeWeekCrestMatch', () {
    final event = _events.first;
    expect(homeWeekCrestMatch([_otherSat]), _otherSat);
    expect(homeWeekCrestMatch([event]), isNull);
    expect(homeWeekCrestMatch([_otherTueA, _otherTueB]), isNull);
    expect(homeWeekCrestMatch([_sedanSat, _otherSat]), _sedanSat);
    expect(homeWeekCrestMatch([_sedanSat, event, _otherSat]), _sedanSat);
    // Deux Sedan : le premier de la colonne (déjà trié), pas les deux.
    expect(
      homeWeekCrestMatch([_sedanFriEarly, _sedanFriLate]),
      _sedanFriEarly,
    );
    expect(homeWeekCrestMatch(const []), isNull);
    // Équipe suivie ≠ Sedan : priorité au favori du profil.
    expect(
      homeWeekCrestMatch(
        [_sedanSat, _otherSat],
        favoriteTeam: 'FC Saint-Dizier',
      ),
      _otherSat,
    );
  });

  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets(
        'bandeau semaine à ${width.toInt()} dp : écussons Sedan, sans débordement',
        (tester) async {
      tester.view.physicalSize = Size(width * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final controller = PageController(initialPage: homeWeekPageForOffset(0));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeWeekStrip(
              weekOffset: 0,
              monday: homeWeekMondayAt(_now, 0),
              controller: controller,
              weekAt: (o) => o == 0
                  ? buildHomeWeek(
                      now: _now,
                      matches: _pool,
                      events: _events,
                    )
                  : buildHomeWeek(
                      now: _now,
                      matches: const [],
                      weekOffset: o,
                    ),
              filter: HomeWeekFilter.tous,
              onFilterChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Lun, mer, ven (1er Sedan), sam, dim : 2 écussons. Mar sans Sedan : 0.
      expect(find.byType(DvcrClubCrest), findsNWidgets(10));
      // Légende : nom d’équipe (CSSA), Régional 1, pas « Favori » / « Autre ».
      expect(find.text('CSSA'), findsWidgets);
      expect(find.text('Régional 1'), findsOneWidget);
      expect(find.text('Favori'), findsNothing);
      expect(find.text('Autre'), findsNothing);
      expect(find.text('DIRECT'), findsOneWidget);
      expect(find.text('1-2'), findsOneWidget);
      // Sam : favori+autre → une seule heure (1er chrono), pas 15:00+18:30.
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('18:30'), findsNothing);
      // Ven : deux tons → heure du 1er chrono seule, pas de +N.
      expect(find.text('12:30'), findsOneWidget);
      expect(find.text('16:00'), findsNothing);
      expect(find.text('17:00'), findsNothing);
      expect(find.text('13:30'), findsNothing);
      // Dim : émission 10:30 (chrono) + Sedan → une heure +1, pas 14:30 répété.
      expect(find.text('14:30'), findsNothing);
      expect(find.text('10:30 +1'), findsOneWidget);
      expect(find.text('DVCR FC'), findsNWidgets(2));
      expect(find.text('ÉMISSION'), findsOneWidget);
      expect(find.text('21:00'), findsOneWidget);
      // Mar : un ton, 4 matchs → une heure +3, pas 08:00 09:00…
      expect(find.text('08:00 +3'), findsOneWidget);
      expect(find.text('09:00'), findsNothing);
      expect(find.text('11:15'), findsNothing);
      expect(find.text('11:45'), findsNothing);
    });
  }
}
