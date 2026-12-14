import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Polices embarquées (google_fonts/) + Material Icons du SDK, pour des PNG
/// fidèles sans réseau.
Future<void> loadMockupFonts() async {
  Future<ByteData> bytes(String path) async {
    final b = await File(path).readAsBytes();
    return ByteData.view(Uint8List.fromList(b).buffer);
  }

  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(bytes(f));
    }
    await loader.load();
  }

  const inter = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];
  const barlow = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'];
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

/// Précharge polices et images affichées avant la capture.
Future<void> settleMockupImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 10), onTimeout: () {});
    }
  });
  await tester.pump();
}

Future<void> writeMockupPng(
  WidgetTester tester,
  GlobalKey key,
  String path, {
  double pixelRatio = 3,
}) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    debugPrint('[preview] ${file.absolute.path} '
        '(${image.width}×${image.height})');
  });
}

/// Réplique de la barre flottante « liquid glass » (privée dans main.dart).
Widget glassNavReplica({int selected = 0}) {
  const tabs = [
    (Icons.home_rounded, Icons.home_rounded, 'ACCUEIL'),
    (Icons.live_tv_outlined, Icons.live_tv_rounded, 'DVCR TV'),
    (Icons.emoji_events_outlined, Icons.emoji_events_rounded, 'CALENDRIER'),
    (Icons.article_outlined, Icons.article_rounded, 'ACTUS'),
    (Icons.stadium_outlined, Icons.stadium_rounded, 'PRONOS'),
  ];
  return Container(
    height: 54,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(36),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(32),
          blurRadius: 36,
          spreadRadius: -2,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 42, sigmaY: 42),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(color: const Color(0xFFF8F6F2).withAlpha(172)),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: Colors.white.withAlpha(220)),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: i == selected
                              ? homeGreen.withAlpha(26)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(
                          i == selected ? tabs[i].$2 : tabs[i].$1,
                          size: 22,
                          color: i == selected ? homeGreen : homeMutedText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tabs[i].$3,
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          fontWeight:
                              i == selected ? FontWeight.w800 : FontWeight.w500,
                          letterSpacing: 0.4,
                          color: i == selected ? homeGreen : homeMutedText,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
