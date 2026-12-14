import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/main_shell_insets.dart';
import '../../services/dvcr_share_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../models/article_model.dart';
import '../../services/article_service.dart';
import '../../services/article_read_store.dart';
import '../../services/article_comment_service.dart';
import '../../services/favorites_service.dart';
import '../../services/user_service.dart';
import '../../services/app_settings_service.dart';
import '../../utils/share_helper.dart';
import '../../widgets/donation_banner.dart';
import '../../widgets/empty_state_panel.dart';
import '../../widgets/webview_blank_guard.dart';
import 'article_editor_screen.dart';
import 'article_detail_view.dart';
import 'article_detail_widgets.dart';
import 'articles_list_widgets.dart';

import 'articles_feed_view.dart';

// ─────────────────────────────────────────────────────────────────────────────
class ArticlesScreen extends StatefulWidget {
  final bool guestMode;
  final VoidCallback? onRequestSignIn;

  const ArticlesScreen({
    super.key,
    this.guestMode = false,
    this.onRequestSignIn,
  });

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends State<ArticlesScreen> {
  static const _pageSize = 40;
  static final _siteUri = Uri.parse('https://dvcr.fr');

  bool _isAdmin = false;
  bool _isStrictAdmin = false;
  int _readTick = 0;
  int _limit = _pageSize;
  late Stream<List<ArticleModel>> _stream = ArticleService.all(limit: _limit);

  late final bool _showFavorites = !widget.guestMode && _signedIn();
  Set<String> _favoriteIds = {};
  bool _favoritesLoaded = false;

  static bool _signedIn() {
    try {
      return FavoritesService.currentUid != null;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    ArticleReadStore.ensureLoaded().then((_) {
      if (mounted) setState(() => _readTick++);
    });
    if (widget.guestMode) return;
    if (_showFavorites) unawaited(_loadFavorites());
    UserService.canEditArticles().then((v) {
      if (mounted) setState(() => _isAdmin = v);
    });
    UserService.isAdmin().then((v) {
      if (mounted) setState(() => _isStrictAdmin = v);
    });
  }

  void _openLogin() {
    Navigator.of(context, rootNavigator: true).pushNamed('/login');
  }

  Future<void> _loadFavorites() async {
    Set<String> ids;
    try {
      final all = await FavoritesService.watchAll().first;
      ids = {
        for (final f in all)
          if (f.type == FavoriteType.article) f.itemId,
      };
    } catch (_) {
      ids = {};
    }
    if (!mounted) return;
    setState(() {
      _favoriteIds = ids;
      _favoritesLoaded = true;
    });
  }

  Future<void> _toggleFavorite(ArticleModel article) async {
    final was = _favoriteIds.contains(article.id);
    setState(() {
      _favoriteIds = was
          ? ({..._favoriteIds}..remove(article.id))
          : {..._favoriteIds, article.id};
    });
    try {
      await FavoritesService.toggle(
        type: FavoriteType.article,
        itemId: article.id,
        title: article.title,
        subtitle: article.categoryForShare,
        imageUrl: article.imageUrl,
        routeHint: 'article',
        extra: {
          'authorName': article.authorName,
          'date': article.date.toIso8601String(),
        },
      );
    } catch (_) {
      if (mounted) unawaited(_loadFavorites());
    }
  }

  Future<void> _refresh() async {
    setState(() => _stream = ArticleService.all(limit: _limit));
    await _stream.first.timeout(
      const Duration(seconds: 8),
      onTimeout: () => const [],
    );
  }

  void _loadMore() {
    setState(() {
      _limit += _pageSize;
      _stream = ArticleService.all(limit: _limit);
    });
  }

  @override
  Widget build(BuildContext context) {
    final _ = _readTick;
    final bottom = MainShellInsets.tabScrollTail(context, extra: 8);
    return Scaffold(
      backgroundColor: kArticlesSheet,
      body: StreamBuilder<List<ArticleModel>>(
        stream: _stream,
        builder: (context, snap) {
          final articles = snap.data;
          return ArticlesFeedView(
            articles: articles,
            hasError: snap.hasError && articles == null,
            canLoadMore: articles != null && articles.length >= _limit,
            onLoadMore: _loadMore,
            onRefresh: _refresh,
            onOpen: (a) => _openDetail(context, a),
            onEdit:
                _isAdmin ? (a) => _showMenu(context, a, _isStrictAdmin) : null,
            isUnread: (id) => !ArticleReadStore.isOpened(id),
            favoriteIds: _showFavorites ? _favoriteIds : null,
            favoritesLoaded: _favoritesLoaded,
            onToggleFavorite: _showFavorites ? _toggleFavorite : null,
            afterHeadline: const DonationBanner(
              slot: SoutenezDvcrBannerSlot.articles,
            ),
            onOpenSite: () => launchUrl(
              _siteUri,
              mode: LaunchMode.externalApplication,
            ),
            onGuestAccount: widget.guestMode
                ? () => showGuestAuthOptionsSheet(
                      context,
                      onCreateAccount: () => widget.onRequestSignIn?.call(),
                      onLogin: _openLogin,
                    )
                : null,
            bottomInset: bottom,
          );
        },
      ),
    );
  }

  void _showMenu(BuildContext context, ArticleModel article, bool canDelete) {
    showModalBottomSheet(
      useRootNavigator: true,
      context: context,
      backgroundColor: kArticlesIvory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: kArticlesBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Icon(Icons.edit_outlined, color: kArticlesGreen),
              title: Text(
                'Modifier',
                style: GoogleFonts.barlow(color: kArticlesText),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArticleEditorScreen(article: article),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(
                article.featured ? Icons.star : Icons.star_border,
                color: article.featured ? Colors.amber : Colors.white70,
              ),
              title: Text(
                article.featured ? 'Retirer de la une' : 'Mettre à la une',
                style: GoogleFonts.barlow(color: Colors.white),
              ),
              onTap: () async {
                Navigator.pop(context);
                if (article.featured) {
                  await ArticleService.removeFeatured(article.id);
                } else {
                  await ArticleService.setFeatured(article.id);
                }
              },
            ),
            if (canDelete)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: Color(0xFFAA3A3A),
                ),
                title: Text(
                  'Supprimer',
                  style: GoogleFonts.barlow(color: const Color(0xFFAA3A3A)),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      backgroundColor: kArticlesCard,
                      surfaceTintColor: Colors.transparent,
                      title: Text(
                        'Supprimer ?',
                        style: GoogleFonts.barlowCondensed(
                          color: kArticlesText,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      content: Text(
                        'Cette action est irréversible.',
                        style: GoogleFonts.barlow(color: kArticlesMuted),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(
                            'Annuler',
                            style: TextStyle(color: kArticlesMuted),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(
                            'Supprimer',
                            style: const TextStyle(color: kArticlesRed),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await ArticleService.delete(article.id);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── AppBar style RÉSULTATS ────────────────────────────────────────────────
  Future<void> _openDetail(BuildContext context, ArticleModel article) async {
    await ArticleReadStore.markOpened(article.id);
    if (mounted) setState(() => _readTick++);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleDetailScreen(
          article: article,
          guestMode: widget.guestMode,
          onRequestSignIn: widget.onRequestSignIn,
        ),
      ),
    );
    if (mounted) setState(() => _readTick++);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE DÉTAIL ARTICLE
// ─────────────────────────────────────────────────────────────────────────────
class ArticleDetailScreen extends StatefulWidget {
  final ArticleModel article;
  final bool guestMode;
  final VoidCallback? onRequestSignIn;

  const ArticleDetailScreen({
    super.key,
    required this.article,
    this.guestMode = false,
    this.onRequestSignIn,
  });

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();
  bool _sendingComment = false;
  double _fontSize = 17.0;
  static const _kFontSizeKey = 'article_font_size';
  static const _kFontMin = 12.0;
  static const _kFontMax = 22.0;

  WebViewController? _wixWebController;
  String? _wixLoadedUrl;
  bool _canEdit = false;

  final ScrollController _articleScrollController = ScrollController();
  final ValueNotifier<double> _readProgress = ValueNotifier<double>(0);
  DateTime? _lastProgressPersist;

  @override
  void initState() {
    super.initState();
    ArticleReadStore.markOpened(widget.article.id);
    unawaited(_bumpView());
    _loadFontSize();
    _articleScrollController.addListener(_onArticleDetailScroll);
    if (!widget.guestMode) {
      UserService.canEditArticles().then((v) {
        if (mounted) setState(() => _canEdit = v);
      }).catchError((_) {});
    }
  }

  Future<void> _bumpView() async {
    try {
      await ArticleService.incrementView(widget.article.id);
    } catch (_) {}
  }

  void _onArticleDetailScroll() {
    if (!_articleScrollController.hasClients || !mounted) return;
    final o = _articleScrollController.offset;
    final max = _articleScrollController.position.maxScrollExtent;
    final p = max <= 0 ? 0.0 : (o / max).clamp(0.0, 1.0);
    if ((p - _readProgress.value).abs() <= 0.008) return;
    _readProgress.value = p;

    final now = DateTime.now();
    if (_lastProgressPersist != null &&
        now.difference(_lastProgressPersist!) <
            const Duration(milliseconds: 450)) {
      return;
    }
    _lastProgressPersist = now;
    unawaited(ArticleReadStore.saveProgress(widget.article.id, p));
  }

  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_kFontSizeKey);
    if (saved != null && mounted) setState(() => _fontSize = saved);
  }

  Future<void> _saveFontSize(double size) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setDouble(_kFontSizeKey, size);
  }

  void _showReadingOptions(BuildContext context) {
    showModalBottomSheet(
      useRootNavigator: true,
      context: context,
      backgroundColor: kArticlesIvory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: kArticlesBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'TAILLE DU TEXTE',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: kArticlesMuted,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    'A',
                    style: GoogleFonts.barlow(
                      fontSize: 13,
                      color: kArticlesMuted,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: kArticlesGreen,
                        inactiveTrackColor: kArticlesBorder,
                        thumbColor: kArticlesGreen,
                        overlayColor: kArticlesGreen.withAlpha(30),
                        trackHeight: 2,
                      ),
                      child: Slider(
                        value: _fontSize,
                        min: _kFontMin,
                        max: _kFontMax,
                        divisions: 10,
                        onChanged: (v) {
                          setSheet(() {});
                          setState(() => _fontSize = v);
                          _saveFontSize(v);
                        },
                      ),
                    ),
                  ),
                  Text(
                    'A',
                    style: GoogleFonts.barlow(
                      fontSize: 20,
                      color: kArticlesText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Aperçu du texte à cette taille',
                style: GoogleFonts.inter(
                  fontSize: _fontSize,
                  color: kArticlesText,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _articleScrollController.removeListener(_onArticleDetailScroll);
    _articleScrollController.dispose();
    unawaited(
      ArticleReadStore.saveProgress(widget.article.id, _readProgress.value),
    );
    _readProgress.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  void _openRelatedArticle(BuildContext context, ArticleModel article) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleDetailScreen(
          article: article,
          guestMode: widget.guestMode,
          onRequestSignIn: widget.onRequestSignIn,
        ),
      ),
    );
  }

  void _promptGuestSignIn() {
    showGuestAuthOptionsSheet(
      context,
      onCreateAccount: () => widget.onRequestSignIn?.call(),
      onLogin: () =>
          Navigator.of(context, rootNavigator: true).pushNamed('/login'),
    );
  }

  void _ensureWixWebView(String? url) {
    final u = url?.trim();
    if (u == null || u.isEmpty) return;
    if (!ArticleModel.isWixArticlePageUrl(u)) return;
    if (_wixLoadedUrl == u && _wixWebController != null) return;
    _wixLoadedUrl = u;
    _wixWebController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kArticlesIvory)
      ..loadRequest(Uri.parse(u));
    if (!kIsWeb) {
      _wixWebController!.enableZoom(false);
    }
  }

  Future<void> _submitComment(ArticleModel article) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _sendingComment) return;
    setState(() => _sendingComment = true);
    try {
      await ArticleCommentService.addComment(
        articleId: article.id,
        message: _commentCtrl.text,
        displayName: user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? UserRole.teamDvcr.displayName),
      );
      _commentCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Commentaire publié.')));
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message.toString())));
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  void _shareArticle(ArticleModel article) {
    DvcrShare.share(ShareHelper.articleText(article), context: context);
  }

  Future<void> _openWixSite(String url) async {
    final u = Uri.tryParse(url);
    if (u != null && await canLaunchUrl(u)) {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    }
  }

  Widget _relatedArticles(ArticleModel article) {
    return StreamBuilder<List<ArticleModel>>(
      stream: ArticleService.all(limit: 20),
      builder: (context, relatedSnap) {
        final allArticles = (relatedSnap.data ?? const <ArticleModel>[])
            .where((item) => item.id != article.id)
            .toList();
        final sameTags = allArticles.where((item) {
          if (article.tags.isEmpty) return false;
          return item.tags.any(article.tags.contains);
        }).toList();
        final sameCategory = allArticles
            .where((item) => item.category == article.category)
            .toList();
        final newest = [...allArticles]
          ..sort((a, b) => b.date.compareTo(a.date));

        final related = <ArticleModel>[];
        for (final bucket in [sameTags, sameCategory, newest]) {
          for (final item in bucket) {
            if (!related.any((existing) => existing.id == item.id)) {
              related.add(item);
            }
            if (related.length == 3) break;
          }
          if (related.length == 3) break;
        }

        if (related.isEmpty) {
          return Text(
            'D\'autres articles arrivent bientôt.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: kArticlesMuted,
            ),
          );
        }

        return Column(
          children: related.asMap().entries.map((entry) {
            final index = entry.key;
            final relatedArticle = entry.value;
            return ArticleCompactCard(
              article: relatedArticle,
              padded: false,
              isLast: index == related.length - 1,
              unread: !ArticleReadStore.isOpened(relatedArticle.id),
              onTap: () => _openRelatedArticle(context, relatedArticle),
            );
          }).toList(),
        );
      },
    );
  }

