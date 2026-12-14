/// Bas de l’Accueil — « Nos vidéos » + « L’univers DVCR » — logique pure.
library;

import 'package:dvcr/models/video_model.dart';

// ── Nos vidéos ──────────────────────────────────────────────────────────────

/// Petite étiquette posée sur la vignette (« RÉSUMÉ », « INTERVIEW »…).
///
/// Le titre prime sur la playlist : une interview rangée dans « Jour de
/// match » reste une interview. Sans indice fiable → « DVCR TV ».
String homeVideoTag({required String category, required String title}) {
  final t = _fold(title);
  bool has(List<String> words) => words.any(t.contains);

  if (has(const ['interview', 'itw ', 'itw:', 'itw -', 'reaction', 'reagit'])) {
    return 'INTERVIEW';
  }
  if (has(const ['resume', 'highlights', 'temps forts', 'les buts'])) {
    return 'RÉSUMÉ';
  }
  if (has(const ['coulisse', 'immersion', 'behind'])) return 'COULISSES';
  if (has(const ['emission', 'podcast', 'debrief', 'talk', 'plateau'])) {
    return 'ÉMISSION';
  }

  switch (_fold(category).trim()) {
    case 'resume':
    case 'resumes':
      return 'RÉSUMÉ';
    case 'podcast':
    case 'emission':
    case 'emissions':
      return 'ÉMISSION';
    case 'matchday':
    case 'jour de match':
      return 'JOUR DE MATCH';
    case 'interview':
      return 'INTERVIEW';
    case 'coulisses':
      return 'COULISSES';
    default:
      return 'DVCR TV';
  }
}

/// Vidéos du rail : sans Shorts ni masquées, dédoublonnées, épinglées puis
/// plus récentes d’abord.
List<VideoModel> homeShelfVideos(Iterable<VideoModel> pool, {int limit = 6}) {
  final seen = <String>{};
  final out = <VideoModel>[
    for (final v in pool)
      if (!v.hidden &&
          !v.isVisibleShort &&
          v.cleanId.trim().isNotEmpty &&
          seen.add(v.cleanId))
        v,
  ]..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.date.compareTo(a.date);
    });
  return out.length > limit ? out.sublist(0, limit) : out;
}

// ── L’univers DVCR ──────────────────────────────────────────────────────────

/// Tuiles de l’univers — uniquement des écrans / actions qui existent.
enum HomeUniversEntry { adhesion, podcast, reseaux, classement }

/// Ordre des tuiles. L’adhésion n’apparaît que pour un non-adhérent quand la
/// campagne (ou le soutien) est ouvert et que le mode App Store ne masque pas
/// la monétisation ; le podcast seulement si son rail est affiché.
List<HomeUniversEntry> buildHomeUnivers({
  required bool showAdhesion,
  required bool showPodcast,
}) =>
    [
      if (showAdhesion) HomeUniversEntry.adhesion,
      if (showPodcast) HomeUniversEntry.podcast,
      HomeUniversEntry.reseaux,
      HomeUniversEntry.classement,
    ];

String _fold(String s) {
  const from = 'àâäáãéèêëíìîïóòôöõúùûüçœ’';
  const to = 'aaaaaeeeeiiiiooooouuuuco\'';
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final r in lower.runes) {
    final c = String.fromCharCode(r);
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}
