/// Page « Les actus » — logique pure (onglets, filtres, une).
library;

import '../../models/article_model.dart';

/// Catégories Wix mappées, dans l’ordre des onglets.
const articleCategoryOrder = [
  'RÉSULTATS',
  'AVANT-MATCH',
  'CHRONIQUES SEDANAISES',
  'ANALYSE',
  'COULISSES',
  'CLUB',
];

/// Catégorie par défaut côté Firestore : déjà couverte par « Tout ».
const _genericCategories = {'ACTUS', ''};

class ArticleTab {
  static const allId = 'all';
  static const favoritesId = 'favorites';

  final String id;

  const ArticleTab(this.id);

  bool get isAll => id == allId;
  bool get isFavorites => id == favoritesId;

  @override
  bool operator ==(Object other) => other is ArticleTab && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ArticleTab($id)';
}

/// « Tout », « Favoris » (connecté), catégories connues présentes, puis les
/// autres catégories réelles (ordre alphabétique).
List<ArticleTab> articleTabs(
  List<ArticleModel> articles, {
  required bool showFavorites,
}) {
  final present = <String>{
    for (final a in articles)
      if (!a.isUncategorizedToutOnly &&
          !_genericCategories.contains(a.category.trim().toUpperCase()))
        a.category.trim(),
  };
  final known = [
    for (final c in articleCategoryOrder)
      if (present.contains(c)) c,
  ];
  final others = present.difference(articleCategoryOrder.toSet()).toList()
    ..sort();
  return [
    const ArticleTab(ArticleTab.allId),
    if (showFavorites) const ArticleTab(ArticleTab.favoritesId),
    for (final c in [...known, ...others]) ArticleTab(c),
  ];
}

/// Articles d’un onglet (ordre de la source conservé), puis filtre d’étiquette.
List<ArticleModel> articlesForTab(
  List<ArticleModel> articles,
  ArticleTab tab, {
  Set<String> favoriteIds = const {},
  String? tag,
}) {
  Iterable<ArticleModel> out = articles.where((a) => !a.isDraft);
  if (tab.isFavorites) {
    out = out.where((a) => favoriteIds.contains(a.id));
  } else if (!tab.isAll) {
    out = out.where((a) => a.category.trim() == tab.id);
  }
  if (tag != null) out = out.where((a) => a.tags.contains(tag));
  return out.toList();
}

/// Étiquettes réelles des articles affichés, triées.
List<String> articleTagsOf(Iterable<ArticleModel> articles) {
  final tags = <String>{for (final a in articles) ...a.tags};
  return tags.toList()..sort();
}

/// Article mis « À la une » : le premier marqué featured, sinon le plus récent.
ArticleModel? articleHeadline(List<ArticleModel> articles) {
  if (articles.isEmpty) return null;
  return articles.firstWhere((a) => a.featured, orElse: () => articles.first);
}

/// « 4 MIN DE LECTURE ».
String articleReadingLabel(ArticleModel a) =>
    '${a.estimatedReadingMinutes} MIN DE LECTURE';
