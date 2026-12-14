import 'package:dvcr/features/home/domain/home_shorts.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter_test/flutter_test.dart';

VideoModel _v(
  String id, {
  int day = 1,
  bool short = true,
  bool pinned = false,
  bool hidden = false,
  String duration = '',
  int seconds = 0,
}) =>
    VideoModel(
      id: 'doc_$id',
      title: 'Vidéo $id',
      youtubeId: id,
      duration: duration,
      date: DateTime(2026, 12, day),
      category: short ? 'shorts' : 'resume',
      isShort: short,
      pinned: pinned,
      hidden: hidden,
      durationSeconds: seconds,
    );

void main() {
  group('homeShortsFeed', () {
    test('Shorts visibles seulement, épinglés puis plus récents', () {
      final feed = homeShortsFeed([
        _v('a', day: 3),
        _v('long', day: 9, short: false, duration: '12:00'),
        _v('b', day: 10),
        _v('hidden', day: 11, hidden: true),
        _v('pin', day: 1, pinned: true),
        _v('c', day: 5),
      ]);
      expect(feed.map((v) => v.cleanId), ['pin', 'b', 'c', 'a']);
    });

    test('vidéo ≤ 60 s hors playlist Shorts = Short ; doublons retirés', () {
      final feed = homeShortsFeed([
        _v('x', day: 2, short: false, duration: '0:45'),
        _v('x', day: 2),
        _v('y', day: 4, short: false, duration: '1:05'),
      ]);
      expect(feed.map((v) => v.cleanId), ['x']);
    });
  });

  test('homeShortIndex : id YouTube ou Firestore, sinon 0', () {
    final list = [_v('a'), _v('b'), _v('c')];
    expect(homeShortIndex(list, 'b'), 1);
    expect(homeShortIndex(list, 'doc_c'), 2);
    expect(homeShortIndex(list, 'zz'), 0);
    expect(homeShortIndex(list, null), 0);
  });

  test('homeShortOverlayMeta : casse douce, vues optionnelles', () {
    final now = DateTime(2026, 12, 14, 22);
    expect(
      homeShortOverlayMeta(DateTime(2026, 12, 14, 8), now, 850),
      'Aujourd’hui · 850 vues',
    );
    expect(
      homeShortOverlayMeta(DateTime(2026, 12, 13), now, 2000),
      'Hier · 2 k vues',
    );
    expect(
      homeShortOverlayMeta(DateTime(2026, 12, 11), now, 0),
      'Il y a 3 jours',
    );
    expect(
      homeShortOverlayMeta(DateTime(2026, 11, 28), now, 1),
      '28/11/2026 · 1 vue',
    );
  });

  test('homeShortViewsLabel', () {
    expect(homeShortViewsLabel(0), '');
    expect(homeShortViewsLabel(1), '1 vue');
    expect(homeShortViewsLabel(850), '850 vues');
    expect(homeShortViewsLabel(1000), '1 k vues');
    expect(homeShortViewsLabel(12840), '12,8 k vues');
    expect(homeShortViewsLabel(254000), '254 k vues');
    expect(homeShortViewsLabel(3400000), '3,4 M vues');
  });

  test('homeShortDurationLabel', () {
    expect(homeShortDurationLabel(_v('a', duration: '0:42')), '0:42');
    expect(homeShortDurationLabel(_v('a', duration: '0:00', seconds: 37)),
        '0:37');
    expect(homeShortDurationLabel(_v('a')), '');
  });
}
