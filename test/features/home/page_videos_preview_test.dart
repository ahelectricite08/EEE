// Page « DVCR TV » : en page (« Nos vidéos » hors coque) et en onglet de la
// barre du bas, avec le rail Shorts.
//
//   flutter test test/features/home/page_videos_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Les PNG (docs/mockups/accueil_v2/13_page_videos.png et
// 16_onglet_dvcr_tv_shorts.png) ne sont écrits qu’avec le define ; les tests
// d’interaction tournent toujours (sans réseau : lecteur coupé, vignettes
// locales).
import 'package:dvcr/features/home/presentation/screens/home_videos_page.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/widgets/youtube_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/dvcr_mockup_kit.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;
const _safeTop = 47.0;
const _safeBottom = 34.0;

final _now = DateTime(2026, 12, 14, 0, 16);

final _assets = <String, String>{
  'v1': 'assets/images/IMG_0842.JPG',
  'v2': 'assets/images/JOURDEMATCH.jpg',
  'v3': 'assets/images/thibaultetflo.jpg',
  'v4': 'assets/images/stadebogny.jpg',
  'v5': 'assets/images/terrain.jpg',
  'v6': 'assets/images/dvcrlive.JPG',
  's1': 'assets/images/IMG_0377.JPG',
  's2': 'assets/images/dvcrlive.JPG',
  's3': 'assets/images/thibaultetflo.jpg',
  's4': 'assets/images/stadeepernay.jpg',
  's5': 'assets/images/IMG_0842.JPG',
};

List<VideoModel> _videos() {
  VideoModel v(String id, String title, int daysAgo, String cat, String dur) =>
      VideoModel(
        id: 'doc_$id',
        title: title,
        youtubeId: id,
        duration: dur,
        date: _now.subtract(Duration(days: daysAgo)),
        category: cat,
      );
  return [
    v('v1', 'Interview — le coach après Sedan / Châlons', 1, 'matchday',
        '06:12'),
    v('v2', 'Résumé : CSSA 3-1 Romans SC, le match en vidéo', 3, 'resume',
        '04:47'),
    v('v3', 'Le débrief du week-end en tribune de presse', 5, 'podcast',
        '52:03'),
    v('v4', 'Une soirée au Dugauguez avec les bénévoles — coulisses', 9,
        'matchday', '11:30'),
    v('v5', 'Jour de match : Sedan – Épinal B vu du bord terrain', 12,
        'matchday', '08:05'),
    v('v6', 'Résumé : Reims Sainte-Anne 1-2 CSSA', 16, 'resume', '05:21'),
    v('v7', 'DVCR FC - venez jouer avec nous', 18, 'podcast', '1:22:58'),
  ];
}

List<VideoModel> _shorts() {
  VideoModel s(String id, String title, int daysAgo, String dur, int views) =>
      VideoModel(
        id: 'short_$id',
        title: title,
        youtubeId: id,
        duration: dur,
        date: _now.subtract(Duration(days: daysAgo)),
        category: 'shorts',
        isShort: true,
        views: views,
      );
  return [
    s('s2', 'Le but de la victoire vu de la tribune Est', 2, '0:38', 4210),
    s('s1', 'Les ultras font chanter le Dugauguez', 1, '0:24', 12800),
    s('s3', 'Thibault et Flo : le pari perdu', 4, '0:51', 980),
    s('s4', 'Échauffement à Épernay', 6, '0:19', 2300),
    s('s5', 'Le coach en 30 secondes', 8, '0:30', 1540),
  ];
}

Widget _image(BuildContext _, VideoModel v, Size size) => HomeShelfAssetImage(
      _assets[v.cleanId] ?? 'assets/images/terrain.jpg',
      size: size,
    );

