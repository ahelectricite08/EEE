import 'dart:async';

import 'package:chewie/chewie.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';
import '../app/dvcr_orientation.dart';
import '../models/media_resume.dart';
import '../models/video_model.dart';
import 'android_runtime_profile.dart';
import 'dvcr_youtube_embed.dart';
import 'media_resume_store.dart';
import 'podcast_controller.dart';
import 'youtube_stream_resolver.dart';

/// Où la vidéo DVCR TV est affichée : nulle part, page « DVCR TV », ou
/// mini-lecteur flottant au-dessus de la barre de navigation.
enum DvcrVideoMode { none, full, mini }

enum DvcrVideoPhase { idle, loading, ready, failed, released }

/// Podcast vu par la vidéo : un seul lecteur à la fois.
abstract class DvcrPodcastPort implements Listenable {
  bool get isActive;
  bool get isPlaying;
  Future<void> stop();
}

class _PodcastControllerPort implements DvcrPodcastPort {
  PodcastController get _c => PodcastController.instance;

  @override
  bool get isActive => _c.currentEpisode != null || _c.isLiveRadioMode;
  @override
  bool get isPlaying => _c.isPlaying;
  @override
  Future<void> stop() async {
    if (_c.isLiveRadioMode) {
      await _c.stopLiveRadio();
    } else if (_c.currentEpisode != null) {
      await _c.dismiss();
    }
  }

  @override
  void addListener(VoidCallback listener) => _c.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => _c.removeListener(listener);
}

/// Lecture vidéo DVCR TV unique pour toute l’app. Le même
/// [VideoPlayerController] passe de la page au mini-lecteur sans recharger.
class DvcrVideoSession extends ChangeNotifier with WidgetsBindingObserver {
  /// L’app lit via l’iframe YouTube. Les tests injectent une session muxée.
  static final DvcrVideoSession instance =
      DvcrVideoSession(embedPlayback: true);

  DvcrVideoSession({
    Future<Uri> Function(String youtubeId)? resolveStream,
    DvcrPodcastPort? podcast,
    Duration? releaseAfter,
    bool persistProgress = true,
    this.embedPlayback = false,
  })  : _resolveStream = resolveStream ?? resolveYoutubeMuxed,
        _podcast = podcast ?? _PodcastControllerPort(),
        _persistEnabled = persistProgress,
        releaseAfter = releaseAfter ??
            (AndroidRuntimeProfile.lowRam
                ? const Duration(minutes: 3)
                : const Duration(minutes: 10));

  final Future<Uri> Function(String youtubeId) _resolveStream;
  final DvcrPodcastPort _podcast;
  final bool _persistEnabled;

  /// Iframe YouTube officielle, sans flux muxé ni chrome Chewie.
  /// Faux dans les tests qui injectent un [VideoPlayerController].
  final bool embedPlayback;

  /// Mini-lecteur en pause depuis ce délai : le décodeur est libéré, la
  /// position gardée.
  final Duration releaseAfter;

  bool _embedPlaying = false;
  bool _embedMuted = false;

  VideoModel? _video;
  VideoPlayerController? _controller;
  ChewieController? _chewie;
  DvcrVideoPhase _phase = DvcrVideoPhase.idle;
  DvcrVideoMode _mode = DvcrVideoMode.none;
  Duration _resumeAt = Duration.zero;
  int _loadToken = 0;
  int _lastSavedSecond = -1;
  bool _podcastWasPlaying = false;
  bool _listening = false;
  bool _wasPlaying = false;
  /// Intention utilisateur : continuer après handoff page → mini (YouTube /
  /// TickerMode coupent souvent le décodeur sans tap pause).
  bool _wantsPlaying = false;
  Timer? _releaseTimer;

  VideoModel? get video => _video;
  VideoPlayerController? get controller => _controller;
  ChewieController? get chewie => _chewie;
  DvcrVideoPhase get phase => _phase;
  DvcrVideoMode get mode => _mode;
  bool get isActive => _video != null;
  bool get isPlaying =>
      embedPlayback ? _embedPlaying : (_controller?.value.isPlaying ?? false);
  bool get showMini => _mode == DvcrVideoMode.mini && _video != null;
  bool isCurrent(VideoModel v) => _video?.cleanId == v.cleanId;

