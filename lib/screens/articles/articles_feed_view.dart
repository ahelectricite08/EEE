import 'package:dvcr/features/home/domain/home_videos_catalog.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/models/article_model.dart';
import 'package:dvcr/screens/articles/articles_feed_logic.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:dvcr/widgets/dvcr_skinned_tab.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

typedef ArticleImageBuilder = Widget Function(
  BuildContext context,
  ArticleModel article,
  Size size,
);

/// Couleur, typo et pictogramme propres à chaque catégorie d’actu.
abstract final class ArticleTabSkins {
  static DvcrTabSkin of(ArticleTab tab) {
    if (tab.isAll) {
      return DvcrTabSkin(
        color: homeInk,
        label: 'TOUTES LES ACTUS',
        icon: Icons.newspaper_rounded,
        skew: -0.2,
        style: _barlow(17, FontWeight.w900),
      );
    }
    if (tab.isFavorites) {
      return DvcrTabSkin(
        color: homeMutedText,
        iconColor: homeGold,
        label: 'Favoris',
        icon: Icons.star_rounded,
        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
      );
    }
    return switch (tab.id) {
      'RÉSULTATS' => DvcrTabSkin(
          color: homeGreenBright,
          label: 'RÉSULTATS',
          icon: Icons.scoreboard_rounded,
          skew: -0.2,
          style: _barlow(17, FontWeight.w900),
        ),
      'AVANT-MATCH' => DvcrTabSkin(
          color: const Color(0xFF9E1B32),
          label: 'AVANT-MATCH',
          icon: Icons.sports_soccer_rounded,
          style: _barlow(15, FontWeight.w800, spacing: 2.2),
        ),
      'CHRONIQUES SEDANAISES' => DvcrTabSkin(
          color: const Color(0xFF8C6A12),
          label: 'Chroniques',
          icon: Icons.history_edu_rounded,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      'ANALYSE' => DvcrTabSkin(
          color: const Color(0xFF2F5D8A),
          label: 'ANALYSE',
          icon: Icons.insights_rounded,
          skew: -0.2,
          style: _barlow(17, FontWeight.w900),
        ),
      'COULISSES' => DvcrTabSkin(
          color: const Color(0xFFB0521A),
          label: 'COULISSES',
          icon: Icons.photo_camera_rounded,
          style: _barlow(15, FontWeight.w700, spacing: 3),
        ),
      'CLUB' => DvcrTabSkin(
          color: homeGreen,
          label: 'CLUB',
          icon: Icons.shield_rounded,
          style: _barlow(17, FontWeight.w900, spacing: 1),
        ),
      _ => DvcrTabSkin(
          color: homeText,
          label: tab.id,
          icon: Icons.label_rounded,
          style: _barlow(16, FontWeight.w800, spacing: 0.6),
        ),
    };
  }

  /// Couleur d’étiquette d’un article (vert DVCR si sans catégorie).
  static Color colorOf(ArticleModel a) {
    final label = a.displayCategoryLabel.trim();
    if (label.isEmpty || label.toUpperCase() == 'ACTUS') return homeGreen;
    return of(ArticleTab(label)).color;
  }

  static String tagOf(ArticleModel a) {
    final label = a.displayCategoryLabel.trim();
    return label.isEmpty ? 'ACTUS' : label.toUpperCase();
  }

  static TextStyle _barlow(double size, FontWeight w, {double spacing = 0.3}) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: w,
        height: 1,
        letterSpacing: spacing,
      );
}

/// Page « Les actus » dans la langue de la page DVCR TV : en-tête marque,
/// grande une arrondie, onglets habillés par catégorie, liste à vignettes.
class ArticlesFeedView extends StatefulWidget {
  /// `null` = chargement.
  final List<ArticleModel>? articles;
  final bool hasError;
  final bool canLoadMore;
  final VoidCallback? onLoadMore;
  final Future<void> Function()? onRefresh;
  final ValueChanged<ArticleModel> onOpen;

