/// Page « DVCR TV » ouverte depuis « Nos vidéos » — logique pure.
library;

import 'package:dvcr/models/video_model.dart';

import 'home_shelf.dart';

/// Onglet de la page : tout, favoris, ou une famille de [homeVideoTag].
class HomeVideoTab {
  static const allId = 'all';
  static const favoritesId = 'favorites';

  final String id;
  final String label;

  const HomeVideoTab(this.id, this.label);

  bool get isAll => id == allId;
  bool get isFavorites => id == favoritesId;

  @override
  bool operator ==(Object other) =>
      other is HomeVideoTab && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);

  @override
  String toString() => 'HomeVideoTab($id)';
}

/// Familles dans l’ordre des onglets — id = étiquette de [homeVideoTag].
const _tagTabs = [
  ('RÉSUMÉ', 'RÉSUMÉS'),
  ('JOUR DE MATCH', 'JOUR DE MATCH'),
  ('INTERVIEW', 'INTERVIEWS'),
  ('ÉMISSION', 'ÉMISSIONS'),
  ('DVCR FC', 'DVCR FC'),
  ('COULISSES', 'COULISSES'),
];

/// Famille d’onglet : l’émission « DVCR FC » prime, sinon [homeVideoTag].
String homeVideoFamily(VideoModel v) {
  if (v.title.toLowerCase().contains('dvcr fc')) return 'DVCR FC';
  return homeVideoTag(category: v.category, title: v.title);
}

/// Catalogue de la page : sans Shorts ni masquées, dédoublonné, plus récent
/// d’abord (la « dernière » vidéo est donc la première).
List<VideoModel> homeVideoCatalog(Iterable<VideoModel> pool) {
  final seen = <String>{};
  return [
    for (final v in pool)
      if (!v.hidden &&
          !v.isVisibleShort &&
          v.cleanId.trim().isNotEmpty &&
          seen.add(v.cleanId))
        v,
  ]..sort((a, b) => b.date.compareTo(a.date));
}

/// « DVCR TV », « Favoris » (connecté), puis les familles non vides.
List<HomeVideoTab> homeVideoTabs(
  List<VideoModel> catalog, {
  required bool showFavorites,
}) {
  final present = {
    for (final v in catalog) homeVideoFamily(v),
  };
  return [
    const HomeVideoTab(HomeVideoTab.allId, 'DVCR TV'),
    if (showFavorites) const HomeVideoTab(HomeVideoTab.favoritesId, 'Favoris'),
    for (final (tag, label) in _tagTabs)
      if (present.contains(tag)) HomeVideoTab(tag, label),
  ];
}

/// Vidéos d’un onglet, ordre du catalogue conservé. Un favori correspond par
/// id Firestore ou par id YouTube.
List<VideoModel> homeVideosForTab(
  List<VideoModel> catalog,
  HomeVideoTab tab, {
  Set<String> favoriteIds = const {},
}) {
  if (tab.isAll) return catalog;
  if (tab.isFavorites) {
    return [
      for (final v in catalog)
        if (favoriteIds.contains(v.id) || favoriteIds.contains(v.cleanId)) v,
    ];
  }
  return [
    for (final v in catalog)
      if (homeVideoFamily(v) == tab.id) v,
  ];
}

/// Index de départ : la vidéo touchée, sinon la plus récente.
int homeVideoStartIndex(List<VideoModel> catalog, String? videoId) {
  final id = videoId?.trim() ?? '';
  if (id.isEmpty) return 0;
  final i = catalog.indexWhere((v) => v.cleanId == id || v.id == id);
  return i < 0 ? 0 : i;
}

/// « AUJOURD’HUI », « HIER », « IL Y A 3 JOURS » (jusqu’à 6), sinon
/// jj/mm/aaaa. [published] préfixe « PUBLIÉ » sur aujourd’hui / hier.
String homeVideoDateLabel(
  DateTime date,
  DateTime now, {
  bool published = false,
}) {
  // Jours calendaires en UTC : pas de journée de 23 h au changement d’heure.
  final days = DateTime.utc(now.year, now.month, now.day)
      .difference(DateTime.utc(date.year, date.month, date.day))
      .inDays;
  final p = published ? 'PUBLIÉ ' : '';
  if (days == 0) return '${p}AUJOURD’HUI';
  if (days == 1) return '${p}HIER';
  if (days >= 2 && days <= 6) return 'IL Y A $days JOURS';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}

/// Ligne de l’encart partenaire dans la liste filtrée d’un onglet.
///
/// Après la 2ᵉ vidéo (index 1), pour chaque catégorie, dès qu’il y en a
/// au moins deux. `null` s’il y a 0 ou 1 vidéo : l’encart ne se pose pas
/// en bas d’un Favoris vide.
int? homeVideoPartnerBannerRow(int videoCount) => videoCount >= 2 ? 2 : null;

/// Nombre de lignes (vidéos + encart s’il a sa place).
int homeVideoListRowCount(int videoCount, {required bool hasPartnerBanner}) {
  if (!hasPartnerBanner || homeVideoPartnerBannerRow(videoCount) == null) {
    return videoCount;
  }
  return videoCount + 1;
}

/// Index vidéo de la ligne [row], ou `null` si c’est l’encart.
int? homeVideoIndexForRow(
  int row,
  int videoCount, {
  required bool hasPartnerBanner,
}) {
  final bannerAt =
      hasPartnerBanner ? homeVideoPartnerBannerRow(videoCount) : null;
  if (bannerAt == null || row < bannerAt) return row;
  if (row == bannerAt) return null;
  return row - 1;
}
