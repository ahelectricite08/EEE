import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/article_model.dart';
import '../../widgets/dvcr_network_image.dart';
import 'article_detail_widgets.dart';
import 'articles_list_widgets.dart';

typedef ArticleCoverBuilder = Widget Function(
  BuildContext context,
  String? url,
);

/// Fiche article : une photo bord à bord, le texte sur l’ivoire, les actions
/// (j’aime, lecture, favori, partage) et le HTML Wix inchangé dans son rendu.
class ArticleDetailView extends StatefulWidget {
  final ArticleModel article;
  final ScrollController scrollController;
  final ValueNotifier<double> readProgress;
  final double fontSize;
  final bool liked;
  final bool isFavorite;
  final bool showFavorite;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback onReadingOptions;
  final VoidCallback? onLike;
  final VoidCallback? onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onOpenSite;
  final Widget? partnerBanner;
  final Widget? footer;
  final ArticleCoverBuilder? coverBuilder;

  const ArticleDetailView({
    super.key,
    required this.article,
    required this.scrollController,
    required this.readProgress,
    required this.fontSize,
    required this.liked,
    required this.onBack,
    required this.onShare,
    required this.onReadingOptions,
    this.isFavorite = false,
    this.showFavorite = true,
    this.onLike,
    this.onFavorite,
    this.onEdit,
    this.onOpenSite,
    this.partnerBanner,
    this.footer,
    this.coverBuilder,
  });

  @override
  State<ArticleDetailView> createState() => _ArticleDetailViewState();
}

class _ArticleDetailViewState extends State<ArticleDetailView> {
  final ValueNotifier<bool> _collapsed = ValueNotifier<bool>(false);
  double _collapseOn = 180;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ArticleDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScroll);
      widget.scrollController.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    _collapsed.dispose();
    super.dispose();
  }

  void _onScroll() {
    final c = widget.scrollController;
    if (!c.hasClients) return;
    final o = c.offset;
    final on = _collapseOn;
    final off = math.max(0.0, on - 40);
    var next = _collapsed.value;
    if (o >= on) {
      next = true;
    } else if (o <= off) {
      next = false;
    }
    if (next != _collapsed.value) _collapsed.value = next;
  }

  Future<void> _openUrl(String url) async {
    final u = Uri.tryParse(url);
    if (u != null && await canLaunchUrl(u)) {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final photo = (MediaQuery.sizeOf(context).width * 0.52).clamp(196.0, 248.0);
    final heroH = top + photo;
    _collapseOn = math.max(72.0, heroH - (top + 56));

    return Stack(
      children: [
        CustomScrollView(
          controller: widget.scrollController,
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: ArticleDetailHero(
                imageUrl: widget.article.imageUrl,
                height: heroH,
                coverBuilder: widget.coverBuilder,
              ),
            ),
            SliverToBoxAdapter(child: _sheet(context)),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ArticleDetailOverlayBar(
            collapsed: _collapsed,
            title: widget.article.title,
            isFavorite: widget.isFavorite,
            showFavorite: widget.showFavorite,
            onBack: widget.onBack,
            onShare: widget.onShare,
            onFavorite: widget.onFavorite,
            progress: widget.readProgress,
          ),
        ),
      ],
    );
  }

  Widget _sheet(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 28 + bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArticleDetailMetaCard(
                article: widget.article,
                liked: widget.liked,
                isFavorite: widget.isFavorite,
                showFavorite: widget.showFavorite,
                onReadingOptions: widget.onReadingOptions,
                onLike: widget.onLike,
                onFavorite: widget.onFavorite,
                onEdit: widget.onEdit,
                onOpenVideo: (widget.article.videoUrl ?? '').isEmpty
                    ? null
                    : () => _openUrl(widget.article.videoUrl!),
              ),
              const SizedBox(height: 8),
              ..._body(context),
              if (widget.article.galleryImages.isNotEmpty) ...[
                const SizedBox(height: 8),
                ArticleGalleryStrip(urls: widget.article.galleryImages),
              ],
              const SizedBox(height: 12),
              ArticleDetailShareBar(
                onShare: widget.onShare,
                onOpenSite: widget.onOpenSite,
              ),
              if (widget.footer != null) ...[
                const SizedBox(height: 28),
                widget.footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final article = widget.article;
    final banner = _bannerSlot();
    final blocks = <Widget>[];
    if ((article.videoUrl ?? '').isNotEmpty) {
      blocks.add(
        ArticleVideoLink(url: article.videoUrl!, onOpen: _openUrl),
      );
    }
    if (article.hasDisplayableContentHtml && article.contentHtml != null) {
      final parts = splitArticleHtmlAfterParagraphs(
        wixArticleHtmlForDisplay(article.contentHtml!),
      );
      blocks.add(_html(parts.head));
      if (banner != null) blocks.add(banner);
      if (parts.hasTail) blocks.add(_html(parts.tail!));
    } else {
      blocks.addAll(
        articlePlainContentBlocks(
          context,
          article.content,
          fontSize: widget.fontSize,
          afterParagraphs: banner,
        ),
      );
    }
    return blocks;
  }

  /// La bannière du fil a déjà 16 px de marge. On la ressort pour l’aligner
  /// sur le texte, et on ne garde pas de trou si elle est vide.
  Widget? _bannerSlot() {
    final banner = widget.partnerBanner;
    if (banner == null) return null;
    return _InlineSlot(
      padding: const EdgeInsets.fromLTRB(-16, 16, -16, 10),
      child: banner,
    );
  }

  Widget _html(String data) {
    return RepaintBoundary(
      child: Html(
        data: data,
        shrinkWrap: true,
        extensions: wixArticleHtmlExtensions(),
        onLinkTap: (url, _, __) {
          if (url == null || url.isEmpty) return;
          _openUrl(url);
        },
        style: articleDetailHtmlStyles(widget.fontSize),
      ),
    );
  }
}

