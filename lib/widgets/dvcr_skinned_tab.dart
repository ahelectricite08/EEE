import 'package:flutter/material.dart';

/// Habillage d’un onglet « logo » (façon onglets de jeux M8) : couleur,
/// typo, pictogramme ou visuel de tête, inclinaison.
class DvcrTabSkin {
  final Color color;
  final String label;
  final TextStyle style;
  final IconData? icon;

  /// Visuel à la place de [icon] (ex. logo YouTube).
  final Widget? leading;

  /// Couleur du pictogramme si différente de [color] (ex. étoile or).
  final Color? iconColor;

  /// Inclinaison façon italique (pas de Barlow italique embarquée).
  final double skew;

  const DvcrTabSkin({
    required this.color,
    required this.label,
    required this.style,
    this.icon,
    this.leading,
    this.iconColor,
    this.skew = 0,
  });
}

/// Onglet habillé : filet coloré toujours visible (atténué au repos, plein et
/// plus épais une fois choisi). Se recentre dans sa liste horizontale au tap.
class DvcrSkinnedTab extends StatelessWidget {
  final DvcrTabSkin skin;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;

  const DvcrSkinnedTab({
    super.key,
    required this.skin,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final ink = selected ? skin.color : skin.color.withAlpha(165);
    final base = skin.iconColor ?? skin.color;
    final iconColor = selected ? base : base.withAlpha(180);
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
      label: semanticLabel ?? skin.label,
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
        child: IntrinsicWidth(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (skin.leading != null) ...[
                    skin.leading!,
                    const SizedBox(width: 7),
                  ] else if (skin.icon != null) ...[
                    Icon(skin.icon, size: 16, color: iconColor),
                    const SizedBox(width: 5),
                  ],
                  label,
                ],
              ),
              const SizedBox(height: 9),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                height: selected ? 3.5 : 2,
                decoration: BoxDecoration(
                  color: selected ? skin.color : skin.color.withAlpha(70),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: selected ? 0 : 1.5),
            ],
          ),
        ),
      ),
    );
  }
}