HomeVideosPage _pageWidget({
  String? start,
  bool embedded = false,
  void Function(BuildContext, List<VideoModel>, int)? onOpenShort,
  Widget? playerFacade,
}) =>
    HomeVideosPage(
      initialVideoId: start,
      embedded: embedded,
      videos: _videos(),
      shorts: _shorts(),
      onOpenShort: onOpenShort ?? (_, __, ___) {},
      showFavorites: true,
      favoriteIdsLoader: () async => {'doc_v3'},
      descriptionLoader: (_) async => 'Après la victoire contre Châlons, '
          'le coach revient sur la prestation du CSSA.',
      imageBuilder: _image,
      enablePlayer: false,
      now: _now,
      playerFacade: playerFacade,
    );

Widget _page({
  String? start,
  void Function(BuildContext, List<VideoModel>, int)? onOpenShort,
}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _pageWidget(start: start, onOpenShort: onOpenShort),
    );

/// Onglet dans une coque factice : barre flottante par-dessus, comme
/// [MainNavigation] (`extendBody`).
Widget _tabShell() => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(_w, _h),
          devicePixelRatio: _dpr,
          padding: EdgeInsets.only(top: _safeTop, bottom: _safeBottom),
          viewPadding: EdgeInsets.only(top: _safeTop, bottom: _safeBottom),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(child: _pageWidget(embedded: true)),
              Positioned(
                left: 14,
                right: 14,
                bottom: _safeBottom + 10,
                child: glassNavReplica(selected: 1),
              ),
            ],
          ),
        ),
      ),
    );

final _mainScrollable = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(_w, _h) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('page vidéos : départ, onglets, changement de vidéo',
      (tester) async {
    _phone(tester);

    await tester.pumpWidget(_page(start: 'v2'));
    await tester.pumpAndSettle();

    expect(find.text('DVCR TV'), findsWidgets);
    expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
    expect(find.text('NOS CONTENUS'), findsOneWidget);
    expect(find.text('IL Y A 3 JOURS'), findsWidgets);
    expect(find.text('RÉSUMÉ : CSSA 3-1 ROMANS SC, LE MATCH EN VIDÉO'),
        findsOneWidget);
    expect(find.byTooltip('Fermer'), findsOneWidget);
    final playingRow = find.widgetWithText(
      HomeVideoRow,
      'Résumé : CSSA 3-1 Romans SC, le match en vidéo',
    );
    await tester.scrollUntilVisible(playingRow, 250,
        scrollable: _mainScrollable);
    expect(
      find.descendant(
        of: playingRow,
        matching: find.text('IL Y A 3 JOURS'),
      ),
      findsOneWidget,
    );
    await tester.drag(_mainScrollable, const Offset(0, 2000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voir plus…'));
    await tester.pumpAndSettle();
    expect(find.textContaining('le coach revient'), findsOneWidget);

    await tester.ensureVisible(find.text('RÉSUMÉS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RÉSUMÉS'));
    await tester.pumpAndSettle();
    expect(find.text('Interview — le coach après Sedan / Châlons'),
        findsNothing);
    await tester.tap(find.text('Résumé : Reims Sainte-Anne 1-2 CSSA'));
    await tester.pumpAndSettle();
    expect(find.text('RÉSUMÉ : REIMS SAINTE-ANNE 1-2 CSSA'), findsOneWidget);
    expect(find.text('Voir plus…'), findsOneWidget);
    final reimsRow =
        find.widgetWithText(HomeVideoRow, 'Résumé : Reims Sainte-Anne 1-2 CSSA');
    await tester.scrollUntilVisible(reimsRow, 250, scrollable: _mainScrollable);
    expect(
      find.descendant(of: reimsRow, matching: find.text('28/11/2026')),
      findsOneWidget,
    );

    await tester.drag(find.text('RÉSUMÉS'), const Offset(400, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Le débrief du week-end en tribune de presse'),
        findsOneWidget);
  });

  testWidgets('rail Shorts : épinglés / récents d’abord, ouvre le bon Short',
      (tester) async {
    _phone(tester);
    List<VideoModel>? opened;
    int? openedAt;
    await tester.pumpWidget(_page(
      onOpenShort: (_, list, i) {
        opened = list;
        openedAt = i;
      },
    ));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('SHORTS'), 400,
        scrollable: _mainScrollable);
    expect(find.text('SHORTS'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('12,8 k vues'), findsOneWidget);
    expect(find.text('0:24'), findsOneWidget);

    await tester.tap(find.text('Le but de la victoire vu de la tribune Est'));
    expect(opened?.map((v) => v.cleanId), ['s1', 's2', 's3', 's4', 's5']);
    expect(openedAt, 1);
  });

  testWidgets('onglet : pas de chevron, liste au-dessus de la barre flottante',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(_tabShell());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Fermer'), findsNothing);
    expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
    expect(find.text('NOS CONTENUS'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('SHORTS'), 500,
        scrollable: _mainScrollable);
    expect(find.text('SHORTS'), findsOneWidget);

    // Fin de liste : la dernière vidéo finit au-dessus de la barre flottante.
    await tester.scrollUntilVisible(
      find.text('DVCR FC - venez jouer avec nous'),
      400,
      scrollable: _mainScrollable,
    );
    final last =
        tester.getRect(find.text('DVCR FC - venez jouer avec nous'));
    expect(last.bottom, lessThan(_h - _safeBottom - 10 - 54));
  });

  testWidgets('aperçu PNG page vidéos', (tester) async {
    await tester.runAsync(loadMockupFonts);
    _phone(tester);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _page()));
    await tester.pumpAndSettle();
    await settleMockupImages(tester);
    await tester.pumpAndSettle();
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/accueil_v2/13_page_videos.png',
    );
  }, skip: !_enabled);

  testWidgets('aperçu PNG onglet DVCR TV + Shorts', (tester) async {
    await tester.runAsync(loadMockupFonts);
    _phone(tester);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _tabShell()));
    await tester.pumpAndSettle();
    await settleMockupImages(tester);
    await tester.pumpAndSettle();
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/accueil_v2/16_onglet_dvcr_tv_shorts.png',
    );
  }, skip: !_enabled);

  testWidgets('aperçu PNG lecteur DVCR TV', (tester) async {
    await tester.runAsync(loadMockupFonts);
    _phone(tester);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(_w, _h),
              devicePixelRatio: _dpr,
              padding: EdgeInsets.only(top: _safeTop, bottom: _safeBottom),
              viewPadding: EdgeInsets.only(top: _safeTop, bottom: _safeBottom),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _pageWidget(
                      embedded: true,
                      playerFacade: const _YoutubeChromePreview(),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: _safeBottom + 10,
                    child: glassNavReplica(selected: 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await settleMockupImages(tester);
    await tester.pumpAndSettle();
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/accueil_v2/dvcr_tv_player.png',
    );
  }, skip: !_enabled);
}

