import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

/// Formes réelles des docs FFF janvier 2027 (`matches/fff_55794318`, …).
MatchModel _fff({
  required String id,
  required String team1,
  required String team2,
  required DateTime date,
  String competition = 'Régional 1',
  String fffSeason = '2026-2027',
}) =>
    MatchModel(
      id: id,
      team1: team1,
      team2: team2,
      date: date,
      competition: competition,
      status: MatchStatus.upcoming,
      fffSeason: fffSeason,
    );

void main() {
  // Lundi 14 déc. 2026 (jour où Axel a signalé le trou).
  final now = DateTime.utc(2026, 12, 14, 12);

  // Docs Firestore lus en lecture seule le 14 déc. 2026.
  final sedanEpernay = _fff(
    id: 'fff_55794318',
    team1: 'SEDAN ARDENNES CS',
    team2: 'EPERNAY CHAMPAGNE RC',
    date: DateTime.parse('2027-01-16T17:30:00.000Z'),
  );
  final hettangeSedan = _fff(
    id: 'fff_55794364',
    team1: 'HETTANGE GDE FC',
    team2: 'SEDAN ARDENNES CS',
    date: DateTime.parse('2027-01-24T13:30:00.000Z'),
  );
  final cormontreuilSedan = _fff(
    id: 'fff_55794372',
    team1: 'CORMONTREUIL FC',
    team2: 'SEDAN ARDENNES CS',
    date: DateTime.parse('2027-01-31T13:30:00.000Z'),
  );
  final otherJan = _fff(
    id: 'fff_55794362',
    team1: 'STADE DE REIMS',
    team2: 'AMNEVILLE CSO',
    date: DateTime.parse('2027-01-23T17:30:00.000Z'),
  );

  final stripPool = [
    sedanEpernay,
    hettangeSedan,
    cormontreuilSedan,
    otherJan,
  ];

  test('plage bandeau −8/+12 couvre les CSSA de janvier 2027', () {
    final range = homeWeekStripFetchRange(now);
    expect(range.start.isBefore(sedanEpernay.date), isTrue);
    expect(range.end.isAfter(cormontreuilSedan.date), isTrue);
    // Lundi 4 janv. et lundi 11 janv. sont dans la fenêtre balayable.
    expect(homeWeekMondayAt(now, 3), DateTime.utc(2027, 1, 4));
    expect(homeWeekMondayAt(now, 4), DateTime.utc(2027, 1, 11));
    expect(homeWeekPageForOffset(4), lessThan(homeWeekPageCount));
  });

  test('semaine 4–10 janv. 2027 : trou FFF (aucun match) — pas un bug filtre', () {
    final days = buildHomeWeek(
      now: now,
      weekOffset: 3,
      matches: filterHomeWeekMatches(stripPool, HomeWeekFilter.favoris),
    );
    expect(homeWeekTitle(3, homeWeekMondayAt(now, 3)), 'SEMAINE DU 4 JANV');
    expect(days.every((d) => d.isEmpty), isTrue);
    // Trêve réelle : aucun doc entre le 14 déc. et le 16 janv. Le bandeau
    // doit dire où est le prochain CSSA, pas seulement « rien ».
    expect(
      homeWeekEmptyLabel(
        weekSunday: days.last.day,
        matches: filterHomeWeekMatches(stripPool, HomeWeekFilter.favoris),
        fallback: 'Rien pour le CSSA cette semaine.',
      ),
      'Prochain : Sam 16 janv.',
    );
  });

  test('semaine 11–17 janv. 2027 : Sedan–Épernay visible en Favoris', () {
    final fav = filterHomeWeekMatches(stripPool, HomeWeekFilter.favoris);
    final days = buildHomeWeek(now: now, weekOffset: 4, matches: fav);
    // Samedi 16 janv. = index 5.
    expect(days[5].day, DateTime.utc(2027, 1, 16));
    expect(days[5].matches.map((m) => m.id), ['fff_55794318']);
    expect(isSedanMatch(days[5].matches.first), isTrue);
  });

  test('semaine 18–24 janv. : Hettange–Sedan ; Tous montre aussi Reims', () {
    final fav = buildHomeWeek(
      now: now,
      weekOffset: 5,
      matches: filterHomeWeekMatches(stripPool, HomeWeekFilter.favoris),
    );
    expect(fav[6].matches.map((m) => m.id), ['fff_55794364']);

    final all = buildHomeWeek(
      now: now,
      weekOffset: 5,
      matches: filterHomeWeekMatches(stripPool, HomeWeekFilter.tous),
    );
    expect(all[5].matches.map((m) => m.id), contains('fff_55794362'));
    expect(all[6].matches.map((m) => m.id), contains('fff_55794364'));
  });

  test('nom FFF « SEDAN ARDENNES CS » passe le filtre Favoris CSSA', () {
    expect(isSedanTeam('SEDAN ARDENNES CS'), isTrue);
    final filtered = filterHomeWeekMatches(
      [sedanEpernay, otherJan],
      HomeWeekFilter.favoris,
      favoriteTeam: 'CS Sedan Ardennes',
    );
    expect(filtered.map((m) => m.id), ['fff_55794318']);
  });

  test('fetch d’une semaine (bornes) contient le Timestamp FFF du 16 janv.', () {
    final monday = homeWeekMondayAt(now, 4);
    final range = homeWeekFetchRange(monday);
    expect(range.start, DateTime.utc(2027, 1, 10, 19));
    expect(range.end, DateTime.utc(2027, 1, 18, 1));
    expect(
      !sedanEpernay.date.isBefore(range.start) &&
          sedanEpernay.date.isBefore(range.end),
      isTrue,
    );
  });
}
