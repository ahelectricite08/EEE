import 'package:dvcr/features/prono/domain/models/prono_match_list_item.dart';
import 'package:dvcr/features/prono/domain/prono_queue.dart';
import 'package:dvcr/utils/match_competition.dart';
import 'package:flutter_test/flutter_test.dart';

PronoMatchListItem _m({
  required String id,
  required String team1,
  required String team2,
  String competition = 'Régional 1',
  DateTime? date,
  int? score1,
  int? score2,
}) {
  return PronoMatchListItem(
    id: id,
    team1: team1,
    team2: team2,
    date: date ?? DateTime(2026, 1, 16, 17, 30),
    competition: competition,
    score1: score1,
    score2: score2,
  );
}

void main() {
  test('file prono : R1 toute la poule + coupe Sedan, jamais R2', () {
    final rows = [
      _m(id: 'fff_r1', team1: 'Sedan Ardennes CS', team2: 'Épernay'),
      _m(
        id: 'fff_cup',
        team1: 'CS Sedan Ardennes',
        team2: 'Reims',
        competition: 'Coupe de France',
        date: DateTime(2026, 1, 18),
      ),
      _m(
        id: 'fff_pool',
        team1: 'Hettange GDE FC',
        team2: 'Villerupt Thil ES',
      ),
      _m(
        id: 'fff_cup_other',
        team1: 'Nancy',
        team2: 'Metz',
        competition: 'Coupe de France',
        date: DateTime(2026, 1, 19),
      ),
      _m(
        id: 'fff_r2',
        team1: 'Sedan Ardennes CS',
        team2: 'Givet AS',
        competition: 'Régional 2',
      ),
      _m(
        id: 'fff_r2_99',
        team1: 'Sedan Ardennes CS',
        team2: 'Bogny',
        competition: 'Régional 1',
      ),
      _m(
        id: 'reserve',
        team1: 'CSSA',
        team2: 'Charleville',
        competition: 'Équipe réserve',
      ),
    ];

    final queue = filterPronoQueue(rows);
    expect(queue.map((m) => m.id), ['fff_r1', 'fff_pool', 'fff_cup']);
    expect(
      queue.any((m) => MatchCompetition.isReserveOrR2(m.competition, matchId: m.id)),
      isFalse,
    );
  });

  test('un document matches_r2 ne rentre jamais dans la file', () {
    final sedanR2StoredApart = _m(
      id: 'manual_r2',
      team1: 'Sedan Ardennes CS',
      team2: 'Givet AS',
      competition: 'Régional 1',
    );
    expect(
      filterPronoQueue([sedanR2StoredApart], fromR2Collection: true),
      isEmpty,
    );
  });

  test('aucun score inventé', () {
    expect(pronoOfficialScoreLabel(null, 2), isNull);
    expect(pronoOfficialScoreLabel(1, null), isNull);
    expect(pronoOfficialScoreLabel(2, 0), '2–0');
  });
}
