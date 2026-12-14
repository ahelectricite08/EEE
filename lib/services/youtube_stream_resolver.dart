import 'dart:isolate';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Résolution YouTube hors thread UI (Shorts, DVCR TV, lecteur natif).
///
/// `YoutubeExplode` parse un gros manifeste : le faire sur l’isolate principal
/// fige l’écran à l’ouverture. Les exceptions non-sendables sont ramenées
/// en [Exception] simple pour traverser l’isolate.
Future<Uri> resolveYoutubeMuxedUrl(String youtubeId) {
  final id = youtubeId.trim();
  if (id.isEmpty) {
    return Future.error(ArgumentError.value(youtubeId, 'youtubeId'));
  }
  return Isolate.run(() => _resolveMuxedSync(id));
}

Future<Uri> _resolveMuxedSync(String id) async {
  final yt = YoutubeExplode();
  try {
    final manifest = await yt.videos.streamsClient.getManifest(id);
    if (manifest.muxed.isEmpty) {
      throw StateError('no muxed streams');
    }
    return manifest.muxed.sortByVideoQuality().last.url;
  } catch (e) {
    throw Exception(e.toString());
  } finally {
    yt.close();
  }
}

/// Description YouTube hors UI (page DVCR TV). Vide si échec.
Future<String> fetchYoutubeDescription(String youtubeId) {
  final id = youtubeId.trim();
  if (id.isEmpty) return Future.value('');
  return Isolate.run(() => _fetchDescriptionSync(id));
}

Future<String> _fetchDescriptionSync(String id) async {
  final yt = YoutubeExplode();
  try {
    final video = await yt.videos.get(id);
    return video.description.trim();
  } catch (_) {
    return '';
  } finally {
    yt.close();
  }
}
