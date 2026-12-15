import 'dart:async';

import 'package:dvcr/features/home/domain/home_shorts.dart';
import 'package:dvcr/features/home/domain/home_videos_catalog.dart';
import 'package:dvcr/features/home/presentation/screens/home_shorts_viewer.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shorts_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/features/home/presentation/widgets/home_video_inline_player.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/navigation/app_shell_navigation.dart';
import 'package:dvcr/navigation/main_shell_insets.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/services/dvcr_youtube_embed.dart';
import 'package:dvcr/services/favorites_service.dart';
import 'package:dvcr/services/youtube_playlist_service.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:dvcr/widgets/youtube_logo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dvcr/services/youtube_stream_resolver.dart';

/// Vidéo demandée à l’onglet « DVCR TV » (tuile « Nos vidéos », mini-lecteur),
/// consommée par la page dès qu’elle est visible.
abstract final class HomeVideosTabRequests {
  static final ValueNotifier<String?> pending = ValueNotifier<String?>(null);

  static void request(String? videoId) {
    final id = videoId?.trim() ?? '';
    if (id.isNotEmpty) pending.value = id;
  }

  static String? take() {
    final id = pending.value;
    pending.value = null;
    return id;
  }
}

/// Ouvre « DVCR TV » sur la miniature. [videoId] : vidéo affichée ;
/// sinon celle du mini-lecteur, sinon la plus récente. La lecture
/// ne démarre qu’au tap sur le bouton.
///
/// Coque montée : bascule sur l’onglet DVCR TV (une seule page, le lecteur
/// passe du mini-lecteur à la page sans recharger). Sinon : page poussée
/// par-dessus (glisse du bas).
Future<void> openHomeVideosPage(BuildContext context, {String? videoId}) async {
  final session = DvcrVideoSession.instance;
  if (AppShellNavigation.isRegistered) {
    HomeVideosTabRequests.request(videoId ?? session.video?.cleanId);
    AppShellNavigation.goToTab(AppShellTab.live, popRootOverlays: false);
    return;
  }
  if (session.mode == DvcrVideoMode.full) return;
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => HomeVideosPage(
        initialVideoId: videoId ?? session.video?.cleanId,
      ),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        ),
        child: child,
      ),
    ),
  );
}

typedef HomeVideoImageBuilder = Widget Function(
  BuildContext context,
  VideoModel video,
  Size size,
);

/// « DVCR TV » : lecteur en tête, titre, date, description, Shorts, onglets,
/// liste. L’encart partenaire, s’il est fourni, coupe la liste après la 2ᵉ
/// vidéo — jamais en bas d’un onglet vide ou d’une seule vidéo.
///
/// [embedded] : onglet de la barre du bas (pas de croix, marge sous la barre
/// flottante). Le lecteur est « plein » tant que l’onglet est visible ; caché,
/// la lecture continue dans le mini-lecteur.
class HomeVideosPage extends StatefulWidget {
  final String? initialVideoId;
  final bool embedded;

  /// Catalogue imposé (aperçus / tests) ; sinon le cache partagé.
  final List<VideoModel>? videos;

  /// Shorts imposés ; `null` : chargés seulement hors catalogue imposé.
  final List<VideoModel>? shorts;
  final void Function(BuildContext context, List<VideoModel> shorts, int index)?
      onOpenShort;

  /// Encart sous la fiche de la vidéo (quiz-tombola en direct).
  final Widget? topSlot;

  /// Encart partenaire, dans la liste après la 2ᵉ vidéo de l’onglet courant.
  /// Masqué s’il y a moins de deux vidéos.
  final Widget? footer;

  /// `null` : onglet Favoris si un compte est connecté.
  final bool? showFavorites;
  final Future<Set<String>> Function()? favoriteIdsLoader;
  final Future<String> Function(VideoModel video)? descriptionLoader;
  final HomeVideoImageBuilder? imageBuilder;

  /// `false` : jamais de lecture ni de session (aperçus / tests).
  final bool enablePlayer;
  final DvcrVideoSession? session;
  final DateTime? now;

  /// Remplace le lecteur (maquette) : chrome YouTube dessiné, sans WebView.
  final Widget? playerFacade;

