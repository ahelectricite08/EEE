import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:holo_card/holo_card.dart';

import '../../services/app_settings_service.dart';
import '../../widgets/hub_hero_photo.dart';
import 'pack_stade_tcg_engine.dart';

/// DA dark stade — fond Sedan, accent vert néon (comme avant).
const kTcgBg = Color(0xFF04150F);
const kTcgBgMid = Color(0xFF062921); // Sedan deep
const kTcgSurface = Color(0xFF0A4438); // vert Sedan — fonds
const kTcgGreenDeep = Color(0xFF0A4438);
const kTcgGreen = Color(0xFFE8FF6B); // vert néon CTAs
const kTcgRed = Color(0xFFBA203C);
const kTcgGold = Color(0xFFC8A436);
const kTcgIvory = Color(0xFFF4F0E6);
const kTcgMuted = Color(0xFF8A9A92);
/// Accent punch = vert néon sur fond Sedan.
const kTcgAccent = Color(0xFFE8FF6B);

abstract final class TcgChrome {
  static const packFront = 'assets/images/tcg/pack_front.png';
  static const cardBack = 'assets/images/tcg/card_back_dvcr.png';
  static const headerStade = 'assets/images/tcg/header_stade.jpg';
  static const cardFrame = 'assets/images/tcg/card_frame.jpg';
  static const foil = 'assets/images/tcg/foil_texture.jpg';

  static String artFor(String id) => switch (id) {
        'cam_dvcr' => 'assets/images/tcg/card_rare_sedan.png',
        'tribune' => 'assets/images/tcg/card_common_marionne.png',
        'buteur' => 'assets/images/tcg/card_epic_neuvillette.png',
        'xi_legend' => 'assets/images/tcg/card_legend_cdf7.png',
        'micro_radio' => 'assets/images/tcg/card_rare_bogny.png',
        'capitaine' => 'assets/images/thibaultetflo.jpg',
        'carton_vert' => 'assets/images/tcg/card_common_halloween.png',
        'nuit_stade' => 'assets/images/tcg/card_legend_cdf8.png',
        'replay_tv' => 'assets/images/tcg/card_rare_cdf_christo.png',
        'drapeau' => 'assets/images/tcg/card_common_thionville.png',
        'lamblot' => 'assets/images/tcg/card_common_lamblot.png',
        'reims2' => 'assets/images/tcg/card_legend_reims2.png',
        'adam' => 'assets/images/tcg/card_common_adam.png',
        'masson' => 'assets/images/tcg/card_common_masson.png',
        _ => 'assets/images/fondcard.png',
      };

  static Color rarityColor(TcgRarity r) => switch (r) {
        TcgRarity.common => const Color(0xFFB8C0BC),
        TcgRarity.rare => const Color(0xFF4DA3E0),
        TcgRarity.epic => kTcgRed,
        TcgRarity.legendary => kTcgGold,
      };

  static String setCode(String id) {
    final i = tcgCatalog.indexWhere((c) => c.id == id);
    final n = (i < 0 ? 0 : i) + 1;
    final total = tcgCatalog.length;
    return '${n.toString().padLeft(3, '0')}/${total.toString().padLeft(3, '0')}';
  }

  static HoloEffect holoFor(TcgRarity r) => switch (r) {
        TcgRarity.common => HoloEffect.chrome,
        TcgRarity.rare => HoloEffect.aurora,
        TcgRarity.epic => HoloEffect.custom(
            colors: const [
              Color(0xFFBA203C),
              Color(0xFFFF6B8A),
              Color(0xFFF4F0E6),
              kTcgGreen,
            ],
            bandDensity: 3.4,
            sparkle: 0.55,
          ),
        TcgRarity.legendary => HoloEffect.gold,
      };

  static int rarityStars(TcgRarity r) => switch (r) {
        TcgRarity.common => 1,
        TcgRarity.rare => 2,
        TcgRarity.epic => 3,
        TcgRarity.legendary => 5,
      };
}

/// Signature visuelle rareté (étoiles + label coloré).
class TcgRaritySignature extends StatelessWidget {
  final TcgRarity rarity;
  final bool large;

