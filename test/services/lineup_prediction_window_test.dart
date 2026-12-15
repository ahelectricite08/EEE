import 'package:dvcr/models/lineup_prediction.dart';
import 'package:dvcr/models/match_lineup.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/lineup_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _sedanR1(DateTime kickoff) => MatchModel(
      id: 'r1_window',
      team1: 'CS Sedan Ardennes',
      team2: 'Thaon ES',
      date: kickoff,
      competition: 'Régional 1',
      status: MatchStatus.upcoming,
    );

void main() {
  final kickoff = DateTime(2026, 10, 10, 18);
  final openAt = LineupPrediction.openAt(kickoff);
  final lockAt = LineupPrediction.lockAt(kickoff);
  const empty = MatchLineups();

  group('compo window [kickoff−7j, kickoff−1j)', () {
    test('trop tôt : bientôt visible, pas d’édition ni d’ouverture jeu', () {
      final match = _sedanR1(kickoff);
      final now = openAt.subtract(const Duration(seconds: 1));
      // BUG Axel : « Faire ma compo » ne doit jamais être jouable avant J-7.
      expect(
        LineupPredictionService.showsCompoShortcut(match, now: now),
        isFalse,
        reason: 'raccourci jouable interdit avant kickoff−7j',
      );
      expect(
        LineupPredictionService.canEditPrediction(
          match: match,
          lineups: empty,
          now: now,
        ),
        isFalse,
        reason: 'édition interdite avant kickoff−7j',
      );
      expect(
        LineupPrediction.isWindowOpen(kickoff, now: now),
        isFalse,
      );
      expect(
        LineupPredictionService.showsCompoComingSoon(match, now: now),
        isTrue,
      );
      expect(
        LineupPredictionService.showsCompoShortcutOrSoon(match, now: now),
        isTrue,
      );
      expect(
        LineupPredictionService.isPredictionTooEarly(match, now: now),
        isTrue,
      );
    });

    test('pile à l’ouverture J-7 : raccourci jouable', () {
      final match = _sedanR1(kickoff);
      expect(
        LineupPredictionService.showsCompoShortcut(match, now: openAt),
        isTrue,
      );
      expect(
        LineupPredictionService.canEditPrediction(
          match: match,
          lineups: empty,
          now: openAt,
        ),
        isTrue,
      );
    });

    test('dans la fenêtre : raccourci + édition', () {
      final match = _sedanR1(kickoff);
      expect(
        LineupPredictionService.showsCompoShortcut(match, now: openAt),
        isTrue,
      );
      expect(
        LineupPredictionService.canEditPrediction(
          match: match,
          lineups: empty,
          now: openAt,
        ),
        isTrue,
      );
      expect(
        LineupPredictionService.showsCompoShortcut(
          match,
          now: lockAt.subtract(const Duration(seconds: 1)),
        ),
        isTrue,
      );
    });

    test('après fermeture compo (J-1) : plus de raccourci ni d’édition', () {
      final match = _sedanR1(kickoff);
      expect(
        LineupPredictionService.showsCompoShortcut(match, now: lockAt),
        isFalse,
      );
      expect(
        LineupPredictionService.isPredictionLocked(
          match: match,
          lineups: empty,
          now: lockAt,
        ),
        isTrue,
      );
      expect(
        LineupPredictionService.canEditPrediction(
          match: match,
          lineups: empty,
          now: lockAt,
        ),
        isFalse,
      );
    });

    test('après kickoff : toujours fermé', () {
      final match = _sedanR1(kickoff);
      expect(
        LineupPredictionService.showsCompoShortcut(match, now: kickoff),
        isFalse,
      );
      expect(
        LineupPredictionService.canEditPrediction(
          match: match,
          lineups: empty,
          now: kickoff,
        ),
        isFalse,
      );
    });
  });
}