  // ── Page ──────────────────────────────────────────────────────────────────

  /// La page « DVCR TV » s’ouvre : le mini-lecteur s’efface.
  void attachFull() {
    _setMode(DvcrVideoMode.full);
  }

  /// La page se ferme : la lecture continue en mini-lecteur ; sans vidéo
  /// chargée (échec, rien lancé), on arrête.
  void detachFull() {
    if (_mode != DvcrVideoMode.full) return;
    final keep = _phase == DvcrVideoPhase.ready ||
        _phase == DvcrVideoPhase.loading ||
        _phase == DvcrVideoPhase.released;
    if (!keep) {
      unawaited(close());
      return;
    }
    _setMode(DvcrVideoMode.mini);
    if (_wantsPlaying) _scheduleResumeAfterHandoff();
  }

  /// Lance [v] (ou reprend si c’est déjà elle). Arrête le podcast.
  Future<void> play(VideoModel v) async {
    _wantsPlaying = true;
    if (embedPlayback) {
      await _playEmbed(v);
      return;
    }
    if (isCurrent(v)) {
      if (_phase == DvcrVideoPhase.ready) {
        await _stopPodcast();
        await _controller?.play();
        return;
      }
      if (_phase == DvcrVideoPhase.loading) return;
    } else {
      await _teardown(persist: true);
      _video = v;
      _resumeAt = Duration.zero;
    }
    await _load(v);
  }

