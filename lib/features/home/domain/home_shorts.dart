/// Shorts de la page « DVCR TV » — logique pure.
library;

import 'package:dvcr/models/video_model.dart';

/// Rail Shorts : Shorts visibles seulement, dédoublonnés par id YouTube,
/// épinglés d’abord puis plus récent d’abord.
List<VideoModel> homeShortsFeed(Iterable<VideoModel> pool) {
  final seen = <String>{};
  final out = [
    for (final v in pool)
      if (v.isVisibleShort &&
          v.cleanId.trim().isNotEmpty &&
          seen.add(v.cleanId))
        v,
  ];
  out.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return b.date.compareTo(a.date);
  });
  return out;
}

/// Index du Short touché dans [shorts] (0 si absent).
int homeShortIndex(List<VideoModel> shorts, String? videoId) {
  final id = videoId?.trim() ?? '';
  if (id.isEmpty) return 0;
  final i = shorts.indexWhere((v) => v.cleanId == id || v.id == id);
  return i < 0 ? 0 : i;
}

/// Méta du lecteur : « Hier · 2 k vues ». Casse douce, pas le kicker
/// capitales du catalogue. Sans vues connues, la date seule.
String homeShortOverlayMeta(DateTime date, DateTime now, int views) {
  final days = DateTime.utc(now.year, now.month, now.day)
      .difference(DateTime.utc(date.year, date.month, date.day))
      .inDays;
  final String when;
  if (days <= 0) {
    when = 'Aujourd’hui';
  } else if (days == 1) {
    when = 'Hier';
  } else if (days <= 6) {
    when = 'Il y a $days jours';
  } else {
    String two(int n) => n.toString().padLeft(2, '0');
    when = '${two(date.day)}/${two(date.month)}/${date.year}';
  }
  final v = homeShortViewsLabel(views);
  return v.isEmpty ? when : '$when · $v';
}

/// « 850 vues », « 1,2 k vues », « 3,4 M vues » ; vide si inconnu.
String homeShortViewsLabel(int views) {
  if (views <= 0) return '';
  if (views == 1) return '1 vue';
  if (views < 1000) return '$views vues';
  String compact(double n) {
    final s = n >= 100 ? n.round().toString() : n.toStringAsFixed(1);
    return s.endsWith('.0')
        ? s.substring(0, s.length - 2)
        : s.replaceAll('.', ',');
  }

  if (views < 1000000) return '${compact(views / 1000)} k vues';
  return '${compact(views / 1000000)} M vues';
}

/// Durée affichable d’un Short (« 0:42 »), vide si inconnue ou nulle.
String homeShortDurationLabel(VideoModel v) {
  final d = v.duration.trim();
  if (d.isNotEmpty && d != '0:00' && d != '00:00') return d;
  final s = v.durationSeconds;
  if (s <= 0) return '';
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
