// Page « Les actus » (onglet ACTUS).
//
//   flutter test test/screens/articles/articles_feed_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Le PNG (docs/mockups/accueil_v2/17_page_actus.png) n’est écrit qu’avec le
// define ; logique et interaction tournent toujours (sans Firebase).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/models/article_model.dart';
import 'package:dvcr/screens/articles/articles_feed_logic.dart';
import 'package:dvcr/screens/articles/articles_feed_view.dart';
import 'package:dvcr/widgets/dvcr_skinned_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

final _now = DateTime(2026, 12, 14, 9, 30);

const _assets = <String, String>{
  'a1': 'assets/images/stadebogny.jpg',
  'a2': 'assets/images/JOURDEMATCH.jpg',
  'a3': 'assets/images/thibaultetflo.jpg',
  'a4': 'assets/images/terrain.jpg',
  'a5': 'assets/images/IMG_0842.JPG',
  'a6': 'assets/images/dvcrlive.JPG',
};

ArticleModel _a(
  String id,
  String title,
  String category,
  int daysAgo, {
  bool featured = false,
  List<String> tags = const [],
  String? excerpt,
  int words = 600,
}) =>
    ArticleModel(
      id: id,
      title: title,
      content: List.filled(words, 'mot').join(' '),
      category: category,
      date: _now.subtract(Duration(days: daysAgo)),
      featured: featured,
      tags: tags,
      excerpt: excerpt,
    );

List<ArticleModel> _articles() => [
      _a('a2', 'Sedan – Épinal B : les compos probables et l’avant-match',
          'AVANT-MATCH', 0,
          tags: ['N3']),
      _a(
        'a1',
        'Victoire 3-1 face à Romans SC : le CSSA enchaîne au Dugauguez',
        'RÉSULTATS',
        1,
        featured: true,
        excerpt: 'Un match maîtrisé de bout en bout, un doublé de Dupont et '
            'une tribune en fusion : retour sur la soirée.',
      ),
      _a('a3', 'Chroniques sedanaises : souvenirs de la finale de 1961',
          'CHRONIQUES SEDANAISES', 3,
          words: 1400),
      _a('a4', 'Analyse : pourquoi le 4-3-3 du coach fait mal en N3', 'ANALYSE',
          5,
          tags: ['N3', 'Tactique']),
      _a('a5', 'Coulisses : une journée avec les bénévoles du club',
          'COULISSES', 9),
      _a('a6', 'Assemblée générale : le club présente son projet 2027', 'CLUB',
          12),
      _a('a7', 'Message de la rédaction', ArticleModel.kUncategorizedToutOnly,
          20),
    ];

Widget _page({Set<String>? favorites = const {'a4'}}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: ArticlesFeedView(
          articles: _articles(),
          onOpen: (_) {},
          isUnread: (id) => id == 'a1' || id == 'a2',
          favoriteIds: favorites,
          onToggleFavorite: (_) {},
          onOpenSite: () {},
          imageBuilder: (_, a, size) => HomeShelfAssetImage(
            _assets[a.id] ?? 'assets/images/terrain.jpg',
            size: size,
          ),
          now: _now,
        ),
      ),
    );

Finder _tab(String label) => find.descendant(
      of: find.byType(DvcrSkinnedTab),
      matching: find.text(label),
    );

