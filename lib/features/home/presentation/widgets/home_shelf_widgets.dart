import 'dart:async';

import 'package:dvcr/services/android_runtime_profile.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'home_palette.dart';
import 'home_theme.dart';
import 'home_type.dart';

/// Bas de l’Accueil — rayons « L’univers DVCR » / « Nos vidéos » / podcast /
/// résultats. Structure M8 (titres condensés + →, images bord à bord),
/// identité DVCR (ivoire, vert, filet or).
abstract final class HomeShelfStyle {
  static const double radius = 18;
  static const double duoGap = 14;
  static const double sectionGap = 30;

  static TextStyle get header => GoogleFonts.barlowCondensed(
        fontSize: 23,
        fontWeight: FontWeight.w900,
        height: 1,
        letterSpacing: 0.3,
        color: homeInk,
      );

  static TextStyle get tileTitle => GoogleFonts.barlowCondensed(
        fontSize: 31,
        fontWeight: FontWeight.w900,
        height: 0.92,
        letterSpacing: 0.2,
        color: Colors.white,
      );

  static TextStyle get cardTitle => GoogleFonts.barlowCondensed(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        height: 1.02,
        letterSpacing: 0.2,
        color: Colors.white,
      );

  static TextStyle get tag => GoogleFonts.inter(
        fontSize: 9,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        height: 1.1,
        color: Colors.white,
      );
}

/// Titre de rayon : MAJUSCULES condensées, → qui ouvre l’écran complet.
class HomeShelfHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const HomeShelfHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      HomeTheme.gutter,
      0,
      HomeTheme.gutter,
      10,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final sub = subtitle?.trim() ?? '';
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title.toUpperCase(), style: HomeShelfStyle.header),
              ),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.meta,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        if (onTap != null) ...[
          const SizedBox(width: 6),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 22,
            color: HomeTheme.green,
          ),
        ],
      ],
    );
    return Semantics(
      header: true,
      button: onTap != null,
      label: title,
      child: Padding(
        padding: padding,
        child: onTap == null
            ? row
            : GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: row,
              ),
      ),
    );
  }
}

/// Deux rayons côte à côte (M8 « L’univers » | « Nos vidéos »).
/// Sans colonne droite, la gauche prend toute la largeur en paysage.
class HomeShelfDuo extends StatelessWidget {
  final Widget leftHeader;
  final Widget leftTile;
  final Widget? rightHeader;
  final Widget? rightTile;

  const HomeShelfDuo({
    super.key,
    required this.leftHeader,
    required this.leftTile,
    this.rightHeader,
    this.rightTile,
  });

  /// Hauteur des tuiles portrait pour une largeur d’écran donnée.
  static double tileHeightFor(double screenWidth) {
    final colW =
        (screenWidth - HomeTheme.gutter * 2 - HomeShelfStyle.duoGap) / 2;
    return (colW * 1.25).clamp(180.0, 280.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final inner = c.maxWidth - HomeTheme.gutter * 2;
        final solo = rightHeader == null || rightTile == null;
        Widget column(Widget header, Widget tile, double w, double h) =>
            SizedBox(
              width: w,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [header, SizedBox(height: h, child: tile)],
              ),
            );
        if (solo) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            child: column(leftHeader, leftTile, inner, inner * 0.62),
          );
        }
        final colW = (inner - HomeShelfStyle.duoGap) / 2;
        final h = tileHeightFor(c.maxWidth);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              column(leftHeader, leftTile, colW, h),
              const SizedBox(width: HomeShelfStyle.duoGap),
              column(rightHeader!, rightTile!, colW, h),
            ],
          ),
        );
      },
    );
  }
}

/// Tuile qui empile ses pages verticalement, points à droite (M8).
/// N’affiche qu’une page à la fois (+ la sortante pendant 420 ms) : une
/// seule image décodée, léger sur Android low-RAM.
class HomeShelfPager extends StatefulWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Défile seul, en boucle, tant que la tuile est à l’écran et l’app au
  /// premier plan. Une seule image affichée : OK aussi en low-RAM.
  final bool autoAdvance;
  final Duration interval;

  /// Décalage du premier défilement — deux tuiles voisines ne basculent
  /// pas en même temps.
  final Duration phase;

  /// Page [index] affichée — sert à préchauffer la voisine.
  final ValueChanged<int>? onPageShown;

  static const Duration transition = Duration(milliseconds: 600);

  const HomeShelfPager({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.autoAdvance = true,
    this.interval = const Duration(seconds: 5),
    this.phase = Duration.zero,
    this.onPageShown,
  });

  @override
  State<HomeShelfPager> createState() => _HomeShelfPagerState();
}

