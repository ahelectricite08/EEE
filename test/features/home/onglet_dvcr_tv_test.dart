// Onglet « DVCR TV » : lecteur plein quand l’onglet est visible, mini-lecteur
// quand il est caché, même lecteur au retour.
import 'package:dvcr/features/home/presentation/screens/home_videos_page.dart';
import 'package:flutter/foundation.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/fake_video_platform.dart';

class _SilentPodcast extends ChangeNotifier implements DvcrPodcastPort {
  @override
  bool get isActive => false;
  @override
  bool get isPlaying => false;
  @override
  Future<void> stop() async {}
}

final _now = DateTime(2026, 12, 14, 0, 16);

List<VideoModel> _videos() => [
      for (final (i, id) in ['v1', 'v2', 'v3'].indexed)
        VideoModel(
          id: 'doc_$id',
          title: 'Vidéo $id',
          youtubeId: id,
          duration: '05:00',
          date: _now.subtract(Duration(days: i + 1)),
          category: 'resume',
        ),
    ];

/// [LazyTabStack] réduit à l’essentiel : TickerMode coupé quand caché.
Widget _tab(DvcrVideoSession s, ValueListenable<bool> visible) => MaterialApp(
      home: ValueListenableBuilder<bool>(
        valueListenable: visible,
        builder: (_, on, child) => Offstage(
          offstage: !on,
          child: TickerMode(enabled: on, child: child!),
        ),
        child: HomeVideosPage(
          embedded: true,
          videos: _videos(),
          shorts: const [],
          showFavorites: false,
          imageBuilder: (_, __, ___) => const ColoredBox(color: Colors.green),
          session: s,
          now: _now,
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  late FakeVideoPlatform platform;
  late DvcrVideoSession session;

  setUp(() {
    platform = FakeVideoPlatform.install();
    session = DvcrVideoSession(
      embedPlayback: true,
      resolveStream: (id) async => Uri.parse('https://cdn.test/$id.mp4'),
      podcast: _SilentPodcast(),
      persistProgress: false,
    );
    HomeVideosTabRequests.pending.value = null;
  });

  Future<void> tearDownTab(
    WidgetTester tester,
    ValueNotifier<bool> visible,
  ) async {
    if (visible.value) {
      visible.value = false;
      await _settle(tester);
    }
    await session.close();
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('visible → plein ; caché → mini ; retour sans recharger',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);

    expect(session.mode, DvcrVideoMode.full);
    expect(session.video, isNull);
    expect(session.phase, DvcrVideoPhase.idle);
    expect(session.showMini, isFalse);
    expect(platform.created, isEmpty);

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await _settle(tester);
    expect(session.video?.cleanId, 'v1');
    expect(session.phase, DvcrVideoPhase.ready);
    expect(session.controller, isNull);
    expect(platform.created, isEmpty);

    visible.value = false;
    await _settle(tester);
    expect(session.mode, DvcrVideoMode.mini);
    expect(session.showMini, isTrue);
    expect(session.isPlaying, isTrue);

    visible.value = true;
    await _settle(tester);
    expect(session.mode, DvcrVideoMode.full);
    expect(session.video?.cleanId, 'v1');
    expect(platform.created, isEmpty);

    await tearDownTab(tester, visible);
  });

  testWidgets('demande « Nos vidéos » pendant que l’onglet est caché',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);
    visible.value = false;
    await _settle(tester);

    HomeVideosTabRequests.request('v3');
    await _settle(tester);
    expect(session.video, isNull, reason: 'rien tant que caché');

    visible.value = true;
    await _settle(tester);
    expect(session.mode, DvcrVideoMode.full);
    expect(session.video, isNull);
    expect(find.text('VIDÉO V3'), findsOneWidget);
    expect(HomeVideosTabRequests.pending.value, isNull);

    await tearDownTab(tester, visible);
  });

  testWidgets('✕ du mini-lecteur puis retour : pas de relance automatique',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await _settle(tester);
    visible.value = false;
    await _settle(tester);

    await session.close();
    await _settle(tester);
    visible.value = true;
    await _settle(tester);

    expect(session.video, isNull);
    expect(platform.created, isEmpty);
    expect(find.text('VIDÉO V1'), findsOneWidget);

    await tearDownTab(tester, visible);
  });

  testWidgets('demande avec l’onglet déjà visible : bascule tout de suite',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);

    HomeVideosTabRequests.request('v2');
    await _settle(tester);
    expect(session.video, isNull);
    expect(find.text('VIDÉO V2'), findsOneWidget);
    expect(session.mode, DvcrVideoMode.full);

    await tearDownTab(tester, visible);
  });
}
