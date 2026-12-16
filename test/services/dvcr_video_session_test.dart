import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/services/dvcr_youtube_embed.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_video_platform.dart';

class _FakePodcast extends ChangeNotifier implements DvcrPodcastPort {
  @override
  bool isActive = false;
  @override
  bool isPlaying = false;
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    isActive = false;
    isPlaying = false;
    notifyListeners();
  }

  void start() {
    isActive = true;
    isPlaying = true;
    notifyListeners();
  }
}

VideoModel _v(String id) => VideoModel(
      id: 'doc_$id',
      title: 'Vidéo $id',
      youtubeId: id,
      duration: '05:00',
      date: DateTime(2026, 12, 13),
      category: 'resume',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeVideoPlatform platform;
  late _FakePodcast podcast;
  late DvcrVideoSession session;
  var failResolve = false;

  setUp(() {
    platform = FakeVideoPlatform.install();
    podcast = _FakePodcast();
    failResolve = false;
    session = DvcrVideoSession(
      resolveStream: (id) async {
        if (failResolve) throw StateError('no stream');
        return Uri.parse('https://cdn.test/$id.mp4');
      },
      podcast: podcast,
      persistProgress: false,
    );
  });

  tearDown(() => session.close());

  test('page ouverte → lecture, mode plein écran', () async {
    session.attachFull();
    await session.play(_v('a'));
    expect(session.mode, DvcrVideoMode.full);
    expect(session.phase, DvcrVideoPhase.ready);
    expect(session.isPlaying, isTrue);
    expect(session.showMini, isFalse);
    expect(platform.created, hasLength(1));
  });

  test('réduire puis agrandir garde le même lecteur, sans recharger',
      () async {
    session.attachFull();
    await session.play(_v('a'));
    final ctrl = session.controller;

    session.detachFull();
    expect(session.mode, DvcrVideoMode.mini);
    expect(session.showMini, isTrue);
    expect(session.controller, same(ctrl));

    session.attachFull();
    await session.play(_v('a'));
    expect(session.mode, DvcrVideoMode.full);
    expect(session.controller, same(ctrl));
    expect(platform.created, hasLength(1));
    expect(platform.disposed, isEmpty);
  });

  test('changer de vidéo libère l’ancien lecteur', () async {
    session.attachFull();
    await session.play(_v('a'));
    await session.play(_v('b'));
    expect(session.video?.cleanId, 'b');
    expect(platform.created, hasLength(2));
    expect(platform.disposed, [platform.created.first]);
  });

  test('✕ ferme tout', () async {
    session.attachFull();
    await session.play(_v('a'));
    session.detachFull();
    await session.close();
    expect(session.video, isNull);
    expect(session.controller, isNull);
    expect(session.mode, DvcrVideoMode.none);
    expect(session.showMini, isFalse);
    expect(platform.disposed, hasLength(1));
  });

  test('fermer la page sans vidéo chargée : pas de mini-lecteur', () async {
    failResolve = true;
    session.attachFull();
    await session.play(_v('a'));
    expect(session.phase, DvcrVideoPhase.failed);
    session.detachFull();
    await Future<void>.delayed(Duration.zero);
    expect(session.mode, DvcrVideoMode.none);
    expect(session.video, isNull);
  });

  test('lancer la vidéo arrête le podcast (sans se fermer elle-même)',
      () async {
    podcast.start();
    session.attachFull();
    await session.play(_v('a'));
    expect(podcast.stops, 1);
    expect(session.phase, DvcrVideoPhase.ready);
    expect(session.video, isNotNull);
  });

  test('lancer le podcast ferme le mini-lecteur vidéo', () async {
    session.attachFull();
    await session.play(_v('a'));
    session.detachFull();
    expect(session.showMini, isTrue);

    podcast.start();
    await Future<void>.delayed(Duration.zero);
    expect(session.showMini, isFalse);
    expect(session.video, isNull);
    expect(platform.disposed, hasLength(1));
  });

  test('mini en pause : décodeur libéré, reprise à la même position',
      () async {
    session.attachFull();
    await session.play(_v('a'));
    await session.controller!.seekTo(const Duration(seconds: 42));
    session.detachFull();
    await session.togglePlay();
    expect(session.isPlaying, isFalse);

    await session.releaseNow();
    expect(session.phase, DvcrVideoPhase.released);
    expect(session.controller, isNull);
    expect(session.showMini, isTrue);
    expect(platform.disposed, hasLength(1));

    await session.togglePlay();
    expect(session.phase, DvcrVideoPhase.ready);
    expect(platform.created, hasLength(2));
    expect(platform.seeks[platform.created.last],
        const Duration(seconds: 42));
  });

  test('152 / 150 / 101 : lecture intégrée refusée', () {
    expect(dvcrYoutubeEmbedRefused(YoutubeError.sameAsNotEmbeddable), isTrue);
    expect(dvcrYoutubeEmbedRefused(YoutubeError.notEmbeddable), isTrue);
    expect(dvcrYoutubeEmbedRefused(YoutubeError.unknown), isTrue);
    expect(dvcrYoutubeEmbedRefused(YoutubeError.none), isFalse);
    expect(dvcrYoutubeEmbedRefused(YoutubeError.invalidParam), isFalse);
  });

  test('iframe : change de vidéo sans décodeur', () async {
    final embed = DvcrVideoSession(
      embedPlayback: true,
      podcast: podcast,
      persistProgress: false,
    );
    embed.attachFull();
    await embed.play(_v('a'));
    expect(embed.phase, DvcrVideoPhase.ready);
    expect(embed.controller, isNull);
    expect(embed.isPlaying, isTrue);
    expect(DvcrYoutubeEmbed.instance.videoId, 'a');
    expect(platform.created, isEmpty);

    await embed.play(_v('b'));
    expect(embed.video?.cleanId, 'b');
    expect(DvcrYoutubeEmbed.instance.videoId, 'b');
    expect(platform.created, isEmpty);

    embed.detachFull();
    expect(embed.showMini, isTrue);
    await embed.close();
    expect(embed.video, isNull);
    expect(DvcrYoutubeEmbed.instance.videoId, isNull);
  });

  test('iframe : quitter DVCR TV en lecture → mini sans couper', () async {
    final embed = DvcrVideoSession(
      embedPlayback: true,
      podcast: podcast,
      persistProgress: false,
    );
    embed.attachFull();
    await embed.play(_v('a'));
    expect(embed.isPlaying, isTrue);

    embed.detachFull();
    expect(embed.mode, DvcrVideoMode.mini);
    expect(embed.showMini, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(embed.isPlaying, isTrue);

    await embed.togglePlay();
    expect(embed.isPlaying, isFalse);
    embed.attachFull();
    embed.detachFull();
    await Future<void>.delayed(Duration.zero);
    expect(embed.isPlaying, isFalse);

    await embed.close();
  });
}
