import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:dvcr/features/home/domain/home_shorts.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shorts_widgets.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/services/android_runtime_profile.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/services/podcast_controller.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

Uri _youtubeShortUri(VideoModel v) =>
    Uri.parse('https://www.youtube.com/shorts/${v.cleanId}');

Future<void> _openOnYoutube(VideoModel v) async {
  try {
    await launchUrl(_youtubeShortUri(v), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Lecteur Shorts immersif (vidéo bord à bord, chrome flottant). Sur le
/// web : ouvre le Short sur YouTube. Le flux reste le lecteur natif
/// (pas une WebView) : pas de barre de navigateur.
Future<void> openHomeShortsViewer(
  BuildContext context,
  List<VideoModel> shorts,
  int index,
) async {
  if (shorts.isEmpty) return;
  final start = index.clamp(0, shorts.length - 1);
  if (kIsWeb) return _openOnYoutube(shorts[start]);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) =>
          HomeShortsViewer(shorts: shorts, initialIndex: start),
      transitionsBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.05),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Un Short = un lecteur ; jamais plus de deux en mémoire (le courant et,
/// hors appareils à faible RAM, le suivant préchargé).
class _ShortSlot {
  VideoPlayerController? controller;
  bool failed = false;
  bool disposed = false;

  bool get ready =>
      !disposed && (controller?.value.isInitialized ?? false) && !failed;

  void dispose() {
    disposed = true;
    final c = controller;
    controller = null;
    if (c != null) unawaited(c.dispose());
  }
}

class HomeShortsViewer extends StatefulWidget {
  final List<VideoModel> shorts;
  final int initialIndex;

  /// Résolution du flux (tests : URL locale) ; sinon flux muxé YouTube.
  final Future<Uri> Function(String youtubeId)? resolveStream;
  final HomeShortImageBuilder? imageBuilder;

  /// `false` : vignettes seules, aucun lecteur (aperçus).
  final bool enablePlayer;

  /// `null` : précharge le suivant sauf sur appareil à faible RAM.
  final bool? preloadNext;
  final DvcrVideoSession? session;
  final Future<void> Function()? pausePodcast;
  final DateTime? now;

  /// Filet de lecture figé (0–1) tant que le lecteur n’est pas prêt.
  /// Aperçus seulement : ignoré dès que la vidéo joue.
  final double? previewProgress;

  const HomeShortsViewer({
    super.key,
    required this.shorts,
    this.initialIndex = 0,
    this.resolveStream,
    this.imageBuilder,
    this.enablePlayer = true,
    this.preloadNext,
    this.session,
    this.pausePodcast,
    this.now,
    this.previewProgress,
  });

  @override
  State<HomeShortsViewer> createState() => _HomeShortsViewerState();
}

class _HomeShortsViewerState extends State<HomeShortsViewer>
    with WidgetsBindingObserver {
  late final PageController _pages;
  late int _index;
  final Map<int, _ShortSlot> _slots = {};
  bool _muted = false;
  bool _userPaused = false;

  bool get _preload => widget.preloadNext ?? !AndroidRuntimeProfile.lowRam;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.shorts.length - 1);
    _pages = PageController(initialPage: _index);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_silenceOtherMedia());
    if (widget.enablePlayer) _syncSlots();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _slots.values) {
      s.dispose();
    }
    _slots.clear();
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      final c = _slots[_index]?.controller;
      if (c != null && c.value.isPlaying) {
        unawaited(c.pause());
        setState(() => _userPaused = true);
      }
    }
  }

  /// Une seule bande-son : la vidéo DVCR TV se met en pause (position
  /// gardée), le podcast aussi.
  Future<void> _silenceOtherMedia() async {
    final session = widget.session ?? DvcrVideoSession.instance;
    try {
      await session.yieldToOtherPlayer();
    } catch (_) {}
    try {
      final pausePodcast = widget.pausePodcast;
      if (pausePodcast != null) {
        await pausePodcast();
      } else {
        final p = PodcastController.instance;
        if (p.isPlaying) await p.pause();
      }
    } catch (_) {}
  }

  void _syncSlots() {
    final keep = {
      _index,
      if (_preload && _index + 1 < widget.shorts.length) _index + 1,
    };
    for (final i in _slots.keys.toList()) {
      if (!keep.contains(i)) _slots.remove(i)!.dispose();
    }
    for (final i in keep) {
      if (!_slots.containsKey(i)) {
        final slot = _ShortSlot();
        _slots[i] = slot;
        unawaited(_load(i, slot));
      }
    }
    _applyPlayback();
  }

  Future<void> _load(int i, _ShortSlot slot) async {
    final resolve =
        widget.resolveStream ?? DvcrVideoSession.resolveYoutubeMuxed;
    try {
      final uri = await resolve(widget.shorts[i].cleanId);
      if (slot.disposed) return;
      final c = VideoPlayerController.networkUrl(uri);
      slot.controller = c;
      await c.initialize();
      if (slot.disposed) return;
      await c.setLooping(true);
      await c.setVolume(_muted ? 0 : 1);
    } catch (_) {
      if (slot.disposed) return;
      final c = slot.controller;
      slot.controller = null;
      if (c != null) unawaited(c.dispose());
      slot.failed = true;
    }
    if (!mounted || slot.disposed) return;
    setState(() {});
    _applyPlayback();
  }

  /// Seul le Short affiché joue ; le préchargé attend en pause au début.
  void _applyPlayback() {
    _slots.forEach((i, slot) {
      final c = slot.controller;
      if (!slot.ready || c == null) return;
      if (i == _index && !_userPaused) {
        if (!c.value.isPlaying) unawaited(c.play());
      } else if (c.value.isPlaying) {
        unawaited(c.pause());
      }
    });
  }

  void _onPageChanged(int i) {
    final prev = _slots[_index]?.controller;
    if (prev != null && prev.value.isInitialized) {
      unawaited(prev.seekTo(Duration.zero));
    }
    setState(() {
      _index = i;
      _userPaused = false;
    });
    HapticFeedback.selectionClick();
    if (widget.enablePlayer) _syncSlots();
  }

  void _togglePause() {
    final slot = _slots[_index];
    if (slot == null || !slot.ready) return;
    setState(() => _userPaused = !_userPaused);
    _applyPlayback();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    for (final s in _slots.values) {
      final c = s.controller;
      if (s.ready && c != null) unawaited(c.setVolume(_muted ? 0 : 1));
    }
  }

  Widget _poster(BuildContext context, VideoModel v, Size size) {
    final custom = widget.imageBuilder;
    if (custom != null) return custom(context, v, size);
    // Vignette YouTube 16:9 recadrée en 9:16 : décoder selon la hauteur.
    return DvcrNetworkImage(
      v.youtubeThumbnail,
      fit: BoxFit.cover,
      cacheWidth: dvcrImageCacheWidth(context, size.height * 16 / 9, max: 1280),
      errorBuilder: (_, __, ___) => const ColoredBox(color: homeGreenDeep),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final now = widget.now ?? DateTime.now();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF070908),
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              scrollDirection: Axis.vertical,
              scrollBehavior: _QuietScroll(),
              itemCount: widget.shorts.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, i) => _ShortPage(
                short: widget.shorts[i],
                slot: _slots[i],
                active: i == _index,
                paused: i == _index && _userPaused,
                showSpinner: widget.enablePlayer,
                meta: homeShortOverlayMeta(
                    widget.shorts[i].date, now, widget.shorts[i].views),
                previewProgress: i == _index ? widget.previewProgress : null,
                poster: (size) => _poster(context, widget.shorts[i], size),
                onTap: _togglePause,
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: pad.top + 72,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x59000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: pad.top + 8,
              left: 14,
              child: _GlassButton(
                icon: Icons.close_rounded,
                label: 'Fermer les Shorts',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
            Positioned(
              top: pad.top + 8,
              right: 14,
              child: _GlassButton(
                icon:
                    _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                label: _muted ? 'Activer le son' : 'Couper le son',
                onTap: _toggleMute,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pas de halo de sur-défilement : le glissement reste un fondu de page.
class _QuietScroll extends ScrollBehavior {
  const _QuietScroll();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

/// Pastille verre : ferme / son, sans barre de titre.
class _GlassButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _GlassButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final blur = !AndroidRuntimeProfile.lowRam;
    final disc = Material(
      color: blur ? const Color(0xB3101410) : const Color(0xE6101410),
      shape: const CircleBorder(
        side: BorderSide(color: Color(0x99C8A436)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: blur
          ? ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: disc,
              ),
            )
          : disc,
    );
  }
}

class _ShortPage extends StatelessWidget {
  final VideoModel short;
  final _ShortSlot? slot;
  final bool active;
  final bool paused;
  final bool showSpinner;
  final String meta;
  final double? previewProgress;
  final Widget Function(Size size) poster;
  final VoidCallback onTap;

  const _ShortPage({
    required this.short,
    required this.slot,
    required this.active,
    required this.paused,
    required this.showSpinner,
    required this.meta,
    required this.previewProgress,
    required this.poster,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = slot;
    final c = s?.controller;
    final ready = s != null && s.ready && c != null;
    final failed = s?.failed ?? false;
    final pad = MediaQuery.paddingOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          final veilH = (size.height * 0.32).clamp(180.0, 320.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              const SizedBox.expand(),
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFF070908)),
              ),
              if (!ready)
                Center(
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: poster(size),
                  ),
                ),
              if (ready)
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: c.value.size.width > 0 ? c.value.size.width : 9,
                    height: c.value.size.height > 0 ? c.value.size.height : 16,
                    child: VideoPlayer(c),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: veilH,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, 0.45, 1],
                        colors: [
                          Color(0x00000000),
                          Color(0x99000000),
                          Color(0xE6070908),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                bottom: pad.bottom + 28,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'DVCR',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                          color: homeGold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        short.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 0.98,
                          letterSpacing: -0.2,
                          color: Colors.white,
                          shadows: const [
                            Shadow(
                              color: Color(0x99000000),
                              blurRadius: 18,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 18,
                            height: 2,
                            color: homeGold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                                color: const Color(0xD6FFFFFF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: pad.bottom,
                child: _Playhead(
                  controller: ready ? c : null,
                  preview: ready ? null : previewProgress,
                ),
              ),
              if (active && showSpinner && !ready && !failed)
                const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      color: homeGold,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
              if (failed)
                Center(
                  child: _YoutubeFallback(onTap: () => _openOnYoutube(short)),
                ),
              IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: paused && ready ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    child: AnimatedScale(
                      scale: paused && ready ? 1 : 0.9,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: const _PauseMark(),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PauseMark extends StatelessWidget {
  const _PauseMark();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xCC101410),
        border: Border.all(color: homeGold, width: 1.4),
      ),
      child: const SizedBox(
        width: 68,
        height: 68,
        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
      ),
    );
  }
}

/// Filet 2 px : lecture réelle, ou fraction figée en aperçu.
class _Playhead extends StatelessWidget {
  final VideoPlayerController? controller;
  final double? preview;

  const _Playhead({this.controller, this.preview});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c != null) {
      return ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: c,
        builder: (_, value, __) {
          final total = value.duration.inMilliseconds;
          final fraction = total <= 0
              ? 0.0
              : (value.position.inMilliseconds / total).clamp(0.0, 1.0);
          return _PlayheadTrack(fraction: fraction);
        },
      );
    }
    final still = preview;
    if (still == null) return const SizedBox.shrink();
    return _PlayheadTrack(fraction: still.clamp(0.0, 1.0));
  }
}

class _PlayheadTrack extends StatelessWidget {
  final double fraction;

  const _PlayheadTrack({required this.fraction});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      width: double.infinity,
      child: ColoredBox(
        color: const Color(0x40FFFFFF),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fraction,
          heightFactor: 1,
          child: const ColoredBox(color: homeGold),
        ),
      ),
    );
  }
}

class _YoutubeFallback extends StatelessWidget {
  final VoidCallback onTap;

  const _YoutubeFallback({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xE6062921),
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.play_arrow_rounded, size: 22, color: homeGold),
              const SizedBox(width: 6),
              Text(
                'Regarder sur YouTube',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
