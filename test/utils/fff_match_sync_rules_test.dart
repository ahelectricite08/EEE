import 'package:dvcr/utils/fff_match_sync_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fffKickoffParis', () {
    test('heure de Paris hiver / été, indépendante du fuseau du téléphone', () {
      expect(
        fffKickoffParis('2027-01-16T00:00:00+00:00', '18H30'),
        DateTime.utc(2027, 1, 16, 17, 30),
      );
      expect(
        fffKickoffParis('2026-08-23', '16H00'),
        DateTime.utc(2026, 8, 23, 14),
      );
      expect(
        fffKickoffParis('2027-03-28', '15H00'),
        DateTime.utc(2027, 3, 28, 13),
      );
    });

    test('sans heure → 15 h ; sans date → null (match reporté)', () {
      expect(fffKickoffParis('2027-02-06', null), DateTime.utc(2027, 2, 6, 14));
      expect(fffKickoffParis(null, '15H00'), isNull);
      expect(fffKickoffParis('', ''), isNull);
    });
  });

  group('fffDeriveMatchStatus', () {
    final now = DateTime.utc(2026, 12, 14, 12);

    test('score FFF → terminé ; live et scores existants jamais rétrogradés', () {
      expect(
        fffDeriveMatchStatus(apiScored: true, prevScored: false, now: now),
        'finished',
      );
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: false,
          prevStatus: 'live',
          kickoff: now.subtract(const Duration(hours: 1)),
          now: now,
        ),
        'live',
      );
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: true,
          prevStatus: 'finished',
          kickoff: now.add(const Duration(days: 3)),
          now: now,
        ),
        'finished',
      );
    });

    test('report : nouvelle date future → à venir ; date retirée → inchangé', () {
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: false,
          prevStatus: 'finished',
          kickoff: now.add(const Duration(days: 30)),
          now: now,
        ),
        'upcoming',
      );
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: false,
          prevStatus: 'upcoming',
          now: now,
        ),
        'upcoming',
      );
    });

    test('marge après le coup d’envoi avant « terminé » sans score', () {
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: false,
          kickoff: now.subtract(const Duration(hours: 1)),
          now: now,
        ),
        'upcoming',
      );
      expect(
        fffDeriveMatchStatus(
          apiScored: false,
          prevScored: false,
          kickoff: now.subtract(const Duration(hours: 3)),
          now: now,
        ),
        'finished',
      );
    });
  });

  group('fffSameFixtureTeams', () {
    test('doublons staff / FFF aux libellés différents', () {
      expect(
        fffSameFixtureTeams(
          'FC HAYBES', 'SEDAN ARDENNES CS', 'F.C. DE HAYBES', 'SEDAN ARDENNES CS',
        ),
        isTrue,
      );
      expect(
        fffSameFixtureTeams(
          'UCS COSNE SUR LOIRE', 'CS SEDAN ARDENNES',
          'COSNE UCS FOOTBALL', 'SEDAN ARDENNES CS',
        ),
        isTrue,
      );
      expect(
        fffSameFixtureTeams(
          'SEDAN ARDENNES CS', 'FC HAGONDANGE', 'HAGONDANGE FC', 'SEDAN ARDENNES CS',
        ),
        isTrue,
      );
    });

    test('affiches différentes', () {
      expect(
        fffSameFixtureTeams(
          'SEDAN ARDENNES CS', 'ONHAYE', 'SEDAN ARDENNES CS', 'SV OTTENAU',
        ),
        isFalse,
      );
      expect(
        fffSameFixtureTeams(
          'BOGNY FC', 'AMNEVILLE CSO', 'SEDAN ARDENNES CS', 'AMNEVILLE CSO',
        ),
        isFalse,
      );
    });
  });
}