  const TcgRaritySignature({
    super.key,
    required this.rarity,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = TcgChrome.rarityColor(rarity);
    final stars = TcgChrome.rarityStars(rarity);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Icon(
                i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                size: large ? 22 : 14,
                color: i < stars ? color : kTcgMuted.withValues(alpha: 0.35),
              ),
          ],
        ),
        SizedBox(height: large ? 6 : 3),
        Text(
          rarity.label.toUpperCase(),
          style: GoogleFonts.barlowCondensed(
            fontSize: large ? 28 : 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.4,
            color: color,
            shadows: [
              Shadow(color: color.withValues(alpha: 0.55), blurRadius: 14),
            ],
          ),
        ),
      ],
    );
  }
}

TextStyle tcgDisplay({double size = 36, Color color = kTcgIvory}) =>
    GoogleFonts.barlowCondensed(
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 0.98,
      letterSpacing: -0.4,
      color: color,
    );

TextStyle tcgKicker({Color color = kTcgGold}) => GoogleFonts.inter(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.8,
      color: color,
    );

/// Bouton slanted façon GentleMates.
class TcgSlantCta extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final Color? color;

  const TcgSlantCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary
        ? (color ?? kTcgAccent)
        : const Color(0xFF2A2F2C);
    // Néon clair → texte noir ; fond sombre → ivoire.
    final bgLum = bg.computeLuminance();
    final fg = primary
        ? (bgLum > 0.45 ? const Color(0xFF0A1C18) : kTcgIvory)
        : kTcgIvory;
    final enabled = onPressed != null;

    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(-0.18),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          elevation: primary ? 8 : 0,
          shadowColor: bg.withValues(alpha: 0.55),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 52,
              child: Center(
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.skewX(0.18),
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      fontSize: 13,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TcgPrimaryCta extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color foreground;

  const TcgPrimaryCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = kTcgAccent,
    this.foreground = Colors.black,
  });

  @override
  Widget build(BuildContext context) {
    return TcgSlantCta(
      label: label,
      onPressed: onPressed,
      primary: true,
      color: color,
    );
  }
}

class TcgGhostCta extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const TcgGhostCta({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TcgSlantCta(
      label: label,
      onPressed: onPressed,
      primary: false,
    );
  }
}

/// Bloom soft autour d’une carte (capture reveal GM).
class TcgCardBloom extends StatelessWidget {
  final Widget child;
  final Color glow;
  final double intensity;

