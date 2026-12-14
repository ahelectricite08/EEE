import 'package:dvcr/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final kickoff = DateTime.utc(2027, 1, 16, 17, 30);

  group('MatchReminderMode.fireAt', () {
    test('assez tôt → [offset] avant le coup d’envoi', () {
      final now = kickoff.subtract(const Duration(days: 2));
      expect(
        MatchReminderMode.hourBefore.fireAt(kickoff, now: now),
        kickoff.subtract(const Duration(hours: 1)),
      );
      expect(
        MatchReminderMode.dayBefore.fireAt(kickoff, now: now),
        kickoff.subtract(const Duration(hours: 24)),
      );
    });

    test('trop tard pour le délai choisi → au coup d’envoi', () {
      final now = kickoff.subtract(const Duration(minutes: 40));
      expect(MatchReminderMode.hourBefore.fireAt(kickoff, now: now), kickoff);
    });

    test('match commencé (ou à moins d’une minute) → rien', () {
      expect(MatchReminderMode.hourBefore.fireAt(kickoff, now: kickoff), isNull);
      expect(
        MatchReminderMode.hourBefore.fireAt(
          kickoff,
          now: kickoff.subtract(const Duration(seconds: 30)),
        ),
        isNull,
      );
    });

    test('sous-titre de la ligne « Me rappeler »', () {
      final early = kickoff.subtract(const Duration(hours: 1));
      expect(
        MatchReminderMode.hourBefore.reminderSubtitle(kickoff, early),
        'Notification 1h avant le coup d’envoi',
      );
      expect(
        MatchReminderMode.hourBefore.reminderSubtitle(kickoff, kickoff),
        'Notification au coup d’envoi',
      );
    });
  });
}
