import 'dart:async';

import 'package:flutter/widgets.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Plateforme vidéo sans décodeur : chaque lecteur s’initialise tout de suite
/// (5 min, 640×360) et note créations / libérations / seeks.
class FakeVideoPlatform extends VideoPlayerPlatform {
  final _events = <int, StreamController<VideoEvent>>{};
  final created = <int>[];
  final disposed = <int>[];
  final seeks = <int, Duration>{};
  int _next = 1;

  static FakeVideoPlatform install() {
    final p = FakeVideoPlatform();
    VideoPlayerPlatform.instance = p;
    return p;
  }

  int _make() {
    final id = _next++;
    final sc = StreamController<VideoEvent>();
    _events[id] = sc;
    created.add(id);
    scheduleMicrotask(() => sc.add(VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 5),
          size: const Size(640, 360),
        )));
    return id;
  }

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async => _make();
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async =>
      _make();
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) async {
    disposed.add(playerId);
    await _events[playerId]?.close();
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {
    seeks[playerId] = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async =>
      seeks[playerId] ?? Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Widget buildView(int playerId) => const SizedBox.expand();
  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();
}