  const TcgCardBloom({
    super.key,
    required this.child,
    this.glow = Colors.white,
    this.intensity = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.35 * intensity),
            blurRadius: 48,
            spreadRadius: 4,
          ),
          BoxShadow(
            color: glow.withValues(alpha: 0.18 * intensity),
            blurRadius: 90,
            spreadRadius: 18,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Wrap holo tilt + foil (contour inclus dans le child → suit le tilt).
class TcgHoloWrap extends StatelessWidget {
  final Widget child;
  final TcgRarity rarity;
  final bool enabled;
  final BorderRadius borderRadius;

  const TcgHoloWrap({
    super.key,
    required this.child,
    required this.rarity,
    this.enabled = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return HoloCard(
      effect: TcgChrome.holoFor(rarity),
      borderRadius: borderRadius,
      glareIntensity: rarity.index >= TcgRarity.epic.index ? 0.75 : 0.45,
      foilIntensity: rarity.index >= TcgRarity.rare.index ? 0.7 : 0.35,
      maxTiltAngle: 0.28,
      idleAnimation: true,
      enableGyroscope: true,
      child: child,
    );
  }
}

/// Même photo que le hero accueil (HubHeroSlot.home).
class TcgAtmosphereHeader extends StatelessWidget {
  final double height;
  const TcgAtmosphereHeader({super.key, this.height = 130});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          HubHeroPhoto(
            slot: HubHeroSlot.home,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.2),
            fallbackAsset: 'assets/images/IMG_0842.JPG',
            cacheWidth: (MediaQuery.sizeOf(context).width *
                    MediaQuery.devicePixelRatioOf(context))
                .round()
                .clamp(160, 1440),
            filterQuality: FilterQuality.low,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x22000000),
                  Color(0xFF050806),
                ],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'DVCR',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 8,
                    color: kTcgIvory,
                    shadows: const [
                      Shadow(color: Colors.black87, blurRadius: 12),
                    ],
                  ),
                ),
                Text(
                  'SAISON 2026-2027 · TCG',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.8,
                    color: kTcgIvory.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TcgPremiumStage extends StatefulWidget {
  final Widget child;
  final bool intense;
  const TcgPremiumStage({super.key, required this.child, this.intense = false});

  @override
  State<TcgPremiumStage> createState() => _TcgPremiumStageState();
}

class _TcgPremiumStageState extends State<TcgPremiumStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        final breathe = 0.96 + 0.04 * math.sin(t * math.pi * 2);
        return Stack(
          alignment: Alignment.center,
          children: [
            IgnorePointer(
              child: CustomPaint(
                size: Size(
                  widget.intense ? 360 : 300,
                  widget.intense ? 360 : 300,
                ),
                painter: _StageAuraPainter(
                  progress: t,
                  intense: widget.intense,
                ),
              ),
            ),
            Transform.scale(scale: breathe, child: child),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _StageAuraPainter extends CustomPainter {
  final double progress;
  final bool intense;
  _StageAuraPainter({required this.progress, required this.intense});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final base = size.shortestSide * 0.42;
    canvas.drawCircle(
      c,
      base * 1.2,
      Paint()
        ..color = kTcgRed.withValues(alpha: intense ? 0.28 : 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 42),
    );
    canvas.drawCircle(
      c,
      base * 0.95,
      Paint()
        ..color = kTcgGreen.withValues(alpha: intense ? 0.45 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 32),
    );
  }

  @override
  bool shouldRepaint(covariant _StageAuraPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.intense != intense;
}

/// Pack PNG brut — pas d’overlay foil qui déforme l’art.
class TcgPackVisual extends StatelessWidget {
  final Animation<double>? pulse;
  final VoidCallback? onTap;
  final double width;
  final double dragOffset;
  final bool hero;
  /// 0..1 — déchirure gauche → droite.
  final double tearProgress;

  const TcgPackVisual({
    super.key,
    this.pulse,
    this.onTap,
    this.width = 220,
    this.dragOffset = 0,
    this.hero = false,
    this.tearProgress = 0,
  });

  @override
  Widget build(BuildContext context) {
    final anim = pulse;
    Widget image = Image.asset(
      TcgChrome.packFront,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/tcg/pack_front.jpg',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const ColoredBox(color: kTcgSurface),
      ),
    );

    // Ratio réel du booster user (864×1152).
    Widget pack = AspectRatio(
      aspectRatio: 864 / 1152,
      child: tearProgress <= 0.001
          ? image
          : _PokemonPackOpen(
              tear: tearProgress.clamp(0.0, 1.0),
              child: image,
            ),
    );

    if (anim != null) {
      pack = AnimatedBuilder(
        animation: anim,
        builder: (context, child) {
          final raw = anim.value;
          final t = Curves.easeInOutCubic.transform(raw);
          final shake = math.sin(t * math.pi * 10) * (1 - t) * 8;
          return Transform.translate(
            offset: Offset(shake + t * 24, -t * 6),
            child: Opacity(
              opacity: (1 - t * 0.35).clamp(0.0, 1.0),
              child: _shadow(child!, hero ? 0.7 : 0.4),
            ),
          );
        },
        child: pack,
      );
    } else {
      pack = _shadow(pack, hero ? 0.55 : 0.35);
    }

    return SizedBox(
      width: width,
      child: GestureDetector(onTap: onTap, child: pack),
    );
  }

  Widget _shadow(Widget child, double intensity) {
    // Pas de radius / clip — le PNG a déjà la forme du booster.
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5 * intensity),
            blurRadius: 26,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Ouverture façon booster Pokémon :
/// 1) déchirure L→R du scellé haut
/// 2) rabat qui se soulève en perspective
/// 3) cartes qui sortent du sachet
class _PokemonPackOpen extends StatelessWidget {
  final double tear;
  final Widget child;
  const _PokemonPackOpen({required this.tear, required this.child});

  @override
  Widget build(BuildContext context) {
    // Phases — rip visible dès le début du geste.
    final seal = Curves.easeOut.transform((tear / 0.32).clamp(0.0, 1.0));
    final flap = Curves.easeOutCubic.transform(
      ((tear - 0.18) / 0.50).clamp(0.0, 1.0),
    );
    final cardsOut = Curves.easeOutBack.transform(
      ((tear - 0.36) / 0.64).clamp(0.0, 1.0),
    );
    final packCollapse = Curves.easeIn.transform(
      ((tear - 0.58) / 0.42).clamp(0.0, 1.0),
    );

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final sealY = h * 0.155; // zone crimp / scellé haut
        final ripX = (w * seal).clamp(0.0, w);
        final mouthOpen = sealY + flap * 18;

        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            // ——— Cartes qui sortent par la bouche du sachet ———
            if (cardsOut > 0.01)
              ClipRect(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: List.generate(4, (i) {
                    final t = cardsOut;
                    final stagger = (t - i * 0.08).clamp(0.0, 1.0);
                    final lift = stagger * (70 + i * 48);
                    final spread = (i - 1.5) * 14.0 * stagger;
                    final tilt = (i - 1.5) * 0.12 * stagger;
                    final cardW = w * 0.58;
                    final cardH = cardW * (340 / 230);
                    return Positioned(
                      left: (w - cardW) / 2 + spread,
                      top: mouthOpen + 8 - lift,
                      width: cardW,
                      height: cardH,
                      child: Transform.rotate(
                        angle: tilt,
                        child: Opacity(
                          opacity: (stagger * 1.2).clamp(0.0, 1.0),
                          child: IgnorePointer(
                            child: TcgCardBack(width: cardW, height: cardH),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),

            // ——— Corps du pack (tout sauf le rabat qui se soulève) ———
            Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateZ(packCollapse * 0.06)
                ..scaleByDouble(
                  1 + packCollapse * 0.04,
                  1 - packCollapse * 0.18,
                  1,
                  1,
                )
                ..translateByDouble(
                  packCollapse * 8,
                  packCollapse * 28,
                  0,
                  1,
                ),
              child: Opacity(
                opacity: (1 - packCollapse * 0.55).clamp(0.0, 1.0),
                child: ClipPath(
                  clipper: _PackBodyClipper(
                    sealY: sealY,
                    flap: flap,
                    ripX: ripX,
                    seal: seal,
                  ),
                  child: child,
                ),
              ),
            ),

            // ——— Partie intacte du scellé (droite) tant que rip incomplète ———
            if (seal < 0.98)
              ClipRect(
                clipper: _PackIntactTopClipper(
                  sealY: sealY,
                  ripX: ripX,
                ),
                child: child,
              ),

            // ——— Rabat déchiré qui se soulève (gauche → puis tout) ———
            if (seal > 0.01)
              Transform(
                alignment: Alignment(0, (sealY / h) * 2 - 1),
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.003)
                  ..rotateX(-flap * 1.35)
                  ..translateByDouble(0, -flap * 18, flap * 24, 1),
                child: Opacity(
                  opacity: (1 - flap * 0.35 - packCollapse * 0.5)
                      .clamp(0.0, 1.0),
                  child: ClipPath(
                    clipper: _PackTornFlapClipper(
                      sealY: sealY,
                      ripX: ripX,
                      seal: seal,
                      flap: flap,
                    ),
                    child: child,
                  ),
                ),
              ),

            // ——— Ligne de déchirure dentelée L→R ———
            if (seal > 0.015 && seal < 0.995)
              Positioned(
                left: 0,
                top: sealY - 12,
                width: ripX,
                height: 24,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SealRipPainter(progress: seal),
                  ),
                ),
              ),

            // ——— Front de rip (flash blanc) ———
            if (seal > 0.02 && seal < 0.97)
              Positioned(
                left: ripX - 3,
                top: sealY - 16,
                width: 6,
                height: 32,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: 0.95),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.65),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),

            // ——— Ombre intérieure sous le rabat ouvert ———
            if (flap > 0.08)
              Positioned(
                left: w * 0.06,
                right: w * 0.06,
                top: sealY - 2,
                height: 22 * flap,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.55 * flap),
                          Colors.black.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Haut intact à droite du rip (pas encore déchiré).
class _PackIntactTopClipper extends CustomClipper<Rect> {
  final double sealY;
  final double ripX;
  _PackIntactTopClipper({required this.sealY, required this.ripX});

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(ripX, 0, size.width, sealY + 2);

  @override
  bool shouldReclip(covariant _PackIntactTopClipper old) =>
      old.ripX != ripX || old.sealY != sealY;
}

/// Rabat déjà déchiré — se soulève ; bord droit dentelé.
class _PackTornFlapClipper extends CustomClipper<Path> {
  final double sealY;
  final double ripX;
  final double seal;
  final double flap;
  _PackTornFlapClipper({
    required this.sealY,
    required this.ripX,
    required this.seal,
    required this.flap,
  });

  @override
  Path getClip(Size size) {
    final right = seal < 0.98 ? ripX.clamp(8.0, size.width) : size.width;
    final bottom = sealY + 6 + flap * 4;
    final path = Path()..moveTo(0, 0);
    path.lineTo(right, 0);
    // Bord de déchirure dentelé vertical sur le front du rip
    const steps = 10;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final y = bottom * t;
      final jag = math.sin(i * 2.1) * 3.5 + (i.isEven ? 2.0 : -1.5);
      path.lineTo(right - jag * (1 - seal * 0.3), y);
    }
    path.lineTo(0, bottom);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _PackTornFlapClipper old) =>
      old.ripX != ripX ||
      old.sealY != sealY ||
      old.seal != seal ||
      old.flap != flap;
}

class _PackBodyClipper extends CustomClipper<Path> {
  final double sealY;
  final double flap;
  final double ripX;
  final double seal;
  _PackBodyClipper({
    required this.sealY,
    required this.flap,
    required this.ripX,
    required this.seal,
  });

  @override
  Path getClip(Size size) {
    // Bouche qui s’ouvre : le haut du corps descend un peu sous le scellé.
    final top = sealY - 2 + flap * 10;
    final path = Path()
      ..addRect(Rect.fromLTRB(0, top, size.width, size.height));
    return path;
  }

  @override
  bool shouldReclip(covariant _PackBodyClipper old) =>
      old.sealY != sealY ||
      old.flap != flap ||
      old.ripX != ripX ||
      old.seal != seal;
}

class _SealRipPainter extends CustomPainter {
  final double progress;
  _SealRipPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height * 0.5);
    const steps = 42;
    for (var i = 1; i <= steps; i++) {
      final x = size.width * (i / steps);
      final jag = math.sin(i * 1.85) * 4.2 + (i.isEven ? 2.4 : -2.4);
      path.lineTo(x, size.height * 0.5 + jag);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    // Ombre rip
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
  }

  @override
  bool shouldRepaint(covariant _SealRipPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Hint animé : glisse L → R.
class TcgSwipeTearHint extends StatelessWidget {
  final double tear;
  const TcgSwipeTearHint({super.key, required this.tear});

  @override
  Widget build(BuildContext context) {
    if (tear > 0.08) {
      return Text(
        '${(tear * 100).round()}%  ·  continue jusqu’au bout',
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: kTcgAccent,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'GLISSE POUR DÉCHIRER LE SCELLÉ',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            color: kTcgIvory,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.touch_app_rounded, color: kTcgMuted, size: 22),
            const SizedBox(width: 8),
            Icon(Icons.arrow_right_alt_rounded, color: kTcgGreen, size: 28),
            Icon(Icons.arrow_right_alt_rounded, color: kTcgGreen.withValues(alpha: 0.55), size: 28),
            Icon(Icons.arrow_right_alt_rounded, color: kTcgGreen.withValues(alpha: 0.25), size: 28),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Comme un vrai booster — sachet qui s’ouvre, cartes qui sortent',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: kTcgMuted,
          ),
        ),
      ],
    );
  }
}

/// Dos de carte (asset + stack offset).
class TcgCardBack extends StatelessWidget {
  final double width;
  final double height;

  const TcgCardBack({super.key, this.width = 230, this.height = 340});

  static const _radius = 18.0;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(_radius);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: ColoredBox(
          // Fond sous le PNG transparent (arrière sans fond).
          color: const Color(0xFF061510),
          child: Image.asset(
            TcgChrome.cardBack,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Image.asset(
              'assets/images/tcg/card_back_dvcr.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: kTcgBgMid,
                alignment: Alignment.center,
                child: Text('DVCR', style: tcgDisplay(size: 42)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TcgCardBackStack extends StatelessWidget {
  const TcgCardBackStack({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      height: 360,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-14, 10),
            child: Transform.rotate(
              angle: -0.06,
              child: Opacity(
                opacity: 0.55,
                child: TcgCardBack(width: 210, height: 312),
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(12, 6),
            child: Transform.rotate(
              angle: 0.05,
              child: Opacity(
                opacity: 0.75,
                child: TcgCardBack(width: 218, height: 324),
              ),
            ),
          ),
          const TcgCardBack(),
        ],
      ),
    );
  }
}

/// Carte TCG façon GentleMates : bandeau titre + art + type + n°.
class TcgCardVisual extends StatelessWidget {
  final TcgCardDef def;
  final bool large;
  final bool locked;
  final bool isNew;
  final String? dateLabel;
  final int? count;
  final int dust;
  final Animation<double>? foilAnim;
  final bool compact;
  final bool holo;

  const TcgCardVisual({
    super.key,
    required this.def,
    this.large = false,
    this.locked = false,
    this.isNew = false,
    this.dateLabel,
    this.count,
    this.dust = 0,
    this.foilAnim,
    this.compact = false,
    this.holo = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = TcgChrome.rarityColor(def.rarity);
    final code = TcgChrome.setCode(def.id);
    final w = large ? 248.0 : null;
    final h = large ? 368.0 : null;
    // Coins bien fermés — radius unique, bordure HORS du clip.
    final radius = BorderRadius.circular(large ? 18.0 : 14.0);

    final borderW = locked
        ? 1.4
        : switch (def.rarity) {
            TcgRarity.common => large ? 1.8 : 1.4,
            TcgRarity.rare => large ? 2.6 : 1.8,
            TcgRarity.epic => large ? 3.0 : 2.2,
            TcgRarity.legendary => large ? 3.4 : 2.4,
          };

    final borderColor =
        locked ? kTcgMuted.withValues(alpha: 0.25) : color;

    Widget face = ColoredBox(
      color: const Color(0xFF1A1E1C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title banner
          Container(
            color: Colors.black,
            padding: EdgeInsets.fromLTRB(
              large ? 12 : 8,
              large ? 10 : 7,
              large ? 12 : 8,
              large ? 8 : 6,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    locked ? '??????????' : def.title.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: large ? 14 : 10,
                      fontWeight: FontWeight.w700,
                      color: kTcgIvory,
                    ),
                  ),
                ),
                if (!locked)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < TcgChrome.rarityStars(def.rarity); i++)
                        Icon(
                          Icons.star_rounded,
                          size: large ? 12 : 9,
                          color: color,
                        ),
                    ],
                  ),
              ],
            ),
          ),
          // Art
          Expanded(
            flex: 7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (locked)
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.2, 0.2, 0.2, 0, 0,
                      0.2, 0.2, 0.2, 0, 0,
                      0.2, 0.2, 0.2, 0, 0,
                      0, 0, 0, 1, 0,
                    ]),
                    child: Image.asset(
                      TcgChrome.artFor(def.id),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: kTcgSurface),
                    ),
                  )
                else
                  Image.asset(
                    TcgChrome.artFor(def.id),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const ColoredBox(color: kTcgSurface),
                  ),
                if (isNew)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.skewX(-0.2),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        color: kTcgAccent,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.skewX(0.2),
                          child: Text(
                            'NOUVELLE',
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (count != null && count! > 1)
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '×$count',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: kTcgIvory,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Type strip
          Container(
            color: const Color(0xFF2A2F2C),
            padding: EdgeInsets.symmetric(
              horizontal: large ? 12 : 8,
              vertical: large ? 7 : 5,
            ),
            child: Row(
              children: [
                Text(
                  locked ? '???' : 'Affiche',
                  style: GoogleFonts.inter(
                    fontSize: large ? 11 : 9,
                    fontWeight: FontWeight.w600,
                    color: kTcgMuted,
                  ),
                ),
                const Spacer(),
                Text(
                  locked ? '—' : def.rarity.label,
                  style: GoogleFonts.inter(
                    fontSize: large ? 12 : 10,
                    fontWeight: FontWeight.w800,
                    color: locked ? kTcgMuted : color,
                  ),
                ),
              ],
            ),
          ),
          // Footer
          if (!compact)
            Container(
              color: const Color(0xFF151916),
              padding: EdgeInsets.fromLTRB(
                large ? 12 : 8,
                large ? 8 : 6,
                large ? 12 : 8,
                large ? 10 : 7,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      code,
                      style: GoogleFonts.inter(
                        fontSize: large ? 11 : 9,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      locked ? 'Manquante' : def.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: GoogleFonts.inter(
                        fontSize: large ? 10 : 8,
                        fontWeight: FontWeight.w600,
                        color: kTcgMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    // Face + contour dans le même stack → le cadre suit le tilt holo.
    Widget card = SizedBox(
      width: w,
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: radius,
            clipBehavior: Clip.antiAliasWithSaveLayer,
            child: face,
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: borderColor, width: borderW),
              ),
            ),
          ),
        ],
      ),
    );

    if (holo && !locked && def.rarity.index >= TcgRarity.rare.index) {
      card = TcgHoloWrap(
        rarity: def.rarity,
        borderRadius: radius,
        child: card,
      );
    }

    card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: locked
            ? null
            : [
                BoxShadow(
                  color: color.withValues(
                    alpha: switch (def.rarity) {
                      TcgRarity.common => 0.12,
                      TcgRarity.rare => 0.28,
                      TcgRarity.epic => 0.4,
                      TcgRarity.legendary => 0.55,
                    },
                  ),
                  blurRadius: switch (def.rarity) {
                    TcgRarity.common => 8,
                    TcgRarity.rare => 18,
                    TcgRarity.epic => 28,
                    TcgRarity.legendary => 40,
                  },
                  spreadRadius: def.rarity == TcgRarity.legendary ? 2 : 0,
                ),
              ],
      ),
      child: card,
    );

    if (large && !locked) {
      final bloom = switch (def.rarity) {
        TcgRarity.common => 0.45,
        TcgRarity.rare => 0.9,
        TcgRarity.epic => 1.2,
        TcgRarity.legendary => 1.55,
      };
      card = TcgCardBloom(glow: color, intensity: bloom, child: card);
    }

    return card;
  }
}

