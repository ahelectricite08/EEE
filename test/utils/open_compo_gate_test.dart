import 'package:dvcr/models/lineup_prediction.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/lineup_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Garde-fou : aucune entrée « ouvrir le jeu XI » avant J-7.
void main() {
  final kickoff = DateTime(2026, 10, 10, 18);
  final openAt = LineupPrediction.openAt(kickoff);

  MatchModel sedan(DateTime date) => MatchModel(
        id: 'r1_gate',
        team1: 'CS Sedan Ardennes',
        team2: 'Thaon ES',
        date: date,
        competition: 'Régional 1',
        status: MatchStatus.upcoming,
      );

  test('avant J-7 : showsCompoShortcut false (ne doit pas naviguer au jeu)', () {
    final match = sedan(kickoff);
    final tooEarly = openAt.subtract(const Duration(days: 10));
    expect(
      LineupPredictionService.showsCompoShortcut(match, now: tooEarly),
      isFalse,
    );
    expect(
      LineupPredictionService.isPredictionTooEarly(match, now: tooEarly),
      isTrue,
    );
    // Toute entrée UI doit passer par ce gate (ou showsCompoComingSoon).
    expect(
      LineupPredictionService.showsCompoComingSoon(match, now: tooEarly),
      isTrue,
    );
  });

  test('1 seconde avant openAt : toujours fermé', () {
    final match = sedan(kickoff);
    final now = openAt.subtract(const Duration(seconds: 1));
    expect(
      LineupPredictionService.showsCompoShortcut(match, now: now),
      isFalse,
    );
  });

  test('à openAt : ouvert', () {
    final match = sedan(kickoff);
    expect(
      LineupPredictionService.showsCompoShortcut(match, now: openAt),
      isTrue,
    );
  });
}
