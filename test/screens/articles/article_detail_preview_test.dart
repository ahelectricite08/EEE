// Fiche article.
//
//   flutter test test/screens/articles/article_detail_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Le PNG (docs/mockups/accueil_v2/18_article_detail.png) n’est écrit qu’avec
// le define. Logique et interactions tournent toujours, sans Firebase.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/models/article_model.dart';
import 'package:dvcr/screens/articles/article_detail_view.dart';
import 'package:dvcr/screens/articles/article_detail_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

const _p1 =
    'Les poulains de Romain Philippotaux abordent la trêve avec sept points d’avance.';
const _p2 = 'Sylla et consorts devront se défaire de La Neuvillette.';
const _p3 =
    'La Neuvillette est devenue, au fil des semaines, un redoutable coupeur de têtes.';

ArticleModel _article({String? html, int words = 0}) {
  final filler = words <= 0
      ? ''
      : List.filled(
          words,
          'Le groupe travaille les transitions et le pressing au Dugauguez.',
        ).join(' ');
  final tail = filler.isEmpty ? _p3 : '$_p3 $filler';
  return ArticleModel(
    id: 'sedan-hiver',
    title: 'Sedan, 7 points pour passer l’hiver au chaud',
    content: '$_p1\n\n$_p2\n\n$tail',
    contentHtml: html,
    excerpt:
        'Vainqueurs de leur dauphin rémois (2-1) la semaine dernière, les poulains du bouillant Romain Philippotaux ont l’occasion de donner une toute autre dimension à leur succès.',
    category: 'RÉSULTATS',
    date: DateTime(2026, 12, 11),
    authorName: 'Rédaction DVCR',
    tags: const ['N3'],
    viewsCount: 157,
    likesCount: 2,
    imageUrl: 'https://static.wixstatic.com/media/cover.jpg',
  );
}