class TcgRevealBurst extends StatelessWidget {
  final Animation<double> animation;
  final Color color;

  const TcgRevealBurst({
    super.key,
    required this.animation,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return CustomPaint(
          painter: _RaysPainter(progress: animation.value, color: color),
          size: Size.infinite,
        );
      },
    );
  }
}

class _RaysPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RaysPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.01) return;
    final c = Offset(size.width / 2, size.height * 0.42);
    final fade = (1 - progress).clamp(0.0, 1.0);
    canvas.drawCircle(
      c,
      30 + progress * 180,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.2 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 36),
    );
    canvas.drawCircle(
      c,
      40 + progress * 140,
      Paint()..color = color.withValues(alpha: 0.25 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant _RaysPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class TcgOpenFlash extends StatelessWidget {
  final Animation<double> animation;
  const TcgOpenFlash({super.key, required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) {
        final t = animation.value;
        if (t < 0.55) return const SizedBox.shrink();
        final flash =
            Curves.easeOut.transform(((t - 0.55) / 0.45).clamp(0.0, 1.0));
        final opacity = flash < 0.5 ? flash * 2 : (1 - flash) * 1.2;
        return IgnorePointer(
          child: ColoredBox(
            color: Colors.white.withValues(alpha: opacity.clamp(0.0, 0.55)),
          ),
        );
      },
    );
  }
}
