import 'package:dvcr/utils/youtube_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('canonicalUrl ID nu → watch URL', () {
    expect(
      YoutubeParser.canonicalUrl('dQw4w9WgXcQ'),
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
  });

  test('canonicalUrl youtu.be (sans si=)', () {
    expect(
      YoutubeParser.canonicalUrl('https://youtu.be/dQw4w9WgXcQ?si=abc'),
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
  });

  test('canonicalUrl embed → watch URL', () {
    expect(
      YoutubeParser.canonicalUrl(
        'https://www.youtube.com/embed/dQw4w9WgXcQ?rel=0',
      ),
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
  });

  test('canonicalUrl vide = null', () {
    expect(YoutubeParser.canonicalUrl('  '), isNull);
    expect(YoutubeParser.canonicalUrl(''), isNull);
  });
}
