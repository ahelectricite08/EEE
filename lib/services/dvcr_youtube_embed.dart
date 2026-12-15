import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'dvcr_youtube_runtime.dart';

/// 101 / 150 : le propriétaire interdit l’intégration.
/// 152 / 153 arrivent souvent en [YoutubeError.unknown] : WebView refusée
/// ou même interdiction, déguisée.
bool dvcrYoutubeEmbedRefused(YoutubeError error) {
  switch (error) {
    case YoutubeError.notEmbeddable:
    case YoutubeError.sameAsNotEmbeddable:
    case YoutubeError.unknown:
      return true;
    case YoutubeError.none:
    case YoutubeError.invalidParam:
    case YoutubeError.html5Error:
    case YoutubeError.videoNotFound:
    case YoutubeError.cannotFindVideo:
      return false;
  }
}

/// Chrome mobile, sans le jeton `wv` que YouTube bloque (erreur 152).
const dvcrYoutubeWebViewUserAgent =
    'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/121.0.6167.101 Mobile Safari/537.36';

/// Ouvre la vidéo dans l’app YouTube, ou le navigateur.
Future<void> openDvcrYoutubeWatch(String videoId) async {
  final id = videoId.trim();
  if (id.isEmpty) return;
  final uri = Uri.parse('https://www.youtube.com/watch?v=$id');
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Lecteur YouTube unique (iframe officielle, contrôles natifs).
/// La même instance passe de la page DVCR TV au mini-lecteur.
class DvcrYoutubeEmbed extends ChangeNotifier {
  static final DvcrYoutubeEmbed instance = DvcrYoutubeEmbed();

  final GlobalKey playerKey = GlobalKey(debugLabel: 'dvcrYoutube');

  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _errors;
  String? _videoId;
  bool _refused = false;

  YoutubePlayerController? get controller => _controller;
  String? get videoId => _videoId;
  bool get hasPlayer => _controller != null;

  /// YouTube a refusé l’iframe (152, 150, 101…).
  bool get embedRefused => _refused;

  /// Domaine nocookie = origine, referrer et hôte du lecteur.
  /// `www.youtube.com` en baseUrl d’un HTML local déclenche souvent le 152-4.
  static final YoutubePlayerParams params = YoutubePlayerParams(
    showControls: true,
    showFullscreenButton: true,
    enableCaption: true,
    captionLanguage: 'fr',
    interfaceLanguage: 'fr',
    playsInline: true,
    strictRelatedVideos: true,
    showVideoAnnotations: false,
    origin: 'https://www.youtube-nocookie.com',
    userAgent: kIsWeb || defaultTargetPlatform != TargetPlatform.android
        ? null
        : dvcrYoutubeWebViewUserAgent,
  );

  /// Charge [videoId] dans le lecteur déjà ouvert, ou le prépare.
  /// Sous `flutter test`, mémorise l’id sans créer de WebView.
  void load(String videoId, {bool autoPlay = false}) {
    final id = videoId.trim();
    if (id.isEmpty) return;
    if (!dvcrUseYoutubeIframe) {
      if (_videoId == id) return;
      _videoId = id;
      _refused = false;
      notifyListeners();
      return;
    }
    _refused = false;
    final existing = _controller;
    if (existing == null) {
      _videoId = id;
      final created = YoutubePlayerController.fromVideoId(
        videoId: id,
        autoPlay: autoPlay,
        params: params,
      );
      _controller = created;
      _watch(created);
      notifyListeners();
      return;
    }
    if (_videoId == id) {
      if (autoPlay) unawaited(existing.playVideo());
      return;
    }
    _videoId = id;
    notifyListeners();
    unawaited(
      autoPlay
          ? existing.loadVideoById(videoId: id)
          : existing.cueVideoById(videoId: id),
    );
  }

  Future<void> resume() async {
    final c = _controller;
    if (c == null) return;
    await c.playVideo();
  }

  Future<void> pause() async {
    final c = _controller;
    if (c == null) return;
    await c.pauseVideo();
  }

  Future<void> setMuted(bool muted) async {
    final c = _controller;
    if (c == null) return;
    if (muted) {
      await c.mute();
    } else {
      await c.unMute();
    }
  }

  void _watch(YoutubePlayerController controller) {
    unawaited(_errors?.cancel());
    _errors = controller.stream.listen((value) {
      final refused = dvcrYoutubeEmbedRefused(value.error);
      if (refused == _refused) return;
      _refused = refused;
      notifyListeners();
    });
  }

  void clear() {
    unawaited(_errors?.cancel());
    _errors = null;
    final c = _controller;
    _controller = null;
    _videoId = null;
    _refused = false;
    if (c != null) unawaited(c.close());
    notifyListeners();
  }
}