  const HomeVideosPage({
    super.key,
    this.initialVideoId,
    this.embedded = false,
    this.videos,
    this.shorts,
    this.onOpenShort,
    this.topSlot,
    this.footer,
    this.showFavorites,
    this.favoriteIdsLoader,
    this.descriptionLoader,
    this.imageBuilder,
    this.enablePlayer = true,
    this.session,
    this.now,
    this.playerFacade,
  });

  @override
  State<HomeVideosPage> createState() => _HomeVideosPageState();
}

class _HomeVideosPageState extends State<HomeVideosPage> {
  static final Map<String, String> _descriptionCache = {};

  final _scroll = ScrollController();
  late Future<List<VideoModel>> _catalog = _loadCatalog();
  late Future<List<VideoModel>> _shorts = _loadShorts();
  late final bool _showFavorites = widget.showFavorites ?? _signedIn();

  List<VideoModel>? _catalogList;
  ValueListenable<bool>? _tickerMode;
  late bool _visible = !widget.embedded;
  bool _attached = false;

  VideoModel? _current;
  HomeVideoTab _tab = const HomeVideoTab(HomeVideoTab.allId, 'DVCR TV');
  Set<String> _favoriteIds = {};
  bool _favoritesLoaded = false;
  bool _descOpen = false;
  Future<String>? _description;

  static bool _signedIn() {
    try {
      return FavoritesService.currentUid != null;
    } catch (_) {
      return false;
    }
  }

  DvcrVideoSession get _session => widget.session ?? DvcrVideoSession.instance;
  bool get _live => widget.enablePlayer && (_session.embedPlayback || !kIsWeb);

