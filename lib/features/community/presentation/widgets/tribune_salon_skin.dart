import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Habillage d’un salon : même langage que les onglets DVCR TV (couleur,
/// graisse, approche, inclinaison, pictogramme), déduit du nom du salon.
class TribuneSalonSkin {
  /// Filet, pastille, pictogramme.
  final Color color;

  /// Texte du nom : [color] assombri quand elle est trop claire sur ivoire.
  final Color ink;
  final IconData icon;
  final String label;
  final TextStyle style;

  /// Inclinaison façon italique (pas de Barlow italique embarquée).
  final double skew;

  const TribuneSalonSkin({
    required this.color,
    required this.ink,
    required this.icon,
    required this.label,
    required this.style,
    this.skew = 0,
  });

  static TextStyle _barlow(double size, FontWeight w, double spacing) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: w,
        letterSpacing: spacing,
        height: 1,
      );

  static const _goldInk = Color(0xFF8A6A18);

  static TribuneSalonSkin of(String name, {bool adherentsOnly = false}) {
    final label = name.trim().toUpperCase();
    final n = name.toLowerCase();
    bool has(List<String> keys) => keys.any(n.contains);

    if (adherentsOnly || has(['adhérent', 'adherent'])) {
      return TribuneSalonSkin(
        color: homeGold,
        ink: homeInk,
        icon: Icons.workspace_premium_rounded,
        label: label,
        skew: -0.18,
        style: _barlow(20, FontWeight.w900, 0.6),
      );
    }
    if (has(['coupe'])) {
      return TribuneSalonSkin(
        color: dvcrCompetitionColor(HomeCompetitionTone.cup),
        ink: const Color(0xFF9E1B32),
        icon: Icons.emoji_events_rounded,
        label: label,
        style: _barlow(18, FontWeight.w700, 2),
      );
    }
    if (has(['réserve', 'reserve', 'régional 2', 'regional 2', 'r2'])) {
      return TribuneSalonSkin(
        color: dvcrCompetitionColor(HomeCompetitionTone.r2),
        ink: _goldInk,
        icon: Icons.shield_outlined,
        label: label,
        skew: -0.15,
        style: _barlow(20, FontWeight.w800, 0.8),
      );
    }
    if (has(['homiris', 'régional 1', 'regional 1', 'r1', 'match'])) {
      return TribuneSalonSkin(
        color: homeGreenBright,
        ink: homeGreenBright,
        icon: Icons.stadium_rounded,
        label: label,
        skew: -0.22,
        style: _barlow(21, FontWeight.w900, -0.2),
      );
    }
    if (has(['mercato', 'transfert'])) {
      return TribuneSalonSkin(
        color: const Color(0xFF2F5D8A),
        ink: const Color(0xFF2F5D8A),
        icon: Icons.swap_horiz_rounded,
        label: label,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.8,
          height: 1,
        ),
      );
    }
    if (has(['émission', 'emission', 'podcast', 'direct'])) {
      return TribuneSalonSkin(
        color: const Color(0xFFB0521A),
        ink: const Color(0xFFB0521A),
        icon: Icons.mic_rounded,
        label: label,
        skew: -0.15,
        style: _barlow(20, FontWeight.w800, 0.8),
      );
    }
    if (has(['général', 'general'])) {
      return TribuneSalonSkin(
        color: homeGreen,
        ink: homeGreen,
        icon: Icons.forum_rounded,
        label: label,
        skew: -0.2,
        style: _barlow(22, FontWeight.w900, 0.2),
      );
    }
    return TribuneSalonSkin(
      color: homeInk,
      ink: homeInk,
      icon: Icons.tag_rounded,
      label: label,
      style: _barlow(20, FontWeight.w800, 0.4),
    );
  }
}

/// Nom du salon en « logo » : pictogramme + nom stylé, filet coloré dessous.
class TribuneSalonWordmark extends StatelessWidget {
  final TribuneSalonSkin skin;
  final double scale;
  final bool showRule;
  final Color? inkOverride;

  /// Filet et pictogramme, si le texte est repeint (photo sombre).
  final Color? accent;

  const TribuneSalonWordmark({
    super.key,
    required this.skin,
    this.scale = 1,
    this.showRule = true,
    this.inkOverride,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final ink = inkOverride ?? skin.ink;
    final mark = accent ?? skin.color;
    Widget label = Text(
      skin.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: skin.style.copyWith(
        color: ink,
        fontSize: (skin.style.fontSize ?? 18) * scale,
      ),
    );
    if (skin.skew != 0) {
      label = Transform(
        transform: Matrix4.skewX(skin.skew),
        alignment: Alignment.centerLeft,
        child: label,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(skin.icon, size: 16 * scale, color: mark),
            SizedBox(width: 6 * scale),
            Flexible(child: label),
          ],
        ),
        if (showRule) ...[
          SizedBox(height: 6 * scale),
          Container(
            height: 3,
            width: 52 * scale,
            margin: EdgeInsets.only(left: 22 * scale),
            decoration: BoxDecoration(
              color: mark,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ],
    );
  }
}

/// Bandeau d’un salon ouvert : ivoire, flèche retour, wordmark coloré.
class TribuneRoomBar extends StatelessWidget {
  final String roomName;
  final double topPad;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool compact;
  final Color? lineColor;

  const TribuneRoomBar({
    super.key,
    required this.roomName,
    this.topPad = 0,
    this.onBack,
    this.trailing,
    this.compact = false,
    this.lineColor,
  });

  @override
  Widget build(BuildContext context) {
    final skin = TribuneSalonSkin.of(roomName);
    return ColoredBox(
      color: homeBg,
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, topPad + 4, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (onBack != null)
                  IconButton(
                    tooltip: 'Retour',
                    onPressed: onBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: homeInk,
                    ),
                  )
                else
                  const SizedBox(width: 12),
                Image.asset(
                  'assets/images/logo dvcr.png',
                  height: compact ? 28 : 34,
                  filterQuality: FilterQuality.medium,
                ),
                const SizedBox(width: 8),
                Expanded(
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
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.15,
                            height: 1,
                            color: homeGreenBright,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      TribuneSalonWordmark(
                        skin: skin,
                        scale: compact ? 0.85 : 1,
                        accent: skin.color,
                        showRule: false,
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing!,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Container(height: 3, color: lineColor ?? skin.color),
          ],
        ),
      ),
    );
  }
}
