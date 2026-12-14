// Lecteur Shorts : chrome flottant, pas de bandeau « SHORTS » ni de « 1 / n ».
//
//   flutter test test/features/home/home_shorts_viewer_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Le PNG docs/mockups/accueil_v2/shorts_viewer.png n’est écrit qu’avec le define.
import 'package:dvcr/features/home/domain/home_shorts.dart';
import 'package:dvcr/features/home/presentation/screens/home_shorts_viewer.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shorts_widgets.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/dvcr_mockup_kit.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

final _now = DateTime(2026, 12, 14, 18);

final _assets = <String, String>{
  's1': 'assets/images/IMG_0377.JPG',
  's2': 'assets/images/dvcrlive.JPG',
  's3': 'assets/images/thibaultetflo.jpg',
  's4': 'assets/images/stadeepernay.jpg',
  's5': 'assets/images/IMG_0842.JPG',
};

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
  return homeShortsFeed([
    s('s2', 'Le but de la victoire vu de la tribune Est', 2, '0:38', 4210),
    s('s1', 'Les ultras font chanter le Dugauguez', 1, '0:24', 12800),
    s('s3', 'Thibault et Flo : le pari perdu', 4, '0:51', 980),
    s('s4', 'Échauffement à Épernay', 6, '0:19', 2300),
    s('s5', 'Le coach en 30 secondes', 8, '0:30', 1540),
  ]);
}

Widget _poster(BuildContext _, VideoModel v, Size size) => HomeShelfAssetImage(
      _assets[v.cleanId] ?? 'assets/images/terrain.jpg',
      size: size,
    );

Widget _flatPoster(BuildContext _, VideoModel __, Size ___) =>
    const ColoredBox(color: Color(0xFF062921));

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(_w, _h) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  addTearDown(tester.view.reset);
}

Widget _viewer({
  HomeShortImageBuilder? image,
  double? previewProgress,
  bool enablePlayer = false,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: HomeShortsViewer(
      shorts: _shorts(),
      enablePlayer: enablePlayer,
      now: _now,
      previewProgress: previewProgress,
      imageBuilder: image ?? _flatPoster,
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('lecteur : pas de bandeau SHORTS ni de compteur, méta douce',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(_viewer());
    await tester.pumpAndSettle();

    expect(find.text('SHORTS'), findsNothing);
    expect(find.textContaining(' / '), findsNothing);
    expect(find.byType(HomeShortsGlyph), findsNothing);
    expect(find.text('Les ultras font chanter le Dugauguez'), findsOneWidget);
    expect(find.text('Hier · 12,8 k vues'), findsOneWidget);
    expect(find.bySemanticsLabel('Fermer les Shorts'), findsOneWidget);
    expect(find.bySemanticsLabel('Couper le son'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Couper le son'));
    await tester.pump();
    expect(find.bySemanticsLabel('Activer le son'), findsOneWidget);
  });

  testWidgets('glisser vers le haut change de Short, fermer revient',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HomeShortsViewer(
                  shorts: _shorts(),
                  enablePlayer: false,
                  now: _now,
                  imageBuilder: _flatPoster,
                ),
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    expect(find.text('Les ultras font chanter le Dugauguez'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1200);
    await tester.pumpAndSettle();
    expect(find.text('Le but de la victoire vu de la tribune Est'),
        findsOneWidget);
    expect(find.text('Il y a 2 jours · 4,2 k vues'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Fermer les Shorts'));
    await tester.pumpAndSettle();
    expect(find.text('ouvrir'), findsOneWidget);
    expect(find.text('Le but de la victoire vu de la tribune Est'),
        findsNothing);
  });

  testWidgets('aperçu PNG lecteur Shorts', (tester) async {
    await tester.runAsync(loadMockupFonts);
    _phone(tester);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _viewer(image: _poster, previewProgress: 0.38),
      ),
    );
    await tester.pumpAndSettle();
    await settleMockupImages(tester);
    await tester.pumpAndSettle();
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/accueil_v2/shorts_viewer.png',
    );
  }, skip: !_enabled);
}
