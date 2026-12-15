import 'package:flutter_test/flutter_test.dart';

import 'package:dvcr/models/match_lineup.dart';
import 'package:dvcr/services/motm_vote_service.dart';

void main() {
  test('MOTM names are XI + bench + coach nommé, sans libellés staff', () {
    const side = MatchLineupSide(
      coach: 'Jean Staffeur',
      starters: ['1 Dupont', 'Entraîneur', '2 Martin'],
      substitutes: ['12 Bernard', 'Jean Staffeur', 'Staff'],
    );

    expect(
      side.playerNamesForMotm,
      ['1 Dupont', '2 Martin', '12 Bernard', 'Jean Staffeur'],
    );
    expect(side.isCoachCandidate('Jean Staffeur'), isTrue);
  });

  test('fromDoc accepts untyped Firestore maps', () {
    final lineups = MatchLineups.fromDoc({
      'lineupHome': <dynamic, dynamic>{
        'coach': 'Dupont',
        'starters': [
          {'name': 'Koffi', 'number': 9},
          '10 Lopez',
        ],
        'substitutes': ['16 Ndiaye'],
      },
      'lineupAway': <dynamic, dynamic>{
        'coach': '',
        'starters': <dynamic>['A', 'B'],
        'substitutes': <dynamic>[],
      },
    });

    expect(
      lineups.home.playerNamesForMotm,
      ['9 Koffi', '10 Lopez', '16 Ndiaye', 'Dupont'],
    );
    expect(lineups.away.playerNamesForMotm, ['A', 'B']);
    expect(lineups.readyForMotmVote, isTrue);
  });

  test('mergeForMotm uses match fiche when live lineups were reset', () {
    final live = {
      'lineupHome': {
        'coach': '',
        'starters': <String>[],
        'substitutes': <String>[],
      },
      'lineupAway': {
        'coach': '',
        'starters': <String>[],
        'substitutes': <String>[],
      },
    };
    final match = {
      'lineupHome': {
        'coach': 'Tissier',
        'starters': ['1 Gardien', '4 Stoppeur'],
        'substitutes': ['12 Banc'],
      },
      'lineupAway': {
        'coach': 'Visiteur',
        'starters': ['Adversaire 1'],
        'substitutes': <String>[],
      },
    };

    final resolved = MotmVoteService.playersFromLineups(
      live,
      matchData: match,
    );
    expect(
      resolved.team1Players,
      ['1 Gardien', '4 Stoppeur', '12 Banc', 'Tissier'],
    );
    expect(resolved.team2Players, ['Adversaire 1', 'Visiteur']);
    expect(resolved.team1Coach, 'Tissier');
    expect(resolved.team2Coach, 'Visiteur');
    expect(resolved.ready, isTrue);
  });

  test('empty composition stays empty so the admin can fill by hand', () {
    final resolved = MotmVoteService.playersFromLineups(const {});
    expect(resolved.team1Players, isEmpty);
    expect(resolved.team2Players, isEmpty);
    expect(resolved.team1Coach, isEmpty);
    expect(resolved.ready, isFalse);
  });

  test('candidateIsCoach / winnerIsCoach read flags from vote payload', () {
    expect(
      MotmVoteService.candidateIsCoach({
        'id': 'team_1_player_12',
        'name': 'Jean Staffeur',
        'isCoach': true,
        'role': 'coach',
      }),
      isTrue,
    );
    expect(
      MotmVoteService.candidateIsCoach({
        'id': 'team_1_player_1',
        'name': '1 Dupont',
      }),
      isFalse,
    );

    final closed = {
      'motmVoteWinnerId': 'team_1_player_12',
      'motmVoteWinnerName': 'Jean Staffeur',
      'motmVoteCandidates': [
        {
          'id': 'team_1_player_1',
          'name': '1 Dupont',
          'teamId': 'team_1',
        },
        {
          'id': 'team_1_player_12',
          'name': 'Jean Staffeur',
          'teamId': 'team_1',
          'isCoach': true,
          'role': 'coach',
        },
      ],
    };
    expect(MotmVoteService.winnerIsCoach(closed), isTrue);
    expect(
      MotmVoteService.winnerIsCoach({
        ...closed,
        'motmVoteWinnerId': 'team_1_player_1',
        'motmVoteWinnerName': '1 Dupont',
      }),
      isFalse,
    );
  });
}
