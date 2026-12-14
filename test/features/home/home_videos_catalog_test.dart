import 'package:dvcr/features/home/domain/home_videos_catalog.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter_test/flutter_test.dart';

VideoModel _v(
  String id,
  String title,
  DateTime date, {
  String category = 'matchday',
  String duration = '05:00',
  bool hidden = false,
  bool isShort = false,
}) =>
    VideoModel(
      id: 'doc_$id',
      title: title,
      youtubeId: id,
      duration: duration,
      date: date,
      category: category,
      hidden: hidden,
      isShort: isShort,
    );

void main() {
  final d = DateTime(2026, 12, 10);
  final pool = [
    _v('a', 'Résumé CSSA 3-1 Romans', d.subtract(const Duration(days: 3)),
        category: 'resume'),
    _v('b', 'Interview du coach', d),
    _v('c', 'Le débrief du week-end', d.subtract(const Duration(days: 1)),
        category: 'podcast'),
    _v('b', 'Interview du coach (doublon)', d),
    _v('h', 'Masquée', d, hidden: true),
    _v('s', 'Un short', d, isShort: true),
    _v('m', 'Avant Sedan – Épinal', d.subtract(const Duration(days: 5))),
  ];

  group('homeVideoCatalog', () {
    test('plus récent d’abord, sans doublon, masquée ni Short', () {
      final c = homeVideoCatalog(pool);
      expect(c.map((v) => v.cleanId), ['b', 'c', 'a', 'm']);
    });

    test('index de départ : vidéo touchée, sinon la plus récente', () {
      final c = homeVideoCatalog(pool);
      expect(homeVideoStartIndex(c, 'a'), 2);
      expect(homeVideoStartIndex(c, 'doc_c'), 1);
      expect(homeVideoStartIndex(c, null), 0);
      expect(homeVideoStartIndex(c, 'inconnue'), 0);
    });
  });

  group('onglets', () {
    final c = homeVideoCatalog(pool);

    test('DVCR TV, Favoris si connecté, puis familles non vides', () {
      expect(
        homeVideoTabs(c, showFavorites: true).map((t) => t.label),
        ['DVCR TV', 'Favoris', 'RÉSUMÉS', 'JOUR DE MATCH', 'INTERVIEWS',
          'ÉMISSIONS'],
      );
      expect(
        homeVideoTabs(c, showFavorites: false).map((t) => t.id),
        isNot(contains(HomeVideoTab.favoritesId)),
      );
    });

    test('filtrage par famille, ordre du catalogue conservé', () {
      final tabs = homeVideoTabs(c, showFavorites: false);
      List<String> ids(String label) => homeVideosForTab(
            c,
            tabs.firstWhere((t) => t.label == label),
          ).map((v) => v.cleanId).toList();

      expect(ids('DVCR TV'), ['b', 'c', 'a', 'm']);
      expect(ids('RÉSUMÉS'), ['a']);
      expect(ids('INTERVIEWS'), ['b']);
      expect(ids('ÉMISSIONS'), ['c']);
      expect(ids('JOUR DE MATCH'), ['m']);
    });

    test('l’émission DVCR FC a son onglet, avant la famille du titre', () {
      final withFc = homeVideoCatalog([
        ...pool,
        _v('fc', 'DVCR FC - venez jouer avec nous (débrief)', d,
            category: 'podcast'),
      ]);
      final tabs = homeVideoTabs(withFc, showFavorites: false);
      expect(tabs.map((t) => t.label), contains('DVCR FC'));
      final fc = tabs.firstWhere((t) => t.label == 'DVCR FC');
      expect(homeVideosForTab(withFc, fc).map((v) => v.cleanId), ['fc']);
      final em = tabs.firstWhere((t) => t.label == 'ÉMISSIONS');
      expect(homeVideosForTab(withFc, em).map((v) => v.cleanId), ['c']);
    });

    test('favoris par id Firestore ou id YouTube', () {
      const fav = HomeVideoTab(HomeVideoTab.favoritesId, 'Favoris');
      final out = homeVideosForTab(c, fav, favoriteIds: {'doc_a', 'm'});
      expect(out.map((v) => v.cleanId), ['a', 'm']);
      expect(homeVideosForTab(c, fav), isEmpty);
    });
  });

  group('encart partenaire après la 2e vidéo', () {
    test('0 ou 1 vidéo : pas d’encart', () {
      expect(homeVideoPartnerBannerRow(0), isNull);
      expect(homeVideoPartnerBannerRow(1), isNull);
      expect(homeVideoListRowCount(0, hasPartnerBanner: true), 0);
      expect(homeVideoListRowCount(1, hasPartnerBanner: true), 1);
      expect(homeVideoIndexForRow(0, 1, hasPartnerBanner: true), 0);
    });

    test('≥ 2 vidéos : encart en ligne 2, puis la suite', () {
      expect(homeVideoPartnerBannerRow(2), 2);
      expect(homeVideoPartnerBannerRow(7), 2);
      expect(homeVideoListRowCount(4, hasPartnerBanner: true), 5);
      expect(homeVideoListRowCount(4, hasPartnerBanner: false), 4);
      expect(
        [
          for (var row = 0; row < 5; row++)
            homeVideoIndexForRow(row, 4, hasPartnerBanner: true),
        ],
        [0, 1, null, 2, 3],
      );
    });
  });

  group('homeVideoDateLabel', () {
    final now = DateTime(2026, 12, 14, 0, 16);

    test('aujourd’hui / hier / il y a n jours / date', () {
      expect(homeVideoDateLabel(DateTime(2026, 12, 14, 0, 5), now),
          'AUJOURD’HUI');
      expect(homeVideoDateLabel(DateTime(2026, 12, 13, 23, 50), now), 'HIER');
      expect(homeVideoDateLabel(DateTime(2026, 12, 11, 9), now),
          'IL Y A 3 JOURS');
      expect(homeVideoDateLabel(DateTime(2026, 12, 8), now), 'IL Y A 6 JOURS');
      expect(homeVideoDateLabel(DateTime(2026, 12, 7), now), '07/12/2026');
      expect(homeVideoDateLabel(DateTime(2025, 1, 5), now), '05/01/2025');
    });

    test('variante « PUBLIÉ » en tête de page', () {
      expect(
        homeVideoDateLabel(DateTime(2026, 12, 13), now, published: true),
        'PUBLIÉ HIER',
      );
      expect(
        homeVideoDateLabel(DateTime(2026, 12, 14), now, published: true),
        'PUBLIÉ AUJOURD’HUI',
      );
      expect(
        homeVideoDateLabel(DateTime(2026, 12, 11), now, published: true),
        'IL Y A 3 JOURS',
      );
    });

    test('changement d’heure : pas de jour perdu', () {
      final spring = DateTime(2027, 3, 29, 0, 30);
      expect(homeVideoDateLabel(DateTime(2027, 3, 28, 1), spring), 'HIER');
    });
  });
}
