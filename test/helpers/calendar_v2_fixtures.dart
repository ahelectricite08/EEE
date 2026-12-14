// Données fictives du calendrier V2 (tests + aperçus PNG) — jamais en prod.
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_feed.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_logic.dart';
import 'package:flutter/foundation.dart';

/// Heure de Paris → instant UTC (hiver : UTC+1).
DateTime paris(int y, int mo, int d, [int h = 0, int mi = 0]) {
  final guess =
      DateTime.utc(y, mo, d, h, mi).subtract(const Duration(hours: 1));
  return isParisSummerTime(guess)
      ? guess.subtract(const Duration(hours: 1))
      : guess;
}

const sedan = 'CS Sedan Ardennes';
const sedanB = 'CS Sedan Ardennes B';

MatchModel fixtureMatch(
  String id,
  String team1,
  String team2,
  DateTime date, {
  String competition = 'Régional 1',
  MatchStatus status = MatchStatus.upcoming,
  int? score1,
  int? score2,
  String? logo1,
  String? logo2,
  String? replayVideoId,
  String? youtubeUrl,
  String? lieu,
  String? ville,
}) =>
    MatchModel(
      id: id,
      team1: team1,
      team2: team2,
      date: date,
      competition: competition,
      status: status,
      score1: score1,
      score2: score2,
      logo1: logo1,
      logo2: logo2,
      replayVideoId: replayVideoId,
      youtubeUrl: youtubeUrl,
      lieu: lieu,
      ville: ville,
    );

/// Samedi 12 décembre 2026, 18 h 35 à Paris : Bar-le-Duc – CSSA en direct.
final fixtureNow = paris(2026, 12, 12, 18, 35);

List<MatchModel> fixtureR1() => [
      fixtureMatch(
        'r1_metz',
        'ASPTT Metz',
        sedan,
        paris(2026, 11, 28, 18),
        status: MatchStatus.finished,
        score1: 0,
        score2: 3,
        logo1: 'asset:metz',
        replayVideoId: 'yt_metz',
        lieu: 'Stade Dezavelle',
        ville: 'Metz',
      ),
      fixtureMatch(
        'r1_chalons',
        sedan,
        'Châlons-en-Champagne',
        paris(2026, 11, 21, 18),
        status: MatchStatus.finished,
        score1: 1,
        score2: 2,
        logo2: 'asset:chalons',
        lieu: 'Stade Louis-Dugauguez',
        ville: 'Sedan',
      ),
      fixtureMatch(
        'r1_thaon',
        sedan,
        'Thaon ES',
        paris(2026, 12, 5, 18),
        status: MatchStatus.finished,
        score1: 2,
        score2: 0,
        logo2: 'asset:thaon',
        replayVideoId: 'yt_thaon',
        lieu: 'Stade Louis-Dugauguez',
        ville: 'Sedan',
      ),
      fixtureMatch(
        'r1_reims_amn',
        'Reims Sainte-Anne',
        'CSO Amnéville',
        paris(2026, 12, 5, 18),
        status: MatchStatus.finished,
        score1: 1,
        score2: 1,
      ),
      fixtureMatch(
        'r1_bar',
        'Bar-le-Duc FC',
        sedan,
        paris(2026, 12, 12, 18),
        status: MatchStatus.live,
        logo1: 'asset:bar',
        youtubeUrl: 'https://youtube.com/live/dvcr',
        lieu: 'Stade Jean-Bernard',
        ville: 'Bar-le-Duc',
      ),
      fixtureMatch(
        'r1_epinal',
        sedan,
        'SAS Épinal B',
        paris(2026, 12, 19, 18),
        logo2: 'asset:epinal',
        youtubeUrl: 'https://youtube.com/live/dvcr2',
        lieu: 'Stade Louis-Dugauguez',
        ville: 'Sedan',
      ),
      fixtureMatch(
        'cup_prix',
        'Prix-lès-Mézières',
        sedan,
        paris(2026, 12, 20, 14, 30),
        competition: 'Coupe Grand Est',
        lieu: 'Stade municipal',
        ville: 'Prix-lès-Mézières',
      ),
      fixtureMatch(
        'r1_reims',
        sedan,
        'Reims Sainte-Anne',
        paris(2027, 1, 9, 18),
        logo2: 'asset:reims',
        lieu: 'Stade Louis-Dugauguez',
        ville: 'Sedan',
      ),
    ];

