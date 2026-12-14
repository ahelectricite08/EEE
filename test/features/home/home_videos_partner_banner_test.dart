// Encart partenaire DVCR TV : dans la liste, après la 2ᵉ vidéo de l’onglet.
// Masqué s’il y a 0 ou 1 vidéo (pas collé sous un Favoris vide).
import 'package:dvcr/features/home/presentation/screens/home_videos_page.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

final _now = DateTime(2026, 12, 14);

const _bannerKey = Key('partner-banner');

VideoModel _v(String id, String title, int daysAgo, String category) =>
    VideoModel(
      id: 'doc_$id',
      title: title,
      youtubeId: id,
      duration: '04:00',
      date: _now.subtract(Duration(days: daysAgo)),
      category: category,
    );

/// Alpha, Bravo, Charlie (résumés) + Delta (interview seule).
List<VideoModel> _videos() => [
      _v('a', 'Alpha', 1, 'resume'),
      _v('b', 'Bravo', 2, 'resume'),
      _v('c', 'Charlie', 3, 'resume'),
      _v('d', 'Delta', 4, 'interview'),
    ];

Widget _page({
  List<VideoModel>? videos,
  required Future<Set<String>> Function() favorites,
}) =>
    MaterialApp(
      home: HomeVideosPage(
        embedded: true,
        videos: videos ?? _videos(),
        shorts: const [],
        showFavorites: true,
        favoriteIdsLoader: favorites,
        imageBuilder: (_, __, ___) => const ColoredBox(color: Colors.green),
        enablePlayer: false,
        footer: const SizedBox(key: _bannerKey, height: 48),
        now: _now,
      ),
    );

final _scroll = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('après la 2e vidéo, et ça défile avec la liste', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_page(favorites: () async => {}));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Charlie'), 80,
        scrollable: _scroll);
    expect(find.text('EN LECTURE'), findsOneWidget);

    final bravo = tester.getRect(find.text('Bravo'));
    final banner = tester.getRect(find.byKey(_bannerKey));
    final charlie = tester.getRect(find.text('Charlie'));
    expect(banner.top, greaterThan(bravo.bottom - 1));
    expect(charlie.top, greaterThan(banner.bottom - 1));

    await tester.drag(_scroll, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_bannerKey)).top, lessThan(banner.top));
  });

  testWidgets('une seule vidéo : encart masqué', (tester) async {
    tall(tester);
    await tester.pumpWidget(_page(
      videos: [_v('a', 'Seul', 1, 'resume')],
      favorites: () async => {},
    ));
    await tester.pumpAndSettle();
    expect(find.text('Seul'), findsWidgets);
    expect(find.byKey(_bannerKey), findsNothing);
  });

  testWidgets('un favori : encart masqué', (tester) async {
    tall(tester);
    await tester.pumpWidget(_page(favorites: () async => {'doc_a'}));
    await tester.pumpAndSettle();
    expect(find.byKey(_bannerKey), findsOneWidget);

    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsWidgets);
    expect(find.text('Bravo'), findsNothing);
    expect(find.byKey(_bannerKey), findsNothing);
  });

  testWidgets('favoris vides : encart masqué', (tester) async {
    tall(tester);
    await tester.pumpWidget(_page(favorites: () async => {}));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucune vidéo en favori'), findsOneWidget);
    expect(find.byKey(_bannerKey), findsNothing);
  });
}
