import 'package:dvcr/services/ranking_season_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RankingSeasonRow.fromMap lit les champs FFF', () {
    final row = RankingSeasonRow.fromMap({
      'position': 1,
      'team': 'SEDAN ARDENNES CS',
      'logo': 'https://example/logo.jpg',
      'mj': 26,
      'v': 19,
      'n': 5,
      'd': 2,
      'bf': 66,
      'bc': 9,
      'pts': 62,
      'journee': 26,
      'forme': 'vvnvd',
    });
    expect(row.position, 1);
    expect(row.team, 'SEDAN ARDENNES CS');
    expect(row.pts, 62);
    expect(row.journee, 26);
    expect(row.forme, 'vvnvd');
  });

  test('RankingCompetition distingue R1 et R2', () {
    expect(RankingCompetition.r1.name, 'r1');
    expect(RankingCompetition.r2.name, 'r2');
  });
}
