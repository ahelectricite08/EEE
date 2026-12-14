// Aperçus du bas de l’Accueil (L’univers DVCR | Nos vidéos, podcast,
// résultats) en PNG.
//
//   flutter test test/features/home/accueil_bas_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit dans docs/mockups/accueil_v2/. Ignoré sans le define (CI inchangée).
// Podcast / résultat : répliques visuelles des widgets privés de
// l’Accueil (même recette que le bandeau de accueil_v2_preview_test).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/domain/home_podcasts.dart';
import 'package:dvcr/features/home/domain/home_shelf.dart';
import 'package:dvcr/features/home/presentation/screens/home_podcasts_page.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shell_header.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/services/podcast_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _outDir = 'docs/mockups/accueil_v2';
const _w = 390.0;
const _size = Size(_w, 844);
const _dpr = 3.0;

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
  await family('Inter', [
    for (final w in inter) 'google_fonts/Inter-$w.ttf',
    'google_fonts/Inter-Italic.ttf',
  ]);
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

// ── Données d’aperçu (pas de réseau) ────────────────────────────────────────

const _videos = [
  (
    'assets/images/IMG_0842.JPG',
    'matchday',
    'Interview — le coach après Sedan / Châlons',
    '06:12',
  ),
  ('assets/images/JOURDEMATCH.jpg', 'resume', 'CSSA 3-1 Romans SC', '04:47'),
  (
    'assets/images/thibaultetflo.jpg',
    'podcast',
    'Le débrief du week-end en tribune de presse',
    '52:03',
  ),
];

List<HomeUniversCard> _univers() {
  HomeUniversCard card(
    String id,
    String asset,
    String kicker,
    String title,
    String caption, {
    Alignment align = Alignment.center,
  }) =>
      HomeUniversCard(
        id: id,
        kicker: kicker,
        title: title,
        caption: caption,
        image: (_, size) =>
            HomeShelfAssetImage(asset, size: size, alignment: align),
        onTap: () {},
      );
  final entries = buildHomeUnivers(showAdhesion: true, showPodcast: true);
  return [
    for (final e in entries)
      switch (e) {
        HomeUniversEntry.adhesion => card(
            'adhesion',
            'assets/images/adhesion_banner_bg.png',
            'Association',
            'Adhère',
            'Deviens adhérent DVCR 2026/27',
          ),
        HomeUniversEntry.podcast => card(
            'podcast',
            'assets/images/IMG_0377.JPG',
            'Audio',
            'Le podcast',
            'Chroniques, débats et Dudule Quiz',
            align: const Alignment(0.1, -0.3),
          ),
        HomeUniversEntry.reseaux => card(
            'reseaux',
            'assets/images/dvcrlive.JPG',
            'Communauté',
            'Nos réseaux',
            'Suis DVCR partout',
            align: const Alignment(0, -0.4),
          ),
        HomeUniversEntry.classement => card(
            'classement',
            'assets/images/terrain.jpg',
            'Championnat',
            'Le classement',
            'Le tableau officiel FFF',
            align: const Alignment(0, 0.2),
          ),
      },
  ];
}

Widget _duo() {
  final cards = _univers();
  const pad = EdgeInsets.only(bottom: 10);
  return HomeShelfDuo(
    leftHeader: HomeShelfHeader(
      title: 'L’univers DVCR',
      padding: pad,
      onTap: () {},
    ),
    leftTile: HomeShelfPager(
      itemCount: cards.length,
      itemBuilder: (context, i) => LayoutBuilder(
        builder: (context, c) => HomeUniversTile(
          image: cards[i].image(context, c.biggest),
          kicker: cards[i].kicker,
          title: cards[i].title,
          caption: cards[i].caption,
        ),
      ),
    ),
    rightHeader: HomeShelfHeader(
      title: 'Nos vidéos',
      padding: pad,
      onTap: () {},
    ),
    rightTile: HomeShelfPager(
      itemCount: _videos.length,
      itemBuilder: (context, i) => LayoutBuilder(
        builder: (context, c) => HomeVideoShelfCard(
          image: HomeShelfAssetImage(_videos[i].$1, size: c.biggest),
          tag: homeVideoTag(category: _videos[i].$2, title: _videos[i].$3),
          title: _videos[i].$3,
          duration: _videos[i].$4,
        ),
      ),
    ),
  );
}

// ── Répliques des rails privés ─────────────────────────────────────────────