Future<ByteData> _fileBytes(String path) async {
  final bytes = await File(path).readAsBytes();
  return ByteData.view(Uint8List.fromList(bytes).buffer);
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(_fileBytes(f));
    }
    await loader.load();
  }

  const inter = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];
  const barlow = [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black'
  ];
  await family('Inter', [for (final w in inter) 'google_fonts/Inter-$w.ttf']);
  await family('BarlowCondensed', [
    for (final w in barlow) 'google_fonts/BarlowCondensed-$w.ttf',
  ]);
  final exeDir = File(Platform.resolvedExecutable).parent;
  final candidates = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '${exeDir.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final c in candidates) {
    if (File(c).existsSync()) {
      await family('MaterialIcons', [c]);
      break;
    }
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('logique actus', () {
    test('onglets : Tout, Favoris, catégories réelles dans l’ordre', () {
      final tabs = articleTabs(_articles(), showFavorites: true);
      expect(tabs.map((t) => t.id), [
        ArticleTab.allId,
        ArticleTab.favoritesId,
        'RÉSULTATS',
        'AVANT-MATCH',
        'CHRONIQUES SEDANAISES',
        'ANALYSE',
        'COULISSES',
        'CLUB',
      ]);
    });

    test('onglets : pas de Favoris invité, catégories absentes masquées', () {
      final tabs = articleTabs([
        _a('x', 'x', 'ANALYSE', 1),
        _a('y', 'y', 'ACTUS', 1),
        _a('z', 'z', 'INTERVIEW', 1),
        _a('w', 'w', ArticleModel.kUncategorizedToutOnly, 1),
      ], showFavorites: false);
      expect(tabs.map((t) => t.id), [ArticleTab.allId, 'ANALYSE', 'INTERVIEW']);
    });

    test('filtre par onglet, favoris et étiquette', () {
      final all = _articles();
      expect(
        articlesForTab(all, const ArticleTab('ANALYSE')).map((a) => a.id),
        ['a4'],
      );
      expect(
        articlesForTab(all, const ArticleTab(ArticleTab.allId)).length,
        all.length,
      );
      expect(
        articlesForTab(
          all,
          const ArticleTab(ArticleTab.favoritesId),
          favoriteIds: {'a3', 'a6'},
        ).map((a) => a.id),
        ['a3', 'a6'],
      );
      expect(
        articlesForTab(all, const ArticleTab(ArticleTab.allId), tag: 'N3')
            .map((a) => a.id),
        ['a2', 'a4'],
      );
      expect(articleTagsOf(all), ['N3', 'Tactique']);
    });

    test('une : article featured, sinon le plus récent', () {
      expect(articleHeadline(_articles())!.id, 'a1');
      expect(articleHeadline(_articles().skip(2).toList())!.id, 'a3');
      expect(articleHeadline(const []), isNull);
    });

    test('libellés : date relative partagée avec DVCR TV et lecture', () {
      expect(articleReadingLabel(_a('r', 'r', 'CLUB', 0, words: 600)),
          '3 MIN DE LECTURE');
    });
  });

  testWidgets('page actus : une, dates relatives, onglets, étiquettes',
      (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();

    expect(find.text('LES ACTUS'), findsOneWidget);
    expect(find.text('À LA UNE'), findsOneWidget);
    expect(
      find.text(
          'VICTOIRE 3-1 FACE À ROMANS SC : LE CSSA ENCHAÎNE AU DUGAUGUEZ'),
      findsOneWidget,
    );
    expect(find.text('PUBLIÉ HIER · 3 MIN DE LECTURE'), findsOneWidget);
    expect(find.text('AUJOURD’HUI · 3 MIN'), findsOneWidget);
    expect(find.text('Lire ›'), findsOneWidget);

    final tabsScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    await tester.scrollUntilVisible(
      _tab('ANALYSE'),
      120,
      scrollable: tabsScroll.first,
    );
    await tester.pumpAndSettle();
    await tester.tap(_tab('ANALYSE'));
    await tester.pumpAndSettle();
    expect(find.text('Coulisses : une journée avec les bénévoles du club'),
        findsNothing);
    expect(find.text('Analyse : pourquoi le 4-3-3 du coach fait mal en N3'),
        findsOneWidget);
    expect(find.text('# Tactique'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Favoris'),
      -120,
      scrollable: tabsScroll.first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Analyse : pourquoi le 4-3-3 du coach fait mal en N3'),
        findsOneWidget);
    expect(find.text('Assemblée générale : le club présente son projet 2027'),
        findsNothing);
  });

  testWidgets('page actus invité : pas d’onglet Favoris', (tester) async {
    await tester.pumpWidget(_page(favorites: null));
    await tester.pumpAndSettle();
    expect(find.text('Favoris'), findsNothing);
    expect(find.byIcon(Icons.star_border_rounded), findsNothing);
  });

  testWidgets('aperçu PNG page actus', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _page()));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await GoogleFonts.pendingFonts()
          .timeout(const Duration(seconds: 10), onTimeout: () => const []);
      for (final el in find.byType(Image).evaluate()) {
        await precacheImage((el.widget as Image).image, el)
            .timeout(const Duration(seconds: 10), onTimeout: () {});
      }
    });
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _dpr);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/mockups/accueil_v2/17_page_actus.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
      debugPrint('[preview] ${file.absolute.path} '
          '(${image.width}×${image.height})');
    });
  }, skip: !_enabled);
}
