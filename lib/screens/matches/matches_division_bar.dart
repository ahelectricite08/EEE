import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../widgets/dvcr_skinned_tab.dart';
import '../calendar/theme/calendar_theme.dart';

/// Sélecteur R1 | R2 — calendrier (À venir / Résultats) et classement.
enum MatchesFffDivision { r1, r2 }

class MatchesDivisionBar extends StatelessWidget {
  final MatchesFffDivision division;
  final ValueChanged<MatchesFffDivision> onChanged;

  /// Libellé compétition R2 (même champ que le classement).
  final String r2Subtitle;

  const MatchesDivisionBar({
    super.key,
    required this.division,
    required this.onChanged,
    this.r2Subtitle = 'Régional 2',
  });

  @override
  Widget build(BuildContext context) {
    final tabStyle = GoogleFonts.barlowCondensed(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.35,
      height: 1,
    );
    final r1 = DvcrTabSkin(
      color: CalendarTheme.green,
      label: 'RÉGIONAL 1',
      icon: Icons.shield_rounded,
      style: tabStyle,
    );
    final r2Label =
        r2Subtitle.trim().isEmpty ? 'RÉGIONAL 2' : r2Subtitle.trim().toUpperCase();
    final r2 = DvcrTabSkin(
      color: CalendarTheme.goldDeep,
      label: r2Label,
      icon: Icons.emoji_events_outlined,
      iconColor: CalendarTheme.gold,
      style: tabStyle,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CalendarTheme.gutter,
        2,
        CalendarTheme.gutter,
        10,
      ),
      child: SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            DvcrSkinnedTab(
              skin: r1,
              selected: division == MatchesFffDivision.r1,
              onTap: () => onChanged(MatchesFffDivision.r1),
              semanticLabel: 'Régional 1',
            ),
            const SizedBox(width: 20),
            DvcrSkinnedTab(
              skin: r2,
              selected: division == MatchesFffDivision.r2,
              onTap: () => onChanged(MatchesFffDivision.r2),
              semanticLabel: r2Subtitle,
            ),
          ],
        ),
      ),
    );
  }
}