/// Photo de une, coins bas arrondis. Jamais le rectangle noir : asset club
/// tant que [DvcrNetworkImage] n’a pas décodé la couverture.
class ArticleDetailHero extends StatelessWidget {
  final String? imageUrl;
  final double height;
  final ArticleCoverBuilder? coverBuilder;

  const ArticleDetailHero({
    super.key,
    required this.imageUrl,
    required this.height,
    this.coverBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final cover = coverBuilder?.call(context, imageUrl) ??
        articleDetailDefaultCover(context, imageUrl);
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1A0A1C18),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              cover,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0x00000000)],
                    stops: [0.0, 0.42],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget articleDetailDefaultCover(BuildContext context, String? url) {
  Widget fallback() => Image.asset(
        'assets/images/JOURDEMATCH.jpg',
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.12),
        errorBuilder: (_, __, ___) =>
            const ColoredBox(color: kArticlesGreenDeep),
      );

  final resolved = articleCoverDisplayUrl(url);
  if (resolved.isEmpty) return fallback();
  return DvcrNetworkImage(
    resolved,
    fit: BoxFit.cover,
    alignment: const Alignment(0, -0.18),
    filterQuality: FilterQuality.medium,
    cacheWidth: dvcrImageCacheWidth(
      context,
      MediaQuery.sizeOf(context).width,
      max: 1280,
    ),
    placeholder: fallback(),
    errorBuilder: (_, __, ___) => fallback(),
  );
}

/// Retour, partage et favori au-dessus de la photo ; barre ivoire au scroll.
class ArticleDetailOverlayBar extends StatelessWidget {
  final ValueListenable<bool>? collapsed;
  final String title;
  final bool isFavorite;
  final bool showFavorite;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback? onFavorite;
  final ValueListenable<double>? progress;

  const ArticleDetailOverlayBar({
    super.key,
    required this.title,
    required this.onBack,
    required this.onShare,
    this.collapsed,
    this.isFavorite = false,
    this.showFavorite = true,
    this.onFavorite,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final listenable = collapsed;
    if (listenable == null) {
      return _bar(context, false);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: listenable,
      builder: (context, isCollapsed, _) => _bar(context, isCollapsed),
    );
  }

  Widget _bar(BuildContext context, bool isCollapsed) {
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max<double>(8, (width - 680) / 2);
    final insetTop = top > 0 ? top + 6 : 12.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.fromLTRB(side, insetTop, side, 6),
          decoration: BoxDecoration(
            color: isCollapsed ? kArticlesSheet : Colors.transparent,
            border: isCollapsed
                ? const Border(bottom: BorderSide(color: kArticlesBorder))
                : null,
          ),
          child: Row(
            children: [
              _GlassButton(
                tooltip: 'Retour',
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: onBack,
                onPhoto: !isCollapsed,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedOpacity(
                  opacity: isCollapsed ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0A1C18),
                      height: 1.1,
                    ),
                  ),
                ),
              ),
              _GlassButton(
                tooltip: 'Partager',
                icon: Icons.ios_share_rounded,
                onTap: onShare,
                onPhoto: !isCollapsed,
              ),
              if (showFavorite) ...[
                const SizedBox(width: 8),
                _GlassButton(
                  tooltip: isFavorite ? 'Retirer des favoris' : 'Favori',
                  icon: isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: isFavorite ? kArticlesGold : kArticlesGreenDeep,
                  onTap: onFavorite,
                  onPhoto: !isCollapsed,
                ),
              ],
            ],
          ),
        ),
        if (progress != null)
          ArticleReadingProgressBar(
            progress: progress!,
            trackColor:
                isCollapsed ? const Color(0x66F4F0E6) : const Color(0x33FFFFFF),
          ),
      ],
    );
  }
}

class _GlassButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final bool onPhoto;
  final Color color;

  const _GlassButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    required this.onPhoto,
    this.color = kArticlesGreenDeep,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onPhoto ? const Color(0xE8F4F0E6) : const Color(0xFFF7F3EA),
        shape: const CircleBorder(),
        elevation: onPhoto ? 2 : 0,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}

/// Padding autour d’un encart, annulé quand l’encart ne dessine rien
/// (pas de bannière partenaire ce jour-là).
class _InlineSlot extends SingleChildRenderObjectWidget {
  final EdgeInsets padding;

  const _InlineSlot({required this.padding, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderInlineSlot(padding);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderInlineSlot renderObject,
  ) {
    renderObject.padding = padding;
  }
}

class _RenderInlineSlot extends RenderShiftedBox {
  _RenderInlineSlot(this._padding) : super(null);

  EdgeInsets _padding;

  EdgeInsets get padding => _padding;

  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final empty = child.size.height < 1;
    final pad = empty ? EdgeInsets.zero : _padding;
    if (!empty) {
      child.layout(constraints.deflate(pad), parentUsesSize: true);
    }
    size = constraints.constrain(Size(
      child.size.width + pad.horizontal,
      child.size.height + pad.vertical,
    ));
    (child.parentData! as BoxParentData).offset = Offset(pad.left, pad.top);
  }
}