  /// Menu rédaction (appui long), réservé aux éditeurs.
  final ValueChanged<ArticleModel>? onEdit;
  final bool Function(String id) isUnread;

  /// `null` = pas de favoris (invité).
  final Set<String>? favoriteIds;
  final bool favoritesLoaded;
  final ValueChanged<ArticleModel>? onToggleFavorite;

  /// Glissé sous la une (bannière soutien).
  final Widget? afterHeadline;
  final ArticleImageBuilder? imageBuilder;
  final VoidCallback? onOpenSite;

  /// Invité : bouton compte dans l’en-tête.
  final VoidCallback? onGuestAccount;
  final double bottomInset;
  final DateTime? now;

  const ArticlesFeedView({
    super.key,
    required this.articles,
    required this.onOpen,
    required this.isUnread,
    this.hasError = false,
    this.canLoadMore = false,
    this.onLoadMore,
    this.onRefresh,
    this.onEdit,
    this.favoriteIds,
    this.favoritesLoaded = true,
    this.onToggleFavorite,
    this.afterHeadline,
    this.imageBuilder,
    this.onOpenSite,
    this.onGuestAccount,
    this.bottomInset = 32,
    this.now,
  });

  @override
  State<ArticlesFeedView> createState() => _ArticlesFeedViewState();
}

class _ArticlesFeedViewState extends State<ArticlesFeedView> {
  ArticleTab _tab = const ArticleTab(ArticleTab.allId);
  String? _tag;

  DateTime get _now => widget.now ?? DateTime.now();

  Widget _image(BuildContext context, ArticleModel a, Size size) {
    final custom = widget.imageBuilder;
    if (custom != null) return custom(context, a, size);
    final fallback = HomeShelfAssetImage(
      'assets/images/JOURDEMATCH.jpg',
      size: size,
    );
    final url = (a.imageUrl ?? '').trim();
    if (url.isEmpty) return fallback;
    return DvcrNetworkImage(
      url,
      fit: BoxFit.cover,
      cacheWidth: dvcrImageCacheWidth(context, size.width, max: 1280),
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: HomeTheme.scaffold,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _ActusHeader(
              onOpenSite: widget.onOpenSite,
              onGuestAccount: widget.onGuestAccount,
            ),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final articles = widget.articles;
    if (widget.hasError) {
      return const _FeedMessage(
        icon: Icons.wifi_off_rounded,
        text: 'Impossible de charger les actus. Vérifie ta connexion '
            'et réessaie.',
      );
    }
    if (articles == null) {
      return const Center(child: CircularProgressIndicator(color: homeGreen));
    }
    final headline = articleHeadline(articles);
    if (headline == null) {
      return const _FeedMessage(
        icon: Icons.newspaper_rounded,
        text: 'Aucune actu publiée pour le moment.',
      );
    }

    final favs = widget.favoriteIds;
    final tabs = articleTabs(articles, showFavorites: favs != null);
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final inTab = articlesForTab(
      articles,
      tab,
      favoriteIds: favs ?? const {},
    ).where((a) => a.id != headline.id).toList();
    final tags = articleTagsOf(inTab);
    final tag = tags.contains(_tag) ? _tag : null;
    final list =
        tag == null ? inTab : inTab.where((a) => a.tags.contains(tag)).toList();

    final scroll = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(child: _headline(context, headline)),
        if (widget.afterHeadline != null)
          SliverToBoxAdapter(child: widget.afterHeadline),
        SliverPersistentHeader(
          pinned: true,
          delegate: _TabsDelegate(
            tabs: tabs,
            selected: tab,
            onSelect: (t) => setState(() {
              _tab = t;
              _tag = null;
            }),
          ),
        ),
        if (tags.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _TagChips(
                tags: tags,
                selected: tag,
                onChanged: (t) => setState(() => _tag = t),
              ),
            ),
          ),
        if (list.isEmpty)
          SliverToBoxAdapter(
            child: _FeedMessage(
              icon: tab.isFavorites
                  ? Icons.star_border_rounded
                  : Icons.newspaper_rounded,
              text: tab.isFavorites
                  ? (widget.favoritesLoaded
                      ? 'Aucune actu en favori. Touche l’étoile sous un '
                          'titre pour la retrouver ici.'
                      : 'Chargement de tes favoris…')
                  : 'Pas d’autre actu dans cette catégorie pour le moment.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(top: 6),
            sliver: SliverList.builder(
              itemCount: list.length,
              itemBuilder: (context, i) {
                final a = list[i];
                return ArticleFeedRow(
                  article: a,
                  image: _image(context, a, ArticleFeedRow.thumbSize),
                  dateLabel: homeVideoDateLabel(a.date, _now),
                  unread: widget.isUnread(a.id),
                  onTap: () => widget.onOpen(a),
                  onLongPress:
                      widget.onEdit == null ? null : () => widget.onEdit!(a),
                );
              },
            ),
          ),
        if (widget.canLoadMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                HomeTheme.gutter,
                18,
                HomeTheme.gutter,
                0,
              ),
              child: OutlinedButton.icon(
                onPressed: widget.onLoadMore,
                icon: const Icon(Icons.expand_more_rounded, size: 20),
                label: const Text('PLUS D’ACTUS'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: homeGreen,
                  side: const BorderSide(color: homeHairline, width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  textStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset)),
      ],
    );

    final refresh = widget.onRefresh;
    if (refresh == null) return scroll;
    return RefreshIndicator(
      color: homeGreen,
      backgroundColor: HomeTheme.surface,
      onRefresh: refresh,
      child: scroll,
    );
  }