Widget _banner() {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: AspectRatio(
      aspectRatio: 3,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF0A4438),
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          border: Border.all(color: const Color(0xFFC8A436), width: 1),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Container(width: 3, height: 28, color: const Color(0xFFC8A436)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PARTENAIRE',
                    style: GoogleFonts.inter(
                      color: const Color(0xFFC8A436),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    'SOUTENEZ LE CLUB',
                    style: GoogleFonts.barlowCondensed(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _host(
  ArticleModel article, {
  required ScrollController scroll,
  required ValueNotifier<double> progress,
  bool liked = true,
  bool favorite = true,
  bool showFavorite = true,
  VoidCallback? onBack,
  VoidCallback? onShare,
  VoidCallback? onLike,
  VoidCallback? onFavorite,
  VoidCallback? onReading,
  VoidCallback? onEdit,
  Widget? banner,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: ArticleDetailView(
        article: article,
        scrollController: scroll,
        readProgress: progress,
        fontSize: 17,
        liked: liked,
        isFavorite: favorite,
        showFavorite: showFavorite,
        onBack: onBack ?? () {},
        onShare: onShare ?? () {},
        onLike: onLike ?? () {},
        onFavorite: onFavorite ?? () {},
        onReadingOptions: onReading ?? () {},
        onEdit: onEdit,
        partnerBanner: banner ?? _banner(),
        coverBuilder: (_, __) => Image.asset(
          'assets/images/stadebogny.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(0, 0.15),
        ),
      ),
    ),
  );
}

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
    'Black',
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

  group('coupe du corps', () {
    test('après deux paragraphes, les balises parentes sont refermées', () {
      const html = '<div class="post">'
          '<p>Un premier paragraphe assez long pour compter.</p>'
          '<p>Un deuxième paragraphe assez long pour compter.</p>'
          '<p>Un troisième paragraphe qui suit la bannière.</p>'
          '</div>';
      final parts = splitArticleHtmlAfterParagraphs(html);
      expect(parts.hasTail, isTrue);
      expect(parts.head, contains('deuxième'));
      expect(parts.head, isNot(contains('troisième')));
      expect(parts.head, endsWith('</div>'));
      expect(parts.tail, startsWith('<div>'));
      expect(parts.tail, contains('troisième'));
    });

    test('un seul paragraphe : pas de coupe', () {
      final parts = splitArticleHtmlAfterParagraphs(
        '<p>Un seul paragraphe assez long pour rester entier dans la fiche.</p>',
      );
      expect(parts.hasTail, isFalse);
    });

    test('blocs Wix type=paragraph', () {
      const html = '<div type="paragraph"><span>'
          'Premier bloc de texte suffisamment long.'
          '</span></div><div type="paragraph"><span>'
          'Deuxième bloc de texte suffisamment long.'
          '</span></div><div type="paragraph"><span>'
          'Troisième bloc après la bannière.'
          '</span></div>';
      final parts = splitArticleHtmlAfterParagraphs(html);
      expect(parts.head, isNot(contains('Troisième')));
      expect(parts.tail, contains('Troisième'));
    });

    test('couverture : avif et canva ne partent pas tels quels', () {
      final url = articleCoverDisplayUrl(
        'https://static.wixstatic.com/media/abc.jpg/v1/fill/w_90,h_90,enc_avif,quality_auto/abc.jpg',
      );
      expect(url, isNot(contains('enc_avif')));
      expect(url, isNot(contains('w_90')));
      expect(articleCoverDisplayUrl(''), isEmpty);
      expect(
        articleCoverDisplayUrl('https://media.canva.com/abc/image.jpg'),
        isEmpty,
      );
    });
  });

  testWidgets('fiche : titre, actions, bannière après deux paragraphes',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final scroll = ScrollController();
    final progress = ValueNotifier<double>(0);
    addTearDown(scroll.dispose);
    addTearDown(progress.dispose);

    var likes = 0;
    var favs = 0;
    var shares = 0;
    var reads = 0;
    var backs = 0;
    var edits = 0;

    await tester.pumpWidget(
      _host(
        _article(),
        scroll: scroll,
        progress: progress,
        onBack: () => backs++,
        onShare: () => shares++,
        onLike: () => likes++,
        onFavorite: () => favs++,
        onReading: () => reads++,
        onEdit: () => edits++,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('SEDAN, 7 POINTS POUR PASSER L’HIVER AU CHAUD'),
      findsOneWidget,
    );
    expect(find.text('RÉSULTATS'), findsOneWidget);
    expect(find.textContaining('dauphin rémois'), findsOneWidget);
    expect(find.textContaining('Rédaction DVCR'), findsOneWidget);
    expect(find.textContaining('11 décembre 2026'), findsOneWidget);
    expect(find.text('2 j’aime'), findsOneWidget);
    expect(find.text('Lecture'), findsOneWidget);
    expect(find.text('Favori'), findsOneWidget);
    expect(find.text('Modifier'), findsOneWidget);
    expect(find.text('157 vues'), findsOneWidget);
    expect(find.text('PARTENAIRE'), findsOneWidget);

    final first = tester.getTopLeft(find.text(_p1)).dy;
    final second = tester.getTopLeft(find.text(_p2)).dy;
    final banner = tester.getTopLeft(find.text('PARTENAIRE')).dy;
    final third = tester.getTopLeft(find.textContaining('redoutable')).dy;
    expect(first, lessThan(second));
    expect(second, lessThan(banner));
    expect(banner, lessThan(third));

    await tester.tap(find.text('2 j’aime'));
    await tester.tap(find.text('Lecture'));
    await tester.tap(find.text('Favori'));
    await tester.tap(find.text('Modifier'));
    await tester.tap(find.text('Partager'));
    await tester.tap(find.byTooltip('Partager'));
    await tester.tap(find.byTooltip('Retour'));
    await tester.pump();

    expect(likes, 1);
    expect(reads, 1);
    expect(favs, 1);
    expect(edits, 1);
    expect(shares, 2);
    expect(backs, 1);
  });

  testWidgets('invité : pas de favori ni de modifier', (tester) async {
    final scroll = ScrollController();
    final progress = ValueNotifier<double>(0);
    addTearDown(scroll.dispose);
    addTearDown(progress.dispose);

    await tester.pumpWidget(
      _host(
        _article(),
        scroll: scroll,
        progress: progress,
        showFavorite: false,
        favorite: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Favori'), findsNothing);
    expect(find.text('Modifier'), findsNothing);
    expect(find.byTooltip('Retour'), findsOneWidget);
  });

  testWidgets('html Wix : la bannière s’insère sans perdre la suite',
      (tester) async {
    final scroll = ScrollController();
    final progress = ValueNotifier<double>(0);
    addTearDown(scroll.dispose);
    addTearDown(progress.dispose);

    const html = '<article><p>Premier paragraphe html assez long pour la coupe '
        'du corps et le placement de la bannière.</p>'
        '<p>Deuxième paragraphe html assez long pour la coupe du corps.</p>'
        '<p>Troisième paragraphe html après la bannière partenaire.</p>'
        '</article>';
    await tester.pumpWidget(
      _host(
        _article(html: html),
        scroll: scroll,
        progress: progress,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Premier paragraphe html'), findsOneWidget);
    expect(find.textContaining('Troisième paragraphe html'), findsOneWidget);
    final banner = tester.getTopLeft(find.text('PARTENAIRE')).dy;
    final third =
        tester.getTopLeft(find.textContaining('Troisième paragraphe html')).dy;
    expect(banner, lessThan(third));
  });

  testWidgets('aperçu PNG fiche article', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    final scroll = ScrollController();
    final progress = ValueNotifier<double>(0);
    addTearDown(scroll.dispose);
    addTearDown(progress.dispose);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _host(
          _article(words: 40),
          scroll: scroll,
          progress: progress,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await GoogleFonts.pendingFonts()
          .timeout(const Duration(seconds: 10), onTimeout: () => const []);
      for (final el in find.byType(Image).evaluate()) {
        final image = el.widget as Image;
        await precacheImage(image.image, el)
            .timeout(const Duration(seconds: 10), onTimeout: () {});
      }
    });
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _dpr);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/mockups/accueil_v2/18_article_detail.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
      debugPrint(
        '[preview] ${file.absolute.path} (${image.width}×${image.height})',
      );
    });
  }, skip: !_enabled);
}
