// Aperçu PNG de la fiche match.
//
//   flutter test test/screens/matches/fiche_match_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/calendrier_v2/08_fiche_match.png.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/match_fiche_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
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
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadFonts();
  });

  testWidgets('08 fiche match', (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 47 * _dpr);
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: MatchFichePreview(
            now: DateTime.utc(2026, 12, 14, 11),
            match: MatchModel(
              id: 'r1_epernay',
              team1: 'Sedan Ardennes CS',
              team2: 'Epernay Champagne RC',
              // Dans la fenêtre prono/compo (J-3), pas à J-33.
              date: DateTime.utc(2026, 12, 17, 16, 30),
              competition: 'Régional 1',
              status: MatchStatus.upcoming,
              lieu: 'Stade Louis Dugauguez',
              ville: 'Sedan',
              youtubeUrl: 'https://www.youtube.com/watch?v=dvcrlive1',
              streamBroadcast: true,
            ),
          ),
        ),
      ),
    );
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

    expect(find.text('Faire mon prono'), findsOneWidget);
    expect(find.text('Faire ma compo'), findsOneWidget);
    expect(find.text('DANS 3j'), findsOneWidget);

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _dpr);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/mockups/calendrier_v2/08_fiche_match.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }, skip: !_enabled);
}