  Future<void> togglePlay() async {
    if (embedPlayback) {
      if (_video == null) return;
      if (_embedPlaying) {
        _wantsPlaying = false;
        await DvcrYoutubeEmbed.instance.pause();
        _embedPlaying = false;
      } else {
        _wantsPlaying = true;
        await _stopPodcast();
        await DvcrYoutubeEmbed.instance.resume();
        _embedPlaying = true;
      }
      notifyListeners();
      return;
    }
    final v = _video;
    if (v == null) return;
    if (_phase == DvcrVideoPhase.released || _phase == DvcrVideoPhase.failed) {
      _wantsPlaying = true;
      await _load(v);
      return;
    }
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      _wantsPlaying = false;
      await c.pause();
    } else {
      _wantsPlaying = true;
      await _stopPodcast();
      await c.play();
    }
  }

  Future<void> pause() async {
    if (embedPlayback) {
      await DvcrYoutubeEmbed.instance.pause();
      if (_embedPlaying) {
        _embedPlaying = false;
        notifyListeners();
      }
      return;
    }
    await _controller?.pause();
  }

  /// Un autre lecteur (Shorts) prend la main : pause en gardant la position ;
  /// une vidéo encore en chargement est abandonnée (elle démarrerait par-dessus).
  Future<void> yieldToOtherPlayer() async {
    _wantsPlaying = false;
    if (embedPlayback) {
      await pause();
      return;
    }
    if (_phase == DvcrVideoPhase.loading) {
      await close();
      return;
    }
    await pause();
  }

  bool get isMuted =>
      embedPlayback ? _embedMuted : ((_controller?.value.volume ?? 1) == 0);

  Future<void> toggleMute() async {
    if (embedPlayback) {
      _embedMuted = !_embedMuted;
      await DvcrYoutubeEmbed.instance.setMuted(_embedMuted);
      notifyListeners();
      return;
    }
    final c = _controller;
    if (c == null) return;
    await c.setVolume(isMuted ? 1 : 0);
    notifyListeners();
  }

  /// Coupe [v] si c’est encore la vidéo en cours. Le mode (page ou mini)
  /// ne change pas : la page peut montrer une autre miniature.
  Future<void> releaseIfCurrent(VideoModel v) async {
    if (!isCurrent(v)) return;
    if (embedPlayback) DvcrYoutubeEmbed.instance.clear();
    _embedPlaying = false;
    _embedMuted = false;
    _wantsPlaying = false;
    await _teardown(persist: true);
    if (!isCurrent(v)) return;
    _video = null;
    _resumeAt = Duration.zero;
    _phase = DvcrVideoPhase.idle;
    notifyListeners();
  }

  /// Croix du mini-lecteur : tout est libéré.
  Future<void> close() async {
    if (embedPlayback) DvcrYoutubeEmbed.instance.clear();
    _embedPlaying = false;
    _embedMuted = false;
    _wantsPlaying = false;
    await _teardown(persist: true);
    _video = null;
    _resumeAt = Duration.zero;
    _phase = DvcrVideoPhase.idle;
    _mode = DvcrVideoMode.none;
    _unlisten();
    notifyListeners();
  }

  void _scheduleResumeAfterHandoff() {
    void go() => unawaited(_resumeAfterSurfaceHandoff());
    scheduleMicrotask(go);
    WidgetsBinding.instance.addPostFrameCallback((_) => go());
  }

  /// YouTube / TickerMode coupent souvent au reparent page → mini : on relance
  /// si l’utilisateur n’a pas mis pause.
  Future<void> _resumeAfterSurfaceHandoff() async {
    if (_mode != DvcrVideoMode.mini || !_wantsPlaying || _video == null) return;
    if (embedPlayback) {
      await DvcrYoutubeEmbed.instance.resume();
      if (_mode != DvcrVideoMode.mini || !_wantsPlaying) return;
      if (!_embedPlaying) {
        _embedPlaying = true;
        notifyListeners();
      }
      return;
    }
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) return;
    await _stopPodcast();
    await c.play();
  }

  // ── Chargement ────────────────────────────────────────────────────────────

  /// Iframe : pas de décodeur. Le widget YouTube charge [v].
  Future<void> _playEmbed(VideoModel v) async {
    if (!isCurrent(v)) {
      _video = v;
      _resumeAt = Duration.zero;
    }
    _listen();
    await _stopPodcast();
    _phase = DvcrVideoPhase.ready;
    _embedPlaying = true;
    // play() n’est appelé qu’au tap : là, la lecture démarre.
    DvcrYoutubeEmbed.instance.load(v.cleanId, autoPlay: true);
    notifyListeners();
  }

  Future<void> _load(VideoModel v) async {
    final token = ++_loadToken;
    _listen();
    await _stopPodcast();
    _phase = DvcrVideoPhase.loading;
    notifyListeners();
    VideoPlayerController? c;
    try {
      if (_persistEnabled) await MediaResumeStore.instance.ensureLoaded();
      final uri = await _resolveStream(v.cleanId);
      if (token != _loadToken) return;
      c = VideoPlayerController.networkUrl(uri);
      await c.initialize();
      if (token != _loadToken) {
        await c.dispose();
        return;
      }
      final duration = c.value.duration;
      var start = _resumeAt;
      if (start <= Duration.zero &&
          _persistEnabled &&
          MediaResumeRules.eligibleDuration(
            durationMs: duration.inMilliseconds,
          )) {
        start = MediaResumeStore.instance.positionForVideo(v.cleanId);
      }
      if (start > const Duration(seconds: 15) &&
          (duration <= Duration.zero ||
              start < duration - const Duration(seconds: 12))) {
        await c.seekTo(start);
      }
      c.addListener(_onTick);
      _controller = c;
      _chewie = _buildChewie(c);
      _phase = DvcrVideoPhase.ready;
      _lastSavedSecond = -1;
      notifyListeners();
      await c.play();
    } catch (_) {
      if (c != null && _controller != c) unawaited(c.dispose());
      if (token != _loadToken) return;
      _phase = DvcrVideoPhase.failed;
      notifyListeners();
    }
  }

  ChewieController _buildChewie(VideoPlayerController c) => ChewieController(
        videoPlayerController: c,
        autoPlay: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        placeholder: const ColoredBox(color: Color(0xFF000000)),
        materialProgressColors: ChewieProgressColors(
          playedColor: const Color(0xFFC8A436),
          handleColor: const Color(0xFFC8A436),
          bufferedColor: const Color(0x3DFFFFFF),
          backgroundColor: const Color(0x1FFFFFFF),
        ),
        deviceOrientationsOnEnterFullScreen: kUprightPortraitOrientations,
        deviceOrientationsAfterFullScreen: kUprightPortraitOrientations,
      );

  /// Flux muxé YouTube (audio + vidéo) le plus net — partagé avec le
  /// lecteur Shorts. Tourne hors thread UI ([Isolate.run]).
  static Future<Uri> resolveYoutubeMuxed(String id) =>
      resolveYoutubeMuxedUrl(id);

  /// Libère le lecteur courant ; la vidéo reste sélectionnée.
  Future<void> _teardown({required bool persist}) async {
    _loadToken++;
    _releaseTimer?.cancel();
    _releaseTimer = null;
    final c = _controller;
    final chewie = _chewie;
    _controller = null;
    _chewie = null;
    if (c != null) {
      c.removeListener(_onTick);
      if (c.value.isInitialized) {
        _resumeAt = c.value.position;
        if (persist) await _persist(c, force: true);
      }
      chewie?.dispose();
      await c.dispose();
    }
  }

  void _onTick() {
    final c = _controller;
    final v = _video;
    if (c == null || v == null || !c.value.isInitialized) return;
    final playing = c.value.isPlaying;
    if (playing != _wasPlaying) {
      _wasPlaying = playing;
      if (playing) unawaited(_stopPodcast());
      _armRelease();
      notifyListeners();
    }
    final pos = c.value.position;
    final dur = c.value.duration;
    if (dur > Duration.zero && pos >= dur - const Duration(seconds: 1)) {
      if (_persistEnabled) {
        unawaited(MediaResumeStore.instance.removeVideo(v.cleanId));
      }
      return;
    }
    unawaited(_persist(c));
  }

  Future<void> _persist(VideoPlayerController c, {bool force = false}) async {
    final v = _video;
    if (!_persistEnabled || v == null || !c.value.isInitialized) return;
    final pos = c.value.position;
    if (!force && (pos.inSeconds - _lastSavedSecond).abs() < 5) return;
    _lastSavedSecond = pos.inSeconds;
    await MediaResumeStore.instance.upsertVideo(
      youtubeId: v.cleanId,
      title: v.title,
      position: pos,
      duration: c.value.duration,
      video: v,
    );
  }

  // ── Mode / libération du décodeur ─────────────────────────────────────────

  void _setMode(DvcrVideoMode m) {
    if (_mode == m) return;
    _mode = m;
    _armRelease();
    notifyListeners();
  }

  void _armRelease() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    if (_mode != DvcrVideoMode.mini || _phase != DvcrVideoPhase.ready) return;
    if (isPlaying) return;
    _releaseTimer = Timer(releaseAfter, () => unawaited(_release()));
  }

  Future<void> _release() async {
    if (_mode != DvcrVideoMode.mini || isPlaying || _video == null) return;
    await _teardown(persist: true);
    _phase = DvcrVideoPhase.released;
    notifyListeners();
  }

  @visibleForTesting
  Future<void> releaseNow() => _release();

  // ── Podcast / cycle de vie ────────────────────────────────────────────────

  Future<void> _stopPodcast() async {
    if (!_podcast.isActive) return;
    try {
      await _podcast.stop();
    } catch (_) {}
    _podcastWasPlaying = _podcast.isPlaying;
  }

  void _onPodcast() {
    final playing = _podcast.isPlaying;
    final started = playing && !_podcastWasPlaying;
    _podcastWasPlaying = playing;
    if (started && _video != null) unawaited(close());
  }

  void _listen() {
    if (_listening) return;
    _listening = true;
    _podcastWasPlaying = _podcast.isPlaying;
    _podcast.addListener(_onPodcast);
    WidgetsBinding.instance.addObserver(this);
  }

  void _unlisten() {
    if (!_listening) return;
    _listening = false;
    _podcast.removeListener(_onPodcast);
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (embedPlayback) {
        unawaited(pause());
        return;
      }
      final c = _controller;
      if (c == null) return;
      unawaited(c.pause());
      unawaited(_persist(c, force: true));
    }
  }
}