List<MatchModel> fixtureR2() => [
      fixtureMatch(
        'fff_r2_givet',
        'Givet AS',
        sedanB,
        paris(2026, 12, 6, 15),
        competition: 'Régional 2',
        status: MatchStatus.finished,
        score1: 1,
        score2: 3,
        logo1: 'asset:givet',
      ),
      fixtureMatch(
        'fff_r2_charleville',
        sedanB,
        'Charleville B',
        paris(2026, 12, 13, 15),
        competition: 'Régional 2',
        logo2: 'asset:charleville',
        lieu: 'Stade annexe Dugauguez',
        ville: 'Sedan',
      ),
    ];

List<CalendarEvent> fixtureEvents() => [
      CalendarEvent(
        id: 'ev_debrief_7',
        title: 'Le débrief du week-end',
        category: 'emission',
        startsAt: paris(2026, 12, 7, 20, 30),
        youtubeUrl: 'https://youtube.com/live/debrief',
        description: 'Retour sur Sedan – Thaon avec les invités du plateau.',
      ),
      CalendarEvent(
        id: 'ev_debrief_14',
        title: 'Le débrief du week-end',
        category: 'emission',
        startsAt: paris(2026, 12, 14, 20, 30),
        youtubeUrl: 'https://youtube.com/live/debrief2',
        description: 'Bar-le-Duc – Sedan décortiqué, vos questions en direct.',
      ),
      CalendarEvent(
        id: 'ev_avant',
        title: 'DVCR Live — avant-match Sedan / Épinal',
        category: 'emission',
        startsAt: paris(2026, 12, 18, 20),
        youtubeUrl: 'https://youtube.com/live/avant',
      ),
      CalendarEvent(
        id: 'ev_fc',
        title: 'DVCR FC — match des supporters',
        category: 'dvcr_fc',
        startsAt: paris(2026, 12, 27, 10, 30),
        description: 'Viens jouer avec nous au synthétique de Sedan.',
      ),
    ];

/// Source synchrone : tout est « déjà en cache », le mois courant s’écoute.
class FakeCalendarSource implements CalendarV2Source {
  final List<MatchModel> r1;
  final List<MatchModel> r2;
  @override
  final List<CalendarEvent> events;
  @override
  final List<CalendarCategory> categories;
  final bool cached;
  final _events = ChangeNotifier();
  final watched = <String>[];

  FakeCalendarSource({
    List<MatchModel>? r1,
    List<MatchModel>? r2,
    List<CalendarEvent>? events,
    this.categories = kDefaultCalendarCategories,
    this.cached = true,
  })  : r1 = r1 ?? fixtureR1(),
        r2 = r2 ?? fixtureR2(),
        events = events ?? fixtureEvents();

  List<MatchModel> _month(int y, int m, bool isR2) =>
      (isR2 ? r2 : r1).where((x) {
        final d = parisDay(x.date);
        return d.year == y && d.month == m;
      }).toList();

  @override
  Stream<List<MatchModel>> watchMonth(int year, int month, {required bool r2}) {
    watched.add('${r2 ? 'r2' : 'r1'}:$year-$month');
    return Stream.value(_month(year, month, r2));
  }

  @override
  List<MatchModel>? lastKnownMonth(int year, int month, {required bool r2}) =>
      cached ? _month(year, month, r2) : null;

  @override
  Listenable get eventsChanged => _events;

  @override
  Future<void> ensureEvents({bool force = false}) => Future.value();
}

/// Laisse passer les microtâches des flux factices.
Future<void> flushStreams() => Future<void>.delayed(Duration.zero);