  @override
  void initState() {
    super.initState();
    if (widget.embedded) {
      HomeVideosTabRequests.pending.addListener(_onTabRequest);
      if (widget.videos == null)
        unawaited(YoutubePlaylistService.maybeRequestSync());
    } else if (_live) {
      // Hors phase de build : le mini-lecteur de la coque écoute la session.
      _attached = true;
      scheduleMicrotask(_session.attachFull);
    }
    if (_showFavorites) unawaited(_loadFavorites());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.embedded) return;
    // Onglet caché (LazyTabStack) ou recouvert par une page : TickerMode coupé.
    final notifier = TickerMode.getNotifier(context);
    if (identical(notifier, _tickerMode)) return;
    _tickerMode?.removeListener(_onTickerMode);
    _tickerMode = notifier..addListener(_onTickerMode);
    _onTickerMode();
  }

  @override
  void dispose() {
    _tickerMode?.removeListener(_onTickerMode);
    if (widget.embedded) {
      HomeVideosTabRequests.pending.removeListener(_onTabRequest);
    }
    if (_live && _attached) scheduleMicrotask(_session.detachFull);
    _scroll.dispose();
    super.dispose();
  }

  void _onTickerMode() {
    final visible = _tickerMode?.value ?? true;
    if (visible == _visible) return;
    _visible = visible;
    // Notifié pendant le build de la coque : la session (écoutée par le
    // mini-lecteur) ne change qu’après.
    scheduleMicrotask(_applyVisibility);
  }

  void _applyVisibility() {
    if (!mounted) return;
    if (_visible) {
      if (_live) {
        _attached = true;
        _session.attachFull();
      }
      _adoptRequestOrSession();
    } else if (_live && _attached) {
      // Plein écran Chewie : route opaque par-dessus l’onglet, pas un départ.
      if (_session.chewie?.isFullScreen ?? false) return;
      _attached = false;
      _session.detachFull();
    }
  }

  void _onTabRequest() {
    if (_visible && HomeVideosTabRequests.pending.value != null) {
      scheduleMicrotask(_adoptRequestOrSession);
    }
  }

  /// Onglet (re)montré : vidéo demandée (« Nos vidéos », mini-lecteur) si
  /// besoin, sinon on suit la session sans relancer.
  void _adoptRequestOrSession() {
    final catalog = _catalogList;
    if (!mounted || catalog == null) return;
    final id = HomeVideosTabRequests.take();
    final playing = _live ? _session.video : null;
    if (id != null) {
      VideoModel? target;
      for (final v in catalog) {
        if (v.cleanId == id || v.id == id) {
          target = v;
          break;
        }
      }
      target ??= playing?.cleanId == id ? playing : null;
      if (target != null) {
        _select(target);
        return;
      }
    }
    if (playing != null && playing.cleanId != _current?.cleanId) {
      setState(() {
        _current = playing;
        _descOpen = false;
        _description = null;
      });
    }
  }

  Future<List<VideoModel>> _loadCatalog() async {
    List<VideoModel> pool;
    try {
      pool = widget.videos ?? await YoutubePlaylistService.getLatest();
    } catch (_) {
      pool = const [];
    }
    final catalog = homeVideoCatalog(pool);
    _catalogList = catalog;
    final playing = _live ? _session.video : null;
    final requested = widget.embedded ? HomeVideosTabRequests.take() : null;
    final id = requested ??
        widget.initialVideoId ??
        (widget.embedded ? playing?.cleanId : null);
    if (playing != null &&
        playing.cleanId == id &&
        !catalog.any((v) => v.cleanId == id)) {
      _current = playing;
    } else if (catalog.isNotEmpty) {
      _current = catalog[homeVideoStartIndex(catalog, id)];
    }
    // Miniature seule : pas de lecture tant que l’utilisateur n’a pas tapé.
    // Une autre vidéo déjà lancée est arrêtée, pour ne pas la continuer dessous.
    if (_live &&
        _current != null &&
        _session.video != null &&
        !_session.isCurrent(_current!) &&
        mounted &&
        _visible) {
      unawaited(_stopOtherPlayback());
    }
    return catalog;
  }

  Future<List<VideoModel>> _loadShorts() async {
    final given = widget.shorts;
    if (given != null) return homeShortsFeed(given);
    if (widget.videos != null) return const [];
    try {
      return homeShortsFeed(await YoutubePlaylistService.getShorts());
    } catch (_) {
      return const [];
    }
  }

  /// Tirer pour actualiser : delta Firestore + Shorts complets, sans
  /// interrompre la lecture.
  Future<void> _refresh() async {
    if (widget.videos != null) return;
    List<VideoModel> catalog;
    try {
      catalog =
          homeVideoCatalog(await YoutubePlaylistService.refreshIncremental());
    } catch (_) {
      return;
    }
    List<VideoModel>? shorts;
    try {
      shorts = homeShortsFeed(
        await YoutubePlaylistService.getShorts(preferComplete: true),
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _catalogList = catalog;
      _catalog = Future.value(catalog);
      if (shorts != null) _shorts = Future.value(shorts);
      if (_current == null && catalog.isNotEmpty) _current = catalog.first;
    });
  }

  void _openShort(List<VideoModel> shorts, int index) {
    final custom = widget.onOpenShort;
    if (custom != null) {
      custom(context, shorts, index);
    } else {
      unawaited(openHomeShortsViewer(context, shorts, index));
    }
  }

  /// Lecture unique (pas d’écoute permanente) des favoris vidéo.
  Future<void> _loadFavorites() async {
    Set<String> ids;
    try {
      final loader = widget.favoriteIdsLoader;
      if (loader != null) {
        ids = await loader();
      } else {
        final all = await FavoritesService.watchAll().first;
        ids = {
          for (final f in all)
            if (f.type == FavoriteType.video) ...[
              f.itemId,
              if ((f.data['youtubeId'] ?? '').toString().isNotEmpty)
                f.data['youtubeId'].toString(),
            ],
        };
      }
    } catch (_) {
      ids = {};
    }
    if (!mounted) return;
    setState(() {
      _favoriteIds = ids;
      _favoritesLoaded = true;
    });
  }

  bool _isFavorite(VideoModel v) =>
      _favoriteIds.contains(v.id) || _favoriteIds.contains(v.cleanId);

  Future<void> _toggleFavorite(VideoModel v) async {
    final was = _isFavorite(v);
    setState(() {
      if (was) {
        _favoriteIds = {..._favoriteIds}
          ..remove(v.id)
          ..remove(v.cleanId);
      } else {
        _favoriteIds = {..._favoriteIds, v.id, v.cleanId};
      }
    });
    if (widget.favoriteIdsLoader != null) return;
    try {
      await FavoritesService.toggle(
        type: FavoriteType.video,
        itemId: v.id,
        title: v.title,
        subtitle: v.category,
        imageUrl: v.youtubeThumbnail,
        routeHint: 'video',
        extra: {
          'youtubeId': v.cleanId,
          'duration': v.duration,
          'date': v.date.toIso8601String(),
        },
      );
    } catch (_) {}
  }

  /// La vidéo affichée n’est pas celle qui joue : on coupe, sans quitter
  /// la page. Le mini-lecteur ne reste que si l’utilisateur a lancé.
  Future<void> _stopOtherPlayback() async {
    final previous = _session.video;
    if (previous == null) return;
    await _session.releaseIfCurrent(previous);
    if (!mounted || !_visible || !_live) return;
    _attached = true;
    _session.attachFull();
  }

  void _select(VideoModel v) {
    if (v.cleanId != _current?.cleanId) {
      setState(() {
        _current = v;
        _descOpen = false;
        _description = null;
      });
      // Nouvelle vignette, sans lancer. L’ancienne lecture s’arrête.
      if (_live && _session.video != null && !_session.isCurrent(v)) {
        unawaited(_stopOtherPlayback());
      }
    }
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleDescription(VideoModel v) {
    setState(() {
      _descOpen = !_descOpen;
      if (_descOpen) _description ??= _fetchDescription(v);
    });
  }

  Future<String> _fetchDescription(VideoModel v) async {
    final loader = widget.descriptionLoader;
    if (loader != null) return loader(v);
    final cached = _descriptionCache[v.cleanId];
    if (cached != null) return cached;
    try {
      final text = await fetchYoutubeDescription(v.cleanId);
      _descriptionCache[v.cleanId] = text;
      return text;
    } catch (_) {
      return '';
    }
  }

  DateTime get _now => widget.now ?? DateTime.now();

  Widget _image(BuildContext context, VideoModel v, Size size) {
    final custom = widget.imageBuilder;
    if (custom != null) return custom(context, v, size);
    return DvcrNetworkImage(
      v.youtubeThumbnail,
      fit: BoxFit.cover,
      cacheWidth: dvcrImageCacheWidth(context, size.width, max: 1280),
      errorBuilder: (_, __, ___) => HomeShelfAssetImage(
        'assets/images/JOURDEMATCH.jpg',
        size: size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomeTheme.scaffold,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _PageHeader(
              onClose: widget.embedded
                  ? null
                  : () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: FutureBuilder<List<VideoModel>>(
                future: _catalog,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(color: homeGreen),
                    );
                  }
                  final catalog = snap.data ?? const <VideoModel>[];
                  final current = _current;
                  final Widget body;
                  if (catalog.isEmpty || current == null) {
                    body = RefreshIndicator(
                      color: homeGreenBright,
                      backgroundColor: HomeTheme.surface,
                      onRefresh: _refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          _EmptyState(
                            text: 'Les vidéos DVCR TV sont indisponibles pour '
                                'le moment. Tire pour actualiser.',
                          ),
                        ],
                      ),
                    );
                  } else {
                    body = _content(context, catalog, current);
                  }
                  return Stack(
                    children: [
                      body,
                      if (!widget.embedded) _bottomFade(context),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Marge de fin : sous la barre flottante (onglet) ou la barre gestuelle.
  double _tail(BuildContext context) => widget.embedded
      ? MainShellInsets.tabScrollTail(context, extra: 24)
      : 32 + MediaQuery.paddingOf(context).bottom;

  Widget _shortImage(BuildContext context, VideoModel v, Size size) {
    final custom = widget.imageBuilder;
    if (custom != null) return custom(context, v, size);
    // Vignette 16:9 recadrée en 9:16 : décoder selon la hauteur affichée.
    return DvcrNetworkImage(
      v.youtubeThumbnail,
      fit: BoxFit.cover,
      cacheWidth: dvcrImageCacheWidth(context, size.height * 16 / 9, max: 960),
      errorBuilder: (_, __, ___) => const ColoredBox(color: homeGreenDeep),
    );
  }

  /// Fondu ivoire sous la barre gestuelle système : le texte qui défile
  /// dessous ne se mélange pas au trait de navigation.
  Widget _bottomFade(BuildContext context) {
    final h = MediaQuery.paddingOf(context).bottom + 18;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: h,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                HomeTheme.scaffold.withAlpha(0),
                HomeTheme.scaffold.withAlpha(235),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<VideoModel> catalog,
    VideoModel current,
  ) {
    final tabs = homeVideoTabs(catalog, showFavorites: _showFavorites);
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final list = homeVideosForTab(catalog, tab, favoriteIds: _favoriteIds);
    final banner = widget.footer;
    final width = MediaQuery.sizeOf(context).width;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxH = constraints.maxHeight;
        final tall = maxH.isFinite && maxH >= width;
        final idealH = width * 9 / 16;
        // Fenêtre haute (téléphone, ou tablette tenue à la verticale) :
        // bande 16:9 pleine largeur. Le rétrécissement centré est réservé
        // à une fenêtre large, sinon l’image flotte entre deux bandes noires.
        final playerH = tall
            ? (idealH <= maxH ? idealH : maxH)
            : (maxH.isFinite && idealH >= maxH * 0.46 ? maxH * 0.46 : idealH);
        final playerW = tall ? width : playerH * 16 / 9;
        return Column(
          children: [
            ColoredBox(
              color: const Color(0xFF000000),
              child: SizedBox(
                height: playerH,
                width: width,
                child: Center(
                  child: SizedBox(
                    width: playerW,
                    height: playerH,
                    child: widget.playerFacade ??
                        HomeVideoInlinePlayer(
                          key: ValueKey(current.cleanId),
                          video: current,
                          enabled: widget.enablePlayer,
                          session: widget.session,
                          poster: _image(
                            context,
                            current,
                            Size(playerW, playerH),
                          ),
                        ),
                  ),
                ),
              ),
            ),
            const ColoredBox(
              color: homeGold,
              child: SizedBox(height: 2, width: double.infinity),
            ),
            _nowPlayingLine(current),
            _chipBar(tabs, tab),
            Expanded(
              child: Padding(
                // Le viewport s’arrête au-dessus de la barre flottante.
                padding: EdgeInsets.only(bottom: _tail(context)),
                child: RefreshIndicator(
                  color: homeGreenBright,
                  backgroundColor: HomeTheme.surface,
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: _details(current)),
                      if (widget.topSlot != null)
                        SliverToBoxAdapter(child: widget.topSlot),
                      if (list.isEmpty)
                        // 0 vidéo : pas d’encart (évite la bannière sous un Favoris vide).
                        SliverToBoxAdapter(
                          child: _EmptyState(
                            text: tab.isFavorites
                                ? (_favoritesLoaded
                                    ? 'Aucune vidéo en favori. Touche l’étoile sous le '
                                        'titre pour en ajouter.'
                                    : 'Chargement de tes favoris…')
                                : 'Aucune vidéo dans cette catégorie.',
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.only(top: 6),
                          sliver: SliverList.builder(
                            // Encart après la 2ᵉ vidéo (homeVideoPartnerBannerRow).
                            itemCount: homeVideoListRowCount(
                              list.length,
                              hasPartnerBanner: banner != null,
                            ),
                            itemBuilder: (context, i) {
                              final videoIndex = homeVideoIndexForRow(
                                i,
                                list.length,
                                hasPartnerBanner: banner != null,
                              );
                              if (videoIndex == null) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: banner!,
                                );
                              }
                              final v = list[videoIndex];
                              return HomeVideoRow(
                                image:
                                    _image(context, v, HomeVideoRow.thumbSize),
                                title: v.title,
                                dateLabel: homeVideoDateLabel(v.date, _now),
                                duration: v.duration,
                                playing: v.cleanId == current.cleanId,
                                onTap: () => _select(v),
                              );
                            },
                          ),
                        ),
                      // Après la liste : le choix de vidéo reste sous le lecteur.
                      SliverToBoxAdapter(child: _shortsRail()),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Rail Shorts : sous la liste, pour laisser les puces et les vidéos
  /// juste sous le lecteur.
  Widget _shortsRail() {
    return FutureBuilder<List<VideoModel>>(
      future: _shorts,
      builder: (context, snap) {
        final shorts = snap.data ?? const <VideoModel>[];
        return HomeShortsRail(
          shorts: shorts,
          image: _shortImage,
          onOpen: (i) => _openShort(shorts, i),
        );
      },
    );
  }

  /// Filet « en lecture » épinglé sous le lecteur : une seule ligne.
  Widget _nowPlayingLine(VideoModel v) {
    return ColoredBox(
      color: HomeTheme.scaffold,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          HomeTheme.gutter,
          8,
          HomeTheme.gutter,
          8,
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: homeGreenBright,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'EN LECTURE',
              style: HomeType.kicker.copyWith(
                color: homeGreenBright,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                v.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: homeInk,
                ),
              ),
            ),
            TextButton(
              onPressed: () => openDvcrYoutubeWatch(v.cleanId),
              style: TextButton.styleFrom(
                foregroundColor: homeGreen,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Ouvrir',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pastilles de familles, juste sous le titre, avant la liste.
  Widget _chipBar(List<HomeVideoTab> tabs, HomeVideoTab tab) {
    return SizedBox(
      height: 52,
      child: ColoredBox(
        color: HomeTheme.scaffold,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            HomeTheme.gutter,
            8,
            HomeTheme.gutter,
            8,
          ),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                HomeVideoTabLabel(
                  tab: tabs[i],
                  selected: tabs[i] == tab,
                  onTap: () => setState(() => _tab = tabs[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _details(VideoModel v) {
    final tag = homeVideoFamily(v);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HomeTheme.gutter,
        16,
        HomeTheme.gutter,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeShelfTag(label: tag),
          const SizedBox(height: 9),
          Text(
            v.title.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.barlowCondensed(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 0.98,
              letterSpacing: 0.1,
              color: homeInk,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  homeVideoDateLabel(v.date, _now, published: true),
                  style: HomeType.kicker,
                ),
              ),
              if (_showFavorites)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _isFavorite(v) ? 'Retirer des favoris' : 'Favori',
                  onPressed: () => _toggleFavorite(v),
                  icon: Icon(
                    _isFavorite(v)
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 23,
                    color: _isFavorite(v) ? homeGold : homeMutedText,
                  ),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleDescription(v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    _descOpen ? 'Voir moins' : 'Voir plus…',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: homeGreen,
                    ),
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _descOpen
                ? FutureBuilder<String>(
                    future: _description,
                    builder: (context, snap) {
                      final done = snap.connectionState == ConnectionState.done;
                      final text = (snap.data ?? '').trim();
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            !done
                                ? 'Chargement de la description…'
                                : (text.isEmpty
                                    ? 'Pas de description pour cette vidéo.'
                                    : text),
                            style: HomeType.caption.copyWith(
                              color: homeText,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  /// `null` (onglet) : pas de chevron de fermeture.
  final VoidCallback? onClose;

  const _PageHeader({this.onClose});

  @override
  Widget build(BuildContext context) {
    final close = onClose;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HomeTheme.gutter,
        10,
        close == null ? HomeTheme.gutter : 8,
        10,
      ),
      child: Row(
        children: [
          const YoutubeLogo(height: 38),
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
                    'NOS CONTENUS',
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
          if (close != null)
            IconButton(
              tooltip: 'Fermer',
              onPressed: close,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 32,
                color: homeInk,
              ),
            ),
        ],
      ),
    );
  }
}

/// Habillage d’un onglet : chaque famille a son « logo » (couleur, graisse,
/// approche, inclinaison, pictogramme) et son filet toujours visible.
class HomeVideoTabSkin {
  final Color color;
  final IconData? icon;
  final bool youtube;
  final String label;
  final TextStyle style;

  /// Inclinaison façon italique (pas de Barlow italique embarquée).
  final double skew;

  const HomeVideoTabSkin({
    required this.color,
    required this.label,
    required this.style,
    this.icon,
    this.youtube = false,
    this.skew = 0,
  });

  static TextStyle _barlow(double size, FontWeight w, double spacing) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: w,
        letterSpacing: spacing,
        height: 1,
      );

  static HomeVideoTabSkin of(HomeVideoTab tab) {
    switch (tab.id) {
      case HomeVideoTab.allId:
        return HomeVideoTabSkin(
          color: homeInk,
          label: 'DVCR TV',
          youtube: true,
          skew: -0.2,
          style: _barlow(18, FontWeight.w900, 0.2),
        );
      case HomeVideoTab.favoritesId:
        return HomeVideoTabSkin(
          color: homeMutedText,
          label: 'Favoris',
          icon: Icons.star_rounded,
          skew: -0.2,
          style: _barlow(18, FontWeight.w800, 0.2),
        );
      case 'RÉSUMÉ':
        return HomeVideoTabSkin(
          color: homeGreenBright,
          label: 'RÉSUMÉS',
          icon: Icons.sports_soccer_rounded,
          skew: -0.22,
          style: _barlow(19, FontWeight.w900, -0.2),
        );
      case 'JOUR DE MATCH':
        return HomeVideoTabSkin(
          color: const Color(0xFF9E1B32),
          label: 'JOUR DE MATCH',
          icon: Icons.stadium_rounded,
          style: _barlow(16, FontWeight.w700, 2.2),
        );
      case 'INTERVIEW':
        return HomeVideoTabSkin(
          color: const Color(0xFF2F5D8A),
          label: 'INTERVIEWS',
          icon: Icons.mic_rounded,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            height: 1,
          ),
        );
      case 'ÉMISSION':
        return HomeVideoTabSkin(
          color: const Color(0xFF8C6A12),
          label: 'ÉMISSIONS',
          icon: Icons.live_tv_rounded,
          skew: -0.15,
          style: _barlow(18, FontWeight.w800, 0.8),
        );
      case 'DVCR FC':
        return HomeVideoTabSkin(
          color: homeGreen,
          label: 'DVCR FC',
          icon: Icons.shield_rounded,
          skew: -0.22,
          style: _barlow(19, FontWeight.w900, 0.4),
        );
      case 'COULISSES':
        return HomeVideoTabSkin(
          color: const Color(0xFFB0521A),
          label: 'COULISSES',
          icon: Icons.videocam_rounded,
          style: _barlow(16, FontWeight.w600, 3),
        );
      default:
        return HomeVideoTabSkin(
          color: homeInk,
          label: tab.label.toUpperCase(),
          style: _barlow(17, FontWeight.w800, 0.3),
        );
    }
  }
}

/// Pastille de famille : ivoire au repos, vert DVCR une fois choisie.
class HomeVideoTabLabel extends StatelessWidget {
  final HomeVideoTab tab;
  final bool selected;
  final VoidCallback onTap;

  const HomeVideoTabLabel({
    super.key,
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final skin = HomeVideoTabSkin.of(tab);
    final ink = selected ? Colors.white : homeInk;
    final iconColor = tab.isFavorites
        ? (selected ? homeGold : homeGold)
        : (selected ? Colors.white : skin.color);
    Widget label = Text(
      skin.label,
      maxLines: 1,
      style: skin.style.copyWith(color: ink, fontSize: 15),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          onTap();
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? homeGreen : homeSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? homeGreen : homeBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (skin.youtube) ...[
                const YoutubeLogo(height: 13),
                const SizedBox(width: 6),
              ] else if (skin.icon != null) ...[
                Icon(skin.icon, size: 15, color: iconColor),
                const SizedBox(width: 5),
              ],
              label,
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne de la liste : vignette 16:9 + durée, titre 2 lignes, date.
/// En cours : voile et filet vert (le libellé « EN LECTURE » est sous le lecteur).
class HomeVideoRow extends StatelessWidget {
  static const thumbSize = Size(148, 83.25);

  final Widget image;
  final String title;
  final String dateLabel;
  final String duration;
  final bool playing;
  final VoidCallback? onTap;

  const HomeVideoRow({
    super.key,
    required this.image,
    required this.title,
    required this.dateLabel,
    this.duration = '',
    this.playing = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final d = duration.trim();
    return Semantics(
      button: true,
      selected: playing,
      label: playing ? 'En lecture : $title' : title,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: playing ? homeGreen : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.fromSize(
                  size: thumbSize,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: homeSurfaceMuted),
                      image,
                      if (playing)
                        const ColoredBox(
                          color: Color(0x66062921),
                          child: Center(
                            child: Icon(
                              Icons.equalizer_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                      if (d.isNotEmpty && d != '0:00' && d != '00:00')
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD90A1C18),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              d,
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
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
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: playing ? FontWeight.w800 : FontWeight.w600,
                        height: 1.28,
                        color: homeText,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      dateLabel,
                      style: HomeType.kicker.copyWith(letterSpacing: 1.2),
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

class _EmptyState extends StatelessWidget {
  final String text;

  const _EmptyState({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HomeTheme.gutter + 8,
        36,
        HomeTheme.gutter + 8,
        36,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: HomeType.caption,
      ),
    );
  }
}
