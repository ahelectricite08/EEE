import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Habillage d’un onglet « logo » (façon onglets de jeux M8, identité DVCR) :
/// couleur propre, graisse / approche / inclinaison, pictogramme optionnel.
class DvcrWordmarkSkin {
  final Color color;
  final String label;
  final TextStyle style;
  final IconData? icon;

  /// Couleur du pictogramme si différente du libellé (ex. étoile or).
  final Color? iconColor;

  /// Inclinaison façon italique (pas de Barlow italique embarquée).
  final double skew;

  const DvcrWordmarkSkin({
    required this.color,
    required this.label,
    required this.style,
    this.icon,
    this.iconColor,
    this.skew = 0,
  });

  static TextStyle barlow(double size, FontWeight weight, double spacing) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: 1,
      );

  static TextStyle inter(double size, FontWeight weight, double spacing) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: 1,
      );
}

/// Onglet : libellé stylisé + filet coloré toujours visible (atténué au repos,
/// plein et plus épais une fois choisi).
class DvcrWordmarkTab extends StatelessWidget {
  final DvcrWordmarkSkin skin;
  final bool selected;
  final VoidCallback onTap;

  const DvcrWordmarkTab({
    super.key,
    required this.skin,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = selected ? skin.color : skin.color.withAlpha(165);
    final iconInk = skin.iconColor == null
        ? ink
        : (selected ? skin.iconColor! : skin.iconColor!.withAlpha(190));
    Widget label = Text(
      skin.label,
      maxLines: 1,
      style: skin.style.copyWith(color: ink),
    );
    if (skin.skew != 0) {
      label = Transform(
        transform: Matrix4.skewX(skin.skew),
        alignment: Alignment.center,
        child: label,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: skin.label,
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.only(bottom: 9),
              margin: EdgeInsets.only(bottom: selected ? 0 : 1.5),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? skin.color : skin.color.withAlpha(70),
                    width: selected ? 3.5 : 2,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (skin.icon != null) ...[
                    Icon(skin.icon, size: 16, color: iconInk),
                    const SizedBox(width: 5),
                  ],
                  label,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau horizontal d’onglets « logo ».
class DvcrWordmarkTabStrip extends StatelessWidget {
  final List<DvcrWordmarkSkin> skins;
  final int selected;
  final ValueChanged<int> onSelected;
  final double height;
  final double gutter;

  const DvcrWordmarkTabStrip({
    super.key,
    required this.skins,
    required this.selected,
    required this.onSelected,
    this.height = 50,
    this.gutter = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 6),
        itemCount: skins.length,
        separatorBuilder: (_, __) => const SizedBox(width: 22),
        itemBuilder: (_, i) => DvcrWordmarkTab(
          skin: skins[i],
          selected: i == selected,
          onTap: () => onSelected(i),
        ),
      ),
    );
  }
}