  Widget _headline(BuildContext context, ArticleModel a) {
    final width = MediaQuery.sizeOf(context).width - HomeTheme.gutter * 2;
    final favs = widget.favoriteIds;
    final isFav = favs?.contains(a.id) ?? false;
    final date = homeVideoDateLabel(a.date, _now, published: true);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HomeTheme.gutter,
        4,
        HomeTheme.gutter,
        16,
      ),
      child: Semantics(
        button: true,
        label: 'À la une : ${a.title}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onOpen(a),
          onLongPress: widget.onEdit == null ? null : () => widget.onEdit!(a),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(HomeTheme.paperRadius),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _image(context, a, Size(width, width * 10 / 16)),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00062921), Color(0x33062921)],
                          ),
                        ),
                      ),
                      const Positioned(
                        left: 12,
                        top: 12,
                        child: _UneBadge(),
                      ),
                      if (widget.isUnread(a.id))
                        const Positioned(
                          right: 12,
                          top: 12,
                          child: _NewBadge(),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ArticleCategoryTag(article: a),
              const SizedBox(height: 9),
              Text(
                a.title.toUpperCase(),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  letterSpacing: 0.1,
                  color: homeInk,
                ),
              ),
              if (a.hasTeaser) ...[
                const SizedBox(height: 8),
                Text(
                  a.teaser,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.caption.copyWith(
                    color: homeText,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$date · ${articleReadingLabel(a)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.kicker,
                    ),
                  ),
                  if (favs != null && widget.onToggleFavorite != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isFav ? 'Retirer des favoris' : 'Favori',
                      onPressed: () => widget.onToggleFavorite!(a),
                      icon: Icon(
                        isFav ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 23,
                        color: isFav ? homeGold : homeMutedText,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Lire ›',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: homeGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Étiquette de catégorie : couleur de l’onglet, liseré or.
class ArticleCategoryTag extends StatelessWidget {
  final ArticleModel article;

  const ArticleCategoryTag({super.key, required this.article});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ArticleTabSkins.colorOf(article),
        border: const Border(left: BorderSide(color: homeGold, width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
        child: Text(ArticleTabSkins.tagOf(article), style: HomeShelfStyle.tag),
      ),
    );
  }
}

class _UneBadge extends StatelessWidget {
  const _UneBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: homeGold,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
              color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 9, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bolt_rounded, size: 14, color: homeGreenDeep),
            const SizedBox(width: 3),
            Text(
              'À LA UNE',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: homeGreenDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE6062921),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          'NOUVEAU',
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Ligne d’actu : vignette arrondie, catégorie colorée, titre, date.
class ArticleFeedRow extends StatelessWidget {
  static const Size thumbSize = Size(132, 74.25);

  final ArticleModel article;
  final Widget image;
  final String dateLabel;
  final bool unread;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ArticleFeedRow({
    super.key,
    required this.article,
    required this.image,
    required this.dateLabel,
    required this.onTap,
    this.unread = false,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final color = ArticleTabSkins.colorOf(article);
    return Semantics(
      button: true,
      label: article.title,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            HomeTheme.gutter,
            10,
            HomeTheme.gutter,
            10,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.fromSize(
                  size: thumbSize,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      image,
                      if (unread)
                        Positioned(
                          left: 7,
                          top: 7,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: homeGold,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(width: 3, height: 10, color: color),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            ArticleTabSkins.tagOf(article),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      article.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                        height: 1.22,
                        color: homeInk,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '$dateLabel · ${article.estimatedReadingMinutes} MIN',
                      style: HomeType.meta.copyWith(
                        fontSize: 10.5,
                        color: homeMutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActusHeader extends StatelessWidget {
  final VoidCallback? onOpenSite;
  final VoidCallback? onGuestAccount;

  const _ActusHeader({this.onOpenSite, this.onGuestAccount});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(HomeTheme.gutter, 10, 8, 10),
      child: Row(
        children: [
          Image.asset(
            'assets/images/logo dvcr.png',
            height: 38,
            cacheHeight: (38 * dpr).round(),
            filterQuality: FilterQuality.medium,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'DRAPEAU VERT CARTON ROUGE',
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        color: homeGreenBright,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'LES ACTUS',
                    maxLines: 1,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      letterSpacing: 0.2,
                      color: homeInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onGuestAccount != null)
            IconButton(
              tooltip: 'Se connecter',
              onPressed: onGuestAccount,
              icon: const Icon(
                Icons.account_circle_outlined,
                size: 26,
                color: homeInk,
              ),
            ),
          if (onOpenSite != null)
            IconButton(
              tooltip: 'Ouvrir dvcr.fr',
              onPressed: onOpenSite,
              icon: const Icon(
                Icons.language_rounded,
                size: 24,
                color: homeInk,
              ),
            ),
        ],
      ),
    );
  }
}

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final List<ArticleTab> tabs;
  final ArticleTab selected;
  final ValueChanged<ArticleTab> onSelect;

  const _TabsDelegate({
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  static const double _h = 58;

  @override
  double get minExtent => _h;
  @override
  double get maxExtent => _h;

  @override
  bool shouldRebuild(_TabsDelegate old) =>
      old.selected != selected ||
      old.tabs.length != tabs.length ||
      !_same(old.tabs, tabs);

  static bool _same(List<ArticleTab> a, List<ArticleTab> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return ColoredBox(
      color: HomeTheme.scaffold,
      child: Column(
        children: [
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            color: homeHairline,
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 22),
              itemBuilder: (_, i) => DvcrSkinnedTab(
                skin: ArticleTabSkins.of(tabs[i]),
                selected: tabs[i] == selected,
                onTap: () => onSelect(tabs[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Étiquettes Wix : pastilles légères, un tap filtre, re-tap retire.
class _TagChips extends StatelessWidget {
  final List<String> tags;
  final String? selected;
  final ValueChanged<String?> onChanged;

  const _TagChips({
    required this.tags,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
        itemCount: tags.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final tag = tags[i];
          final on = tag == selected;
          return Semantics(
            button: true,
            selected: on,
            child: GestureDetector(
              onTap: () => onChanged(on ? null : tag),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? homeGreen : HomeTheme.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: on ? homeGreen : homeHairline),
                ),
                child: Text(
                  '# $tag',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : homeText,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeedMessage({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34, color: homeMutedText.withAlpha(150)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style:
                HomeType.caption.copyWith(color: homeMutedText, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