  void _toggleFavorite(ArticleModel article) {
    FavoritesService.toggle(
      type: FavoriteType.article,
      itemId: article.id,
      title: article.title,
      subtitle: article.categoryForShare,
      imageUrl: article.imageUrl,
      routeHint: 'article',
      extra: {
        'authorName': article.authorName,
        'date': article.date.toIso8601String(),
      },
    );
  }

  void _openEditor(ArticleModel article) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleEditorScreen(article: article),
      ),
    );
  }

  /// Fallback Wix sans HTML : photo réelle + WebView, pas de rectangle noir.
  Widget _buildWixWebFallbackScaffold(ArticleModel article) {
    final top = MediaQuery.paddingOf(context).top;
    final heroH = top + 200;
    return Scaffold(
      backgroundColor: kArticlesSheet,
      body: Column(
        children: [
          SizedBox(
            height: heroH,
            child: StreamBuilder<bool>(
              stream: widget.guestMode
                  ? null
                  : FavoritesService.watchIsFavorite(
                      FavoriteType.article,
                      article.id,
                    ),
              builder: (context, favSnap) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ArticleDetailHero(
                      imageUrl: article.imageUrl,
                      height: heroH,
                    ),
                    ArticleDetailOverlayBar(
                      title: article.title,
                      isFavorite: favSnap.data ?? false,
                      showFavorite: !widget.guestMode,
                      onBack: () => Navigator.pop(context),
                      onShare: () => _shareArticle(article),
                      onFavorite: widget.guestMode
                          ? null
                          : () => _toggleFavorite(article),
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                article.title.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  height: 0.98,
                  color: const Color(0xFF0A1C18),
                ),
              ),
            ),
          ),
          Expanded(
            child: _wixWebController == null
                ? const Center(
                    child: CircularProgressIndicator(
                      color: kArticlesGreen,
                      strokeWidth: 2,
                    ),
                  )
                : WebViewBlankGuard(
                    controller: _wixWebController!,
                    externalUri: Uri.tryParse(article.wixUrl ?? ''),
                    child: WebViewWidget(controller: _wixWebController!),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: ArticleDetailShareBar(
                onShare: () => _shareArticle(article),
                onOpenSite: article.hasOpenableWixArticleUrl
                    ? () => _openWixSite(article.wixUrl!)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return StreamBuilder<ArticleModel?>(
      stream: ArticleService.streamById(widget.article.id),
      builder: (context, snap) {
        final article = snap.data ?? widget.article;
        final liked =
            currentUid.isNotEmpty && article.likedBy.contains(currentUid);

        final useWixWeb = article.hasOpenableWixArticleUrl &&
            !article.hasDisplayableContentHtml &&
            !article.hasDisplayablePlainContent;
        if (useWixWeb) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final before = _wixWebController;
            _ensureWixWebView(article.wixUrl);
            if (before != _wixWebController) setState(() {});
          });
          return _buildWixWebFallbackScaffold(article);
        }

        return Scaffold(
          backgroundColor: kArticlesSheet,
          body: StreamBuilder<bool>(
            stream: widget.guestMode
                ? null
                : FavoritesService.watchIsFavorite(
                    FavoriteType.article,
                    article.id,
                  ),
            builder: (context, favSnap) {
              return ArticleDetailView(
                article: article,
                scrollController: _articleScrollController,
                readProgress: _readProgress,
                fontSize: _fontSize,
                liked: liked,
                isFavorite: favSnap.data ?? false,
                showFavorite: !widget.guestMode,
                onBack: () => Navigator.pop(context),
                onShare: () => _shareArticle(article),
                onLike: widget.guestMode
                    ? _promptGuestSignIn
                    : () => ArticleService.toggleLike(article.id),
                onFavorite:
                    widget.guestMode ? null : () => _toggleFavorite(article),
                onReadingOptions: () => _showReadingOptions(context),
                onEdit: _canEdit ? () => _openEditor(article) : null,
                onOpenSite: article.hasOpenableWixArticleUrl
                    ? () => _openWixSite(article.wixUrl!)
                    : null,
                partnerBanner: const DonationBanner(
                  slot: SoutenezDvcrBannerSlot.articles,
                ),
                footer: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ArticleDetailSectionTitle(title: 'À lire aussi'),
                    const SizedBox(height: 14),
                    _relatedArticles(article),
                    const SizedBox(height: 32),
                    _ArticleCommentsSection(
                      article: article,
                      commentCtrl: _commentCtrl,
                      sending: _sendingComment,
                      onSubmit: () => _submitComment(article),
                      guestMode: widget.guestMode,
                      onRequestSignIn: widget.onRequestSignIn,
                      onGuestAuthOptions:
                          widget.guestMode ? _promptGuestSignIn : null,
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ArticleCommentsSection extends StatelessWidget {
  final ArticleModel article;
  final TextEditingController commentCtrl;
  final bool sending;
  final VoidCallback onSubmit;
  final bool guestMode;
  final VoidCallback? onRequestSignIn;
  final VoidCallback? onGuestAuthOptions;

  const _ArticleCommentsSection({
    required this.article,
    required this.commentCtrl,
    required this.sending,
    required this.onSubmit,
    this.guestMode = false,
    this.onRequestSignIn,
    this.onGuestAuthOptions,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const ArticleDetailSectionTitle(title: 'Commentaires'),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: kArticlesCard,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: kArticlesBorder),
              ),
              child: Text(
                '${article.commentsCount}',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: kArticlesMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (user == null)
          EmptyStatePanel(
            icon: Icons.lock_outline_rounded,
            title: guestMode
                ? 'Compte requis pour commenter'
                : 'Connecte-toi pour commenter',
            subtitle: guestMode
                ? 'Crée un compte ou connecte-toi pour participer aux discussions.'
                : 'Les membres DVCR peuvent réagir et participer sous les articles.',
            actionLabel: guestMode ? 'COMPTE / CONNEXION' : 'SE CONNECTER',
            onAction: () {
              if (guestMode) {
                if (onGuestAuthOptions != null) {
                  onGuestAuthOptions!();
                } else {
                  onRequestSignIn?.call();
                }
              } else {
                Navigator.pushNamed(context, '/login');
              }
            },
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kArticlesCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kArticlesBorder),
            ),
            child: Column(
              children: [
                TextField(
                  controller: commentCtrl,
                  minLines: 2,
                  maxLines: 5,
                  style: GoogleFonts.inter(fontSize: 13, color: kArticlesText),
                  decoration: InputDecoration(
                    hintText: 'Ton commentaire...',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 12,
                      color: kArticlesMuted,
                    ),
                    filled: true,
                    fillColor: kArticlesIvory,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kArticlesBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kArticlesBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kArticlesGreen),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    GestureDetector(
                      onTap: sending ? null : onSubmit,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: kArticlesGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'PUBLIER',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: user == null
              ? null
              : FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
          builder: (context, userSnap) {
            final roles = UserService.parseRolesFromData(userSnap.data?.data());
            final canModerate = UserService.canModerateArticleComments(roles);
            final currentUid = user?.uid ?? '';

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: ArticleCommentService.watchComments(article.id),
              builder: (context, snap) {
                final comments = snap.data ?? const <Map<String, dynamic>>[];
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: kArticlesGreen,
                        strokeWidth: 2,
                      ),
                    ),
                  );
                }
                if (comments.isEmpty) {
                  return const ArticleDetailEmptyPanel(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Aucun commentaire pour le moment',
                    subtitle: 'Sois le premier à réagir à cet article.',
                  );
                }

                return Column(
                  children: comments.map((comment) {
                    final uid = (comment['uid'] as String? ?? '').trim();
                    final canDelete = canModerate ||
                        (currentUid.isNotEmpty && uid == currentUid);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ArticleCommentTile(
                        articleId: article.id,
                        comment: comment,
                        canDelete: canDelete,
                      ),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _ArticleCommentTile extends StatelessWidget {
  final String articleId;
  final Map<String, dynamic> comment;
  final bool canDelete;

  const _ArticleCommentTile({
    required this.articleId,
    required this.comment,
    required this.canDelete,
  });

  @override
  Widget build(BuildContext context) {
    final timestamp = comment['createdAt'];
    String dateLabel = 'À l’instant';
    if (timestamp is Timestamp) {
      final date = timestamp.toDate();
      dateLabel =
          '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kArticlesCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kArticlesBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (comment['displayName'] as String? ??
                              UserRole.teamDvcr.displayName)
                          .trim(),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: kArticlesText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateLabel,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        color: kArticlesMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (canDelete)
                GestureDetector(
                  onTap: () async {
                    await ArticleCommentService.deleteComment(
                      articleId: articleId,
                      commentId: (comment['id'] as String? ?? '').trim(),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Commentaire supprimé.')),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: kArticlesIvory,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kArticlesBorder),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: kArticlesMuted,
                      size: 16,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            (comment['message'] as String? ?? '').trim(),
            style: GoogleFonts.inter(
              fontSize: 13,
              color: kArticlesText,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
