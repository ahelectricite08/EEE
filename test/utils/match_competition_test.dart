import 'package:dvcr/utils/match_competition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pronos ouverts R1 et coupes, fermés R2 / réserve', () {
    expect(MatchCompetition.isPronoEligible('Régional 1'), isTrue);
    expect(MatchCompetition.isPronoEligible('Coupe de France'), isTrue);
    expect(MatchCompetition.isPronoEligible('Coupe Grand Est'), isTrue);
    expect(MatchCompetition.isPronoEligible('Championnat'), isTrue);
    expect(MatchCompetition.isPronoEligible('Régional 2'), isFalse);
    expect(MatchCompetition.isPronoEligible('Équipe réserve'), isFalse);
    expect(
      MatchCompetition.isPronoEligible('Régional 1', matchId: 'fff_r2_123'),
      isFalse,
    );
  });

  test('R1 score : toute la poule ; coupes : Sedan seulement', () {
    expect(
      MatchCompetition.isPronoEligible(
        'Régional 1',
        team1: 'Hettange GDE FC',
        team2: 'Villerupt Thil ES',
      ),
      isTrue,
    );
    expect(
      MatchCompetition.isPronoEligible(
        'Championnat',
        team1: 'ASPTT Metz',
        team2: 'Thaon ES',
      ),
      isTrue,
    );
    expect(
      MatchCompetition.isPronoEligible(
        'Coupe de France',
        team1: 'CS Sedan Ardennes',
        team2: 'Reims',
      ),
      isTrue,
    );
    expect(
      MatchCompetition.isPronoEligible(
        'Coupe de France',
        team1: 'Nancy',
        team2: 'Metz',
      ),
      isFalse,
    );
  });
}