class _HomeShelfPagerState extends State<HomeShelfPager>
    with WidgetsBindingObserver {
  int _index = 0;
  int _dir = 1;
  Timer? _timer;
  bool _touching = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule(widget.interval + widget.phase);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.itemCount > 0) widget.onPageShown?.call(_index);
    });
  }

  @override
  void didUpdateWidget(covariant HomeShelfPager old) {
    super.didUpdateWidget(old);
    if (_index >= widget.itemCount) _index = 0;
    if (old.autoAdvance != widget.autoAdvance ||
        old.itemCount != widget.itemCount ||
        old.interval != widget.interval) {
      _schedule();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  bool get _canRun =>
      widget.autoAdvance && widget.itemCount > 1 && !_touching && _foreground;

  void _schedule([Duration? delay]) {
    _timer?.cancel();
    _timer = null;
    if (!_canRun) return;
    _timer = Timer(delay ?? widget.interval, _tick);
  }

  bool get _onScreen {
    if (!TickerMode.of(context)) return false;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
    final top = ro.localToGlobal(Offset.zero).dy;
    final screenH = MediaQuery.sizeOf(context).height;
    return top < screenH && top + ro.size.height > 0;
  }

  void _tick() {
    if (!mounted) return;
    // Hors écran : on ne bascule pas, on retente au prochain intervalle.
    if (_onScreen) _go(_index + 1, reschedule: false);
    _schedule();
  }

  void _go(int target, {bool reschedule = true}) {
    final n = widget.itemCount;
    if (n < 2) return;
    final next = ((target % n) + n) % n;
    if (next == _index) return;
    setState(() {
      _dir = target > _index ? 1 : -1;
      _index = next;
    });
    widget.onPageShown?.call(next);
    if (reschedule) _schedule();
  }

  void _setTouching(bool v) {
    if (_touching == v) return;
    _touching = v;
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.itemCount;
    if (n == 0) return const SizedBox.shrink();
    final current = _index.clamp(0, n - 1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(HomeShelfStyle.radius),
      child: Listener(
        onPointerDown: (_) => _setTouching(true),
        onPointerUp: (_) => _setTouching(false),
        onPointerCancel: (_) => _setTouching(false),
        child: GestureDetector(
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -120) _go(current + 1);
            if (v > 120) _go(current - 1);
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: homeGreenDeep),
              AnimatedSwitcher(
                duration: HomeShelfPager.transition,
                switchInCurve: Curves.easeInOutCubic,
                switchOutCurve: Curves.easeInOutCubic,
                layoutBuilder: (cur, prev) => Stack(
                  fit: StackFit.expand,
                  children: [...prev, if (cur != null) cur],
                ),
                transitionBuilder: (child, anim) {
                  final incoming = child.key == ValueKey<int>(current);
                  final from = Offset(0, incoming ? _dir * 1.0 : -_dir * 1.0);
                  return SlideTransition(
                    position:
                        Tween(begin: from, end: Offset.zero).animate(anim),
                    child: child,
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(current),
                  child: widget.itemBuilder(context, current),
                ),
              ),
              if (n > 1)
                Positioned(
                  right: 4,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _PagerDots(count: n, index: current, onTap: _go),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PagerDots extends StatelessWidget {
  final int count;
  final int index;
  final ValueChanged<int> onTap;

  const _PagerDots({
    required this.count,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == index,
            label: 'Page ${i + 1} sur $count',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: 5,
                  height: i == index ? 16 : 5,
                  decoration: BoxDecoration(
                    color: i == index ? homeGold : Colors.white.withAlpha(150),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Photo locale bord à bord, décodée à la taille affichée (pas la source).
class HomeShelfAssetImage extends StatelessWidget {
  final String asset;
  final Size size;
  final Alignment alignment;

  const HomeShelfAssetImage(
    this.asset, {
    super.key,
    required this.size,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cap = AndroidRuntimeProfile.lowRam ? 720 : 1440;
    final portrait = size.height >= size.width;
    final px =
        ((portrait ? size.height : size.width) * dpr).round().clamp(64, cap);
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      cacheHeight: portrait ? px : null,
      cacheWidth: portrait ? null : px,
      filterQuality: FilterQuality.low,
      errorBuilder: (_, __, ___) => const ColoredBox(color: homeGreenDeep),
    );
  }
}

/// Voile bas → haut commun aux tuiles photo.
class _PhotoVeil extends StatelessWidget {
  const _PhotoVeil();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.28, 0.62, 1.0],
          colors: [Color(0x000A1C18), Color(0x8C0A1C18), Color(0xEB062921)],
        ),
      ),
    );
  }
}

/// Une page de « L’univers DVCR » : photo bord à bord, grand titre.
class HomeUniversTile extends StatelessWidget {
  final Widget image;
  final String kicker;
  final String title;
  final String? caption;
  final VoidCallback? onTap;

  const HomeUniversTile({
    super.key,
    required this.image,
    required this.kicker,
    required this.title,
    this.caption,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cap = caption?.trim() ?? '';
    return Semantics(
      button: onTap != null,
      label: '$kicker, $title',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            const _PhotoVeil(),
            Positioned(
              left: 14,
              right: 22,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 22, height: 2, color: homeGold),
                  const SizedBox(height: 7),
                  Text(
                    kicker.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.kickerOnPhoto.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HomeShelfStyle.tileTitle,
                  ),
                  if (cap.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      cap,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: Colors.white.withAlpha(205),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une vidéo de « Nos vidéos » : vignette bord à bord, étiquette, titre 2 l.
class HomeVideoShelfCard extends StatelessWidget {
  final Widget image;
  final String tag;
  final String title;
  final String duration;
  final Widget? progress;
  final VoidCallback? onTap;

  const HomeVideoShelfCard({
    super.key,
    required this.image,
    required this.tag,
    required this.title,
    this.duration = '',
    this.progress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final d = duration.trim();
    return Semantics(
      button: onTap != null,
      label: 'Vidéo $tag : $title',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            const _PhotoVeil(),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(46),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withAlpha(150)),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
            if (d.isNotEmpty && d != '0:00')
              Positioned(
                top: 12,
                left: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0A1C18),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    d,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 22,
              bottom: 13,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  HomeShelfTag(label: tag),
                  const SizedBox(height: 7),
                  Text(
                    title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HomeShelfStyle.cardTitle,
                  ),
                ],
              ),
            ),
            if (progress != null)
              Positioned(left: 0, right: 0, bottom: 0, child: progress!),
          ],
        ),
      ),
    );
  }
}

/// Étiquette de catégorie : vert DVCR, liseré or.
class HomeShelfTag extends StatelessWidget {
  final String label;

  const HomeShelfTag({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: homeGreen,
        border: Border(left: BorderSide(color: homeGold, width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
        child: Text(label.toUpperCase(), style: HomeShelfStyle.tag),
      ),
    );
  }
}

/// Entrée de l’univers — partagée par la tuile et la feuille « Tout voir ».
class HomeUniversCard {
  final String id;

  /// [size] = taille logique affichée, pour décoder à la bonne résolution.
  final Widget Function(BuildContext context, Size size) image;
  final String kicker;
  final String title;
  final String? caption;
  final VoidCallback onTap;

  const HomeUniversCard({
    required this.id,
    required this.image,
    required this.kicker,
    required this.title,
    required this.onTap,
    this.caption,
  });
}

/// Feuille ouverte par la → de « L’univers DVCR » : toutes les entrées.
class HomeUniversSheetBody extends StatelessWidget {
  final List<HomeUniversCard> cards;
  final ValueChanged<HomeUniversCard> onPick;

  const HomeUniversSheetBody({
    super.key,
    required this.cards,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(0, 10, 0, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: HomeTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const HomeShelfHeader(title: 'L’univers DVCR'),
          for (final c in cards)
            InkWell(
              onTap: () => onPick(c),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: HomeTheme.gutter,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: c.image(context, const Size(58, 58)),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.kicker.toUpperCase(),
                            style: HomeType.kicker.copyWith(
                              color: HomeTheme.greenBright,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            c.title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HomeType.title.copyWith(fontSize: 21),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: HomeTheme.green,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