Widget _resultCard(
  String comp,
  String t1,
  String t2,
  int s1,
  int s2,
  String date,
  String label,
  Color accent,
  String asset,
) {
  Widget side(String name, {bool end = false}) => Column(
        crossAxisAlignment:
            end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withAlpha(90)),
            ),
            child: const Icon(Icons.shield_outlined,
                size: 18, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            name.toUpperCase(),
            maxLines: 2,
            textAlign: end ? TextAlign.right : TextAlign.left,
            style: GoogleFonts.barlowCondensed(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.05,
            ),
          ),
        ],
      );
  return Container(
    decoration: HomeTheme.paper(radius: HomeShelfStyle.radius),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 178,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(asset, fit: BoxFit.cover, cacheWidth: 900),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.35, 1.0],
                    colors: [
                      Colors.black.withAlpha(10),
                      Colors.black.withAlpha(55),
                      Colors.black.withAlpha(205),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 16,
                right: 12,
                child: Row(
                  children: [
                    Text(comp.toUpperCase(),
                        style: HomeType.kickerOnPhoto
                            .copyWith(letterSpacing: 1.1)),
                    const Spacer(),
                    Text('TERMINÉ',
                        style: HomeType.kickerOnPhoto
                            .copyWith(letterSpacing: 1.1)),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: side(t1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$s1  –  $s2',
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.0,
                              letterSpacing: -1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            date,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: side(t2, end: true)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Container(width: 2, height: 12, color: accent),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const Spacer(),
              Text(
                'Voir le match',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: homeGreen,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_ios_rounded,
                  size: 10, color: homeGreen),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _resultsRail() {
  const cardW = _w * 0.8;
  return SizedBox(
    height: 236,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
      children: [
        SizedBox(
          width: cardW,
          child: Align(
            alignment: Alignment.topCenter,
            child: _resultCard('Régional 1', 'Reims Sainte-Anne',
                'CS Sedan Ardennes', 1, 2, 'Lun. 14 déc.', 'VICTOIRE',
                homeGreenBright, 'assets/images/stadebogny.jpg'),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: cardW,
          child: Align(
            alignment: Alignment.topCenter,
            child: _resultCard('Régional 1', 'CS Sedan Ardennes',
                'SAS Épinal B', 0, 0, 'Sam. 6 déc.', 'MATCH NUL',
                homeGold, 'assets/images/terrain.jpg'),
          ),
        ),
      ],
    ),
  );
}

Widget _partnerBanner() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AspectRatio(
        aspectRatio: 3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: homeSurfaceMuted,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: homeHairline),
          ),
          child: Center(
            child: Text(
              'ENCART PARTENAIRE (ADMIN) · 3:1',
              style: HomeType.kicker,
            ),
          ),
        ),
      ),
    );

Widget _newsTail() {
  const news = [
    ('assets/images/terrain.jpg', 'Avant-match', 'Sedan – Châlons : le CSSA veut finir 2026 en tête', 'Il y a 3h'),
    ('assets/images/stadebogny.jpg', 'Coulisses', 'Une soirée au Dugauguez avec les bénévoles', 'Hier'),
  ];
  return SizedBox(
    height: HomeNewsRailCard.height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
      itemCount: news.length,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, i) => HomeNewsRailCard(
        image: Image.asset(news[i].$1, fit: BoxFit.cover, cacheWidth: 264),
        kicker: news[i].$2,
        title: news[i].$3,
        dateLabel: news[i].$4,
      ),
    ),
  );
}

/// Bas de l’Accueil, dans l’ordre de l’app.
List<Widget> _lower({required bool withNewsContext}) => [
      if (withNewsContext) ...[
        const SizedBox(height: 56),
        HomeSectionHeader(
          title: 'LES DERNIÈRES ACTUS',
          icon: Icons.article_outlined,
          showBadge: false,
          onSeeAll: () {},
        ),
        _newsTail(),
      ] else
        const SizedBox(height: 24),
      const SizedBox(height: HomeShelfStyle.sectionGap),
      _duo(),
      const SizedBox(height: HomeShelfStyle.sectionGap),
      _partnerBanner(),
      const SizedBox(height: HomeShelfStyle.sectionGap),
      HomeShelfHeader(title: 'Derniers résultats', onTap: () {}),
      _resultsRail(),
      const SizedBox(height: 120),
    ];

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget child, {
  required bool fullHeight,
}) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(_w, 4000) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  final content = ColoredBox(color: HomeTheme.scaffold, child: child);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        color: HomeTheme.scaffold,
        child: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: _w,
              height: fullHeight ? null : _size.height,
              child: fullHeight
                  ? content
                  : ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: content,
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 10), onTimeout: () {});
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    debugPrint('[preview] ${file.absolute.path} '
        '(${image.width}×${image.height})');
  });
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('aperçus bas de l’Accueil', (tester) async {
    await tester.runAsync(_loadFonts);

    await _shoot(
      tester,
      '10_accueil_bas_videos_univers',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _lower(withNewsContext: true),
      ),
      fullHeight: false,
    );

    await _shoot(
      tester,
      '11_accueil_bas_complet',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: _lower(withNewsContext: true),
      ),
      fullHeight: true,
    );

    final eps = [
      ('Dudule Quiz spécial Noël + le mercato d’hiver du CSSA', 10, '58:12'),
      ('Sedan – Épinal : on refait le match avec les supporters', 3, '1:04:30'),
      ('Le débrief : Reims Sainte-Anne 1-2 CSSA, la victoire du cœur', 26, '41:05'),
      ('Chronique : le Dugauguez, 25 ans après', 19, '47:40'),
      ('Épisode 38 — Le point à la trêve avec le capitaine', 12, '52:00'),
      ('Dudule Quiz #7 : spécial anciens du CSSA', 5, '38:20'),
      ('Épisode 37 — Le derby des Ardennes vu de la tribune presse', 28, '1:12:04'),
      ('Le débrief : coupe Grand Est, le parcours continue', 21, '44:18'),
    ];
    final rows = buildHomePodcastRows(
      [
        for (var i = 0; i < eps.length; i++)
          PodcastEpisode(
            title: eps[i].$1,
            duration: eps[i].$3,
            pubDate: i < 2
                ? DateTime(2026, 12, eps[i].$2)
                : DateTime(2026, 11, eps[i].$2),
            mp3Url: 'ep$i',
          ),
      ],
      currentIndex: 1,
      isPlaying: true,
    );
    await _shoot(
      tester,
      '12_page_podcasts',
      MediaQuery(
        data: const MediaQueryData(
          size: _size,
          padding: EdgeInsets.only(top: 47, bottom: 34),
        ),
        child: SizedBox.fromSize(
          size: _size,
          child: HomePodcastsView(
            rows: rows,
            currentProgress: 0.32,
            onClose: () {},
            onRefresh: () async {},
            onTapRow: (_) {},
          ),
        ),
      ),
      fullHeight: false,
    );
  }, skip: !_enabled);
}
