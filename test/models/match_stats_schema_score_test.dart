import 'package:dvcr/models/match_stats_schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const t1 = 'ST MEZIERY FC';
  const t2 = 'SEDAN ARDENNES CS';

  test('CSC adverse compte pour Sedan, pas pour Méziery', () {
    final counts = MatchStatsSchema.countFromEvents(
      [
        {
          'type': 'own_goal',
          'player': 'Julien Masson',
          'minute': 9,
          'team': t1,
        },
        {
          'type': 'goal',
          'player': 'Khalifa Sylla',
          'minute': 18,
          'team': t2,
        },
      ],
      t1,
      t2,
    );
    expect(counts.goalsHome, 0);
    expect(counts.goalsAway, 2);
  });

  test('Score staff 0-5 gagne même si un buteur Méziery reste listé', () {
    final events = MatchStatsSchema.countFromEvents(
      [
        {'type': 'goal', 'player': 'Masson', 'minute': 9, 'team': t1},
        {'type': 'goal', 'player': 'Sylla', 'minute': 18, 'team': t2},
        {'type': 'goal', 'player': 'Khenchoul', 'minute': 71, 'team': t2},
        {'type': 'goal', 'player': 'Khenchoul', 'minute': 79, 'team': t2},
        {'type': 'goal', 'player': 'Mané', 'minute': 83, 'team': t2},
      ],
      t1,
      t2,
    );
    expect(events.goalsHome, 1);
    expect(events.goalsAway, 4);

    final published = MatchStatsSchema.resolvePublishedScores(
      fallbackHome: 1,
      fallbackAway: 5,
      eventCounts: events,
      scoreHome: 0,
      scoreAway: 5,
      staffOverride: true,
    );
    expect(published.home, 0);
    expect(published.away, 5);
  });

  test('Sans override, le live remonte au max des buteurs', () {
    final events = MatchStatsSchema.countFromEvents(
      [
        {'type': 'goal', 'player': 'Masson', 'minute': 9, 'team': t1},
        {'type': 'goal', 'player': 'Sylla', 'minute': 18, 'team': t2},
      ],
      t1,
      t2,
    );
    final published = MatchStatsSchema.resolvePublishedScores(
      fallbackHome: 0,
      fallbackAway: 1,
      eventCounts: events,
      scoreHome: 0,
      scoreAway: 1,
    );
    expect(published.home, 1);
    expect(published.away, 1);
  });
}
