// Onglet « DVCR TV » : lecteur plein quand l’onglet est visible, mini-lecteur
// quand il est caché, même lecteur au retour.
import 'dart:io';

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
      resolveStream: (id) async => Uri.parse('https://cdn.test/$id.mp4'),
      podcast: _SilentPodcast(),
      persistProgress: false,
    );
    HomeVideosTabRequests.pending.value = null;
  });

  Future<void> tearDownTab(WidgetTester tester) async {
    stderr.writeln('TEAR empty');
    await tester.pumpWidget(const SizedBox.shrink());
    stderr.writeln('TEAR pumped empty');
    await session.close();
    stderr.writeln('TEAR closed');
  }

  testWidgets('visible → plein ; caché → mini ; retour sans recharger',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);

    expect(session.mode, DvcrVideoMode.full);
    expect(session.video?.cleanId, 'v1');
    expect(session.phase, DvcrVideoPhase.ready);
    expect(session.showMini, isFalse);
    final ctrl = session.controller;

    visible.value = false;
    await _settle(tester);
    stderr.writeln('ONGLET hidden mode=${session.mode}');
    expect(session.mode, DvcrVideoMode.mini);
    stderr.writeln('ONGLET showMini=${session.showMini}');
    expect(session.showMini, isTrue);
    stderr.writeln('ONGLET playing=${session.isPlaying}');
    expect(session.isPlaying, isTrue);
    stderr.writeln('ONGLET same ctrl');
    expect(session.controller, same(ctrl));

    visible.value = true;
    stderr.writeln('ONGLET show again');
    await _settle(tester);
    stderr.writeln('ONGLET shown mode=${session.mode}');
    stderr.writeln('ONGLET expect full');
    expect(session.mode, DvcrVideoMode.full);
    stderr.writeln('ONGLET expect ctrl ${identical(session.controller, ctrl)}');
    expect(session.controller, same(ctrl));
    stderr.writeln('ONGLET created ${platform.created.length} disposed ${platform.disposed.length}');
    expect(platform.created, hasLength(1));
    expect(platform.disposed, isEmpty);
    stderr.writeln('ONGLET teardown');
    await tearDownTab(tester);
    stderr.writeln('ONGLET teardown done');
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
    expect(session.video?.cleanId, 'v1', reason: 'rien tant que caché');

    visible.value = true;
    await _settle(tester);
    expect(session.mode, DvcrVideoMode.full);
    expect(session.video?.cleanId, 'v3');
    expect(find.text('VIDÉO V3'), findsOneWidget);
    expect(HomeVideosTabRequests.pending.value, isNull);

    await tearDownTab(tester);
  });

  testWidgets('✕ du mini-lecteur puis retour : pas de relance automatique',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);
    visible.value = false;
    await _settle(tester);

    await session.close();
    await _settle(tester);
    visible.value = true;
    await _settle(tester);

    expect(session.video, isNull);
    expect(platform.created, hasLength(1));
    expect(find.text('VIDÉO V1'), findsOneWidget);

    await tearDownTab(tester);
  });

  testWidgets('demande avec l’onglet déjà visible : bascule tout de suite',
      (tester) async {
    final visible = ValueNotifier(true);
    await tester.pumpWidget(_tab(session, visible));
    await _settle(tester);

    HomeVideosTabRequests.request('v2');
    await _settle(tester);
    expect(session.video?.cleanId, 'v2');
    expect(session.mode, DvcrVideoMode.full);

    await tearDownTab(tester);
  });
}
