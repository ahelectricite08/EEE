import 'package:dvcr/models/match_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> _base({String? youtubeUrl}) => {
        'id': 'fff_1',
        'team1': 'CSSA',
        'team2': 'X',
        'date': DateTime(2026, 11, 30, 15).toIso8601String(),
        'competition': 'Régional 1',
        'status': 'upcoming',
        if (youtubeUrl != null) 'youtubeUrl': youtubeUrl,
      };

  test('youtubeUrl roundtrip fromJson / toJson', () {
    const url = 'https://www.youtube.com/watch?v=abcdefghijk';
    final m = MatchModel.fromJson(_base(youtubeUrl: url));
    expect(m.youtubeUrl, url);
    expect(m.toJson()['youtubeUrl'], url);
  });

  test('youtubeUrl vide ou absent = null', () {
    expect(MatchModel.fromJson(_base(youtubeUrl: '  ')).youtubeUrl, isNull);
    expect(MatchModel.fromJson(_base()).youtubeUrl, isNull);
  });
}
