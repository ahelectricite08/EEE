import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/live_test_match_service.dart';
import 'package:dvcr/utils/match_calendar_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LiveTestMatchService helpers', () {
    test('ids test_* détectés', () {
      expect(LiveTestMatchService.isTestMatchId('test_admin_live'), isTrue);
      expect(LiveTestMatchService.isTestMatchId('test_foo'), isTrue);
      expect(LiveTestMatchService.isTestMatchId('fff_123'), isFalse);
      expect(LiveTestMatchService.isTestMatchId(''), isFalse);
      expect(LiveTestMatchService.isTestMatchId(null), isFalse);
    });

    test('live doc isTest ou matchId', () {
      expect(
        LiveTestMatchService.isTestLiveDoc({'isTest': true, 'matchId': 'x'}),
        isTrue,
      );
      expect(
        LiveTestMatchService.isTestLiveDoc({
          'matchId': LiveTestMatchService.matchId,
        }),
        isTrue,
      );
      expect(
        LiveTestMatchService.isTestLiveDoc({'matchId': 'real_match'}),
        isFalse,
      );
      expect(LiveTestMatchService.isTestLiveDoc(null), isFalse);
    });

    test('constantes stables', () {
      expect(LiveTestMatchService.matchId, 'test_admin_live');
      expect(LiveTestMatchService.competition, 'TEST');
      expect(LiveTestMatchService.backupDocId, 'current_backup');
      expect(LiveTestMatchService.team1, isNotEmpty);
      expect(LiveTestMatchService.team2, isNotEmpty);
      expect(LiveTestMatchService.homeXi.length, greaterThanOrEqualTo(11));
      expect(LiveTestMatchService.awayXi.length, greaterThanOrEqualTo(11));
      expect(LiveTestMatchService.logo1, startsWith('https://'));
      expect(LiveTestMatchService.logo2, startsWith('https://'));
    });

    test('sandbox hidden from public', () {
      expect(
        LiveTestMatchService.isSandboxHiddenFromPublic({'isTest': true}),
        isTrue,
      );
      expect(
        LiveTestMatchService.isSandboxHiddenFromPublic({'matchId': 'fff_1'}),
        isFalse,
      );
    });
  });

  group('MatchCalendarFilter — match test exclu', () {
    MatchModel testMatch({
      String id = 'test_admin_live',
      bool isTest = true,
      String competition = 'TEST',
      String team1 = 'US Carton Jaune',
    }) {
      return MatchModel(
        id: id,
        team1: team1,
        team2: 'Olympique Bidon',
        date: DateTime(2026, 12, 15, 18),
        competition: competition,
        status: MatchStatus.upcoming,
        isTest: isTest,
        manual: true,
      );
    }

    test('isAdminTestMatch', () {
      expect(
        MatchCalendarFilter.isAdminTestMatch(testMatch()),
        isTrue,
      );
      expect(
        MatchCalendarFilter.isAdminTestMatch(
          testMatch(id: 'fff_1', isTest: false, competition: 'Régional 1'),
        ),
        isFalse,
      );
      expect(
        MatchCalendarFilter.isAdminTestMatch(
          testMatch(id: 'x', isTest: false, competition: 'TEST'),
        ),
        isTrue,
      );
    });

    test('invisible calendrier app', () {
      expect(
        MatchCalendarFilter.visibleInAppCalendar(
          testMatch(team1: 'CSSA'),
          displaySeason: '2026-2027',
        ),
        isFalse,
      );
    });

    test('pas dans le picker live', () {
      expect(
        MatchCalendarFilter.isLivePickerCandidate(testMatch()),
        isFalse,
      );
    });
  });
}