/// Chrome natif YouTube, figé, pour la maquette — pas le lecteur de l’app.
class _YoutubeChromePreview extends StatelessWidget {
  const _YoutubeChromePreview();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        Image.asset(
          'assets/images/IMG_0842.JPG',
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66000000), Color(0x00000000), Color(0xCC000000)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
        const Center(child: _YtPause()),
        Positioned(
          left: 10,
          right: 10,
          bottom: 8,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.pause_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    '0:42',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '6:12',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.closed_caption_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 10),
                  const Icon(Icons.settings_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  const YoutubeLogo(height: 14),
                  const SizedBox(width: 8),
                  const Icon(Icons.fullscreen_rounded,
                      color: Colors.white, size: 20),
                ],
              ),
              const SizedBox(height: 6),
              const _YtProgress(fraction: 0.11),
            ],
          ),
        ),
      ],
    );
  }
}

class _YtPause extends StatelessWidget {
  const _YtPause();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withAlpha(90),
      ),
      child: const Icon(Icons.pause_rounded, color: Colors.white, size: 34),
    );
  }
}

class _YtProgress extends StatelessWidget {
  final double fraction;

  const _YtProgress({required this.fraction});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0x66FFFFFF)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fraction,
            child: const ColoredBox(color: Color(0xFFFF0033)),
          ),
        ],
      ),
    );
  }
}
