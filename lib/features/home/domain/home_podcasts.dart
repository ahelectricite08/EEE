/// Page « Nos podcasts » — lignes d’épisodes, logique pure.
library;

import 'package:dvcr/services/podcast_controller.dart';

class HomePodcastRow {
  /// Index dans `PodcastController.episodes` (pour lancer la lecture).
  final int sourceIndex;
  final String title;
  final String tag;
  final String dateLabel;
  final String durationLabel;
  final String? thumbUrl;
  final bool isCurrent;
  final bool isPlaying;

  const HomePodcastRow({
    required this.sourceIndex,
    required this.title,
    required this.tag,
    required this.dateLabel,
    required this.durationLabel,
    required this.thumbUrl,
    required this.isCurrent,
    required this.isPlaying,
  });
}

/// Plus récents d’abord ; à date égale, l’ordre du flux est gardé.
List<HomePodcastRow> buildHomePodcastRows(
  List<PodcastEpisode> episodes, {
  int? currentIndex,
  bool isPlaying = false,
}) {
  final order = List<int>.generate(episodes.length, (i) => i)
    ..sort((a, b) {
      final byDate = episodes[b].pubDate.compareTo(episodes[a].pubDate);
      return byDate != 0 ? byDate : a.compareTo(b);
    });
  return [
    for (final i in order)
      HomePodcastRow(
        sourceIndex: i,
        title: episodes[i].title.trim(),
        tag: podcastEpisodeTag(episodes[i].title),
        dateLabel: formatPodcastDate(episodes[i].pubDate),
        durationLabel: formatPodcastDuration(episodes[i].duration),
        thumbUrl: podcastThumbUrl(episodes[i].imageUrl),
        isCurrent: i == currentIndex,
        isPlaying: i == currentIndex && isPlaying,
      ),
  ];
}

/// Rubrique lisible dans le titre, sinon « ÉPISODE ».
String podcastEpisodeTag(String title) {
  final t = title.toLowerCase();
  if (t.contains('quiz')) return 'DUDULE QUIZ';
  if (t.contains('débrief') || t.contains('debrief')) return 'DÉBRIEF';
  if (t.contains('chronique')) return 'CHRONIQUE';
  if (t.contains('interview') || t.contains('invité')) return 'INVITÉ';
  return 'ÉPISODE';
}

String formatPodcastDate(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// `itunes:duration` (« 01:04:12 », « 58:03 » ou secondes) → « 1 h 04 » /
/// « 58 min ». Vide si illisible.
String formatPodcastDuration(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';
  final parts = s.split(':').map(int.tryParse).toList();
  if (parts.any((p) => p == null)) return '';
  final n = parts.cast<int>();
  final int seconds = switch (n.length) {
    1 => n[0],
    2 => n[0] * 60 + n[1],
    3 => n[0] * 3600 + n[1] * 60 + n[2],
    _ => 0,
  };
  if (seconds <= 0) return '';
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '${minutes < 1 ? 1 : minutes} min';
  return '${minutes ~/ 60} h ${_two(minutes % 60)}';
}

/// SoundCloud sert la pochette en 3000 px : une vignette 300 px suffit.
String? podcastThumbUrl(String? url) {
  final u = url?.trim() ?? '';
  if (u.isEmpty) return null;
  return u.replaceFirst(RegExp(r'-t\d+x\d+\.'), '-t300x300.');
}

String _two(int v) => v.toString().padLeft(2, '0');
