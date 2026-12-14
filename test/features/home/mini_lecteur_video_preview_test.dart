// Mini-lecteur DVCR TV au-dessus de la barre flottante, sur l’Accueil.
//
//   flutter test test/features/home/mini_lecteur_video_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Le PNG (docs/mockups/accueil_v2/14_mini_lecteur_video.png) n’est écrit
// qu’avec le define ; il reprend 01_accueil_prochain_match.png en fond (lu,
// pas régénéré). Le test d’interaction tourne toujours.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_video_mini_player.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/widgets/dvcr_pip.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/fake_video_platform.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;
const _safeBottom = 34.0;
const _background = 'docs/mockups/accueil_v2/01_accueil_prochain_match.png';

class _SilentPodcast extends ChangeNotifier implements DvcrPodcastPort {
  @override
  bool get isActive => false;
  @override
  bool get isPlaying => false;
  @override
  Future<void> stop() async {}
}

final _video = VideoModel(
  id: 'doc_v1',
  title: 'Interview — le coach après Sedan / Châlons',
  youtubeId: 'v1',
  duration: '06:12',
  date: DateTime(2026, 12, 13),
  category: 'matchday',
);

DvcrVideoSession _session() => DvcrVideoSession(
      resolveStream: (id) async => Uri.parse('https://cdn.test/$id.mp4'),
      podcast: _SilentPodcast(),
      persistProgress: false,
    );

Future<void> _minimized(WidgetTester tester, DvcrVideoSession s) async {
  await tester.runAsync(() async {
    s.attachFull();
    await s.play(_video);
    await s.controller!.seekTo(const Duration(minutes: 1, seconds: 52));
    s.detachFull();
  });
}

/// Réplique de la barre flottante « liquid glass » (privée dans main.dart).
Widget _glassNav() {
  const tabs = [
    (Icons.home_rounded, 'ACCUEIL'),
    (Icons.live_tv_outlined, 'DVCR TV'),
    (Icons.emoji_events_outlined, 'CALENDRIER'),
    (Icons.article_outlined, 'ACTUS'),
    (Icons.stadium_outlined, 'PRONOS'),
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
                          color: i == 0
                              ? homeGreen.withAlpha(26)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(
                          tabs[i].$1,
                          size: 22,
                          color: i == 0 ? homeGreen : homeMutedText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tabs[i].$2,
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500,
                          letterSpacing: 0.4,
                          color: i == 0 ? homeGreen : homeMutedText,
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

/// Réplique du lecteur podcast de la coque (privé dans main.dart), mêmes
/// briques [DvcrPipDock] / [DvcrPipCard].
Widget _podcastPip() => DvcrPipDock(
      visible: true,
      child: DvcrPipCard(
        media: DvcrPipAudioMedia(
          artwork: Image.asset(
            'assets/images/IMG_0377.JPG',
            fit: BoxFit.cover,
            alignment: const Alignment(0.1, -0.3),
            cacheWidth: 480,
          ),
          kicker: 'PODCAST DVCR',
          title: 'Dudule Quiz spécial Noël + le mercato d’hiver du CSSA',
          kickerStyle: GoogleFonts.inter(
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: homeGold,
          ),
          titleStyle: GoogleFonts.barlowCondensed(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            height: 1.02,
            color: Colors.white,
          ),
        ),
        semanticLabel: 'Ouvrir le podcast',
        onTap: () {},
        progress: 0.22,
        actions: [
          DvcrPipAction(icon: Icons.close_rounded, label: 'Fermer', onTap: () {}),
          DvcrPipAction(icon: Icons.pause_rounded, label: 'Pause', onTap: () {}),
          DvcrPipAction(
            icon: Icons.forward_10_rounded,
            label: 'Avancer',
            onTap: () {},
          ),
        ],
      ),
    );

Widget _shell(
  DvcrVideoSession s, {
  ValueChanged<BuildContext>? onExpand,
  Widget? player,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: MediaQuery(
      data: const MediaQueryData(
        size: Size(_w, _h),
        devicePixelRatio: _dpr,
        padding: EdgeInsets.only(top: 47, bottom: _safeBottom),
      ),
      child: Material(
        color: const Color(0xFFF4F0E6),
        child: Stack(
          children: [
            if (File(_background).existsSync())
              Positioned.fill(
                child: Image.memory(
                  File(_background).readAsBytesSync(),
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topCenter,
                ),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: _safeBottom + 10,
              child: _glassNav(),
            ),
            player ??
                HomeVideoMiniPlayerHost(
                  session: s,
                  videoOverride: Image.asset(
                    'assets/images/IMG_0842.JPG',
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                  ),
                  onExpand: onExpand,
                ),
          ],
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(FakeVideoPlatform.install);

  testWidgets('mini-lecteur : visible réduit, agrandir, ✕', (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    final s = _session();
    var expanded = 0;
    await tester.pumpWidget(_shell(s, onExpand: (_) => expanded++));
    expect(find.byType(HomeVideoMiniPlayer), findsNothing);

    await _minimized(tester, s);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HomeVideoMiniPlayer), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

    await tester.tap(find.descendant(
      of: find.byType(HomeVideoMiniPlayer),
      matching: find.byType(Image),
    ));
    expect(expanded, 1);

    await tester.runAsync(() async {
      await s.toggleMute();
    });
    await tester.pump();
    expect(s.isMuted, isTrue);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

    await tester.runAsync(() async {
      await s.close();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HomeVideoMiniPlayer), findsNothing);
    expect(s.video, isNull);
  });

  testWidgets('aperçu PNG mini-lecteur podcast', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: _shell(_session(), player: _podcastPip()),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      for (final el in find.byType(Image).evaluate()) {
        await precacheImage((el.widget as Image).image, el)
            .timeout(const Duration(seconds: 10), onTimeout: () {});
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _dpr);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/mockups/accueil_v2/15_mini_lecteur_podcast.png');
      await file.writeAsBytes(data!.buffer.asUint8List());
      debugPrint('[preview] ${file.absolute.path} '
          '(${image.width}×${image.height})');
    });
  }, skip: !_enabled);

  testWidgets('aperçu PNG mini-lecteur vidéo', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    final s = _session();
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _shell(s)));
    await _minimized(tester, s);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      for (final el in find.byType(Image).evaluate()) {
        await precacheImage((el.widget as Image).image, el)
            .timeout(const Duration(seconds: 10), onTimeout: () {});
      }
    });
    await tester.pump();

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _dpr);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/mockups/accueil_v2/14_mini_lecteur_video.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
      debugPrint('[preview] ${file.absolute.path} '
          '(${image.width}×${image.height})');
      await s.close();
    });
  }, skip: !_enabled);
}
