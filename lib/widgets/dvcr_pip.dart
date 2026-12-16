import 'package:flutter/material.dart';

const _pipGreenDeep = Color(0xFF062921);
const _pipGold = Color(0xFFC8A436);

/// Coin occupé par le lecteur flottant — partagé vidéo / podcast pour qu’il
/// réapparaisse au même endroit.
class DvcrPipSpot {
  final bool right;

  /// Hauteur au-dessus de la position de repos (au-dessus de la barre).
  final double lift;

  const DvcrPipSpot({this.right = true, this.lift = 0});
}

/// Lecteur flottant façon PiP : vignette 16:9 + colonne de commandes,
/// au-dessus de la barre de navigation. Glisser pour le déplacer ; il se cale
/// à gauche ou à droite.
///
/// À monter dans le [Stack] du `MaterialApp.builder` (au-dessus du Navigator),
/// pas seulement dans la coque à onglets — sinon un salon / toute route
/// poussée sur le navigateur racine recouvre le PiP alors que l’audio continue.
class DvcrPipDock extends StatefulWidget {
  static final ValueNotifier<DvcrPipSpot> spot =
      ValueNotifier(const DvcrPipSpot());

  /// Marge basse publiée par [MainNavigation] (barre flottante visible ou non).
  static final ValueNotifier<double> shellNavClearance =
      ValueNotifier<double>(88);

  /// true = un overlay coque (ex. recherche globale) doit peindre au-dessus
  /// du PiP ; le lecteur reste monté (audio) mais n’est plus visible / cliquable.
  static final ValueNotifier<bool> shellSuppressFloating =
      ValueNotifier<bool>(false);

  final bool visible;
  final Widget child;

  /// Distance au bas de l’écran hors zone sûre (barre de nav + marge).
  final double navClearance;

  const DvcrPipDock({
    super.key,
    required this.visible,
    required this.child,
    this.navClearance = 88,
  });

  static const double edge = 12;

  @override
  State<DvcrPipDock> createState() => _DvcrPipDockState();
}

class _DvcrPipDockState extends State<DvcrPipDock> {
  Offset _drag = Offset.zero;
  bool _dragging = false;

  void _end(DragEndDetails d, Size screen, double cardW, DvcrPipSpot spot) {
    final restLeft = spot.right ? screen.width - DvcrPipDock.edge - cardW : DvcrPipDock.edge;
    final center = restLeft + _drag.dx + cardW / 2 + d.velocity.pixelsPerSecond.dx * 0.12;
    final maxLift = screen.height * 0.45;
    DvcrPipDock.spot.value = DvcrPipSpot(
      right: center > screen.width / 2,
      lift: (spot.lift - _drag.dy).clamp(0.0, maxLift),
    );
    setState(() {
      _drag = Offset.zero;
      _dragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screen = mq.size;
    return ValueListenableBuilder<DvcrPipSpot>(
      valueListenable: DvcrPipDock.spot,
      builder: (context, spot, _) {
        final bottom = mq.padding.bottom + widget.navClearance + spot.lift;
        return AnimatedPositioned(
          duration: _dragging ? Duration.zero : const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          bottom: bottom - _drag.dy,
          left: spot.right ? null : DvcrPipDock.edge + _drag.dx,
          right: spot.right ? DvcrPipDock.edge - _drag.dx : null,
          // Toujours monter [child] (même opaque à 0) : le lecteur YouTube DVCR
          // TV se reparent via GlobalKey page ↔ mini ; un SizedBox.shrink
          // détruisait la WebView et coupait la lecture au changement d’onglet.
          child: IgnorePointer(
            ignoring: !widget.visible,
            child: AnimatedSlide(
              offset: widget.visible ? Offset.zero : Offset(spot.right ? 0.4 : -0.4, 0),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: widget.visible ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: LayoutBuilder(
                  builder: (context, _) => GestureDetector(
                    onPanStart: widget.visible
                        ? (_) => setState(() => _dragging = true)
                        : null,
                    onPanUpdate: widget.visible
                        ? (d) => setState(() => _drag += d.delta)
                        : null,
                    onPanEnd: widget.visible
                        ? (d) {
                            final box =
                                context.findRenderObject() as RenderBox?;
                            _end(d, screen, box?.size.width ?? 0, spot);
                          }
                        : null,
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget _pipMedia(double width, double h, Widget media, Widget? bar) {
  return SizedBox(
    width: width,
    height: h,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        media,
        if (bar != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 3,
            child: ColoredBox(
              color: const Color(0x40FFFFFF),
              child: bar,
            ),
          ),
      ],
    ),
  );
}

class DvcrPipAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const DvcrPipAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// Carte du lecteur flottant : [media] 16:9 arrondi, fine barre de
/// progression or, colonne de commandes vert profond à droite.
class DvcrPipCard extends StatelessWidget {
  final Widget media;
  final List<DvcrPipAction> actions;
  final VoidCallback? onTap;
  final String semanticLabel;

  /// 0–1, ou `null` sans barre. [progressBar] remplace la barre calculée.
  final double? progress;
  final Widget? progressBar;
  final double width;

  /// Les touches sur la vidéo vont au lecteur (iframe), pas au tap « agrandir ».
  final bool passMediaPointers;

  const DvcrPipCard({
    super.key,
    required this.media,
    required this.actions,
    required this.semanticLabel,
    this.onTap,
    this.progress,
    this.progressBar,
    this.width = 204,
    this.passMediaPointers = false,
  });

  static const double controlsWidth = 40;
  static const double radius = 14;

  @override
  Widget build(BuildContext context) {
    final h = width * 9 / 16;
    final bar = progressBar ??
        (progress == null
            ? null
            : Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress!.clamp(0.0, 1.0),
                  child: const ColoredBox(color: _pipGold),
                ),
              ));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x47000000),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: width + controlsWidth,
          height: h,
          child: Row(
            children: [
              Semantics(
                button: onTap != null && !passMediaPointers,
                label: semanticLabel,
                child: passMediaPointers
                    ? _pipMedia(width, h, media, bar)
                    : GestureDetector(
                        onTap: onTap,
                        behavior: HitTestBehavior.opaque,
                        child: _pipMedia(width, h, media, bar),
                      ),
              ),
              Container(
                width: controlsWidth,
                height: h,
                decoration: const BoxDecoration(
                  color: Color(0xF2062921),
                  border: Border(
                    left: BorderSide(color: _pipGold, width: 1.5),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final a in actions)
                      Semantics(
                        button: true,
                        label: a.label,
                        child: GestureDetector(
                          onTap: a.onTap,
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            width: controlsWidth,
                            height: 32,
                            child: Icon(a.icon, size: 20, color: Colors.white),
                          ),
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

/// Fond d’un lecteur audio dans la carte : pochette bord à bord, voile vert,
/// étiquette et titre.
class DvcrPipAudioMedia extends StatelessWidget {
  final Widget artwork;
  final String kicker;
  final String title;
  final TextStyle titleStyle;
  final TextStyle kickerStyle;

  const DvcrPipAudioMedia({
    super.key,
    required this.artwork,
    required this.kicker,
    required this.title,
    required this.titleStyle,
    required this.kickerStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        artwork,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.15, 1],
              colors: [Color(0x1A062921), Color(0xE6062921)],
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 10,
          bottom: 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 9, color: _pipGold),
                  const SizedBox(width: 5),
                  Text(kicker, style: kickerStyle),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Couleur de fond quand la pochette manque.
const dvcrPipFallbackColor = _pipGreenDeep;
