part of '../home_screen.dart';

class _HeroMetaChip extends StatelessWidget {
  final String label;

  const _HeroMetaChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final isFulltime =
        label == 'FIN DE MATCH' || label == 'FIN PROLONG.';
    final isHalftime =
        label == 'MI-TEMPS' || label == 'MT PROLONG.';
    final isStats = label == 'Voir les stats';
    final isDirect = label == 'DIRECT';
    final chipColor = isFulltime
        ? Colors.red
        : isHalftime
        ? const Color(0xFFFF9800)
        : Colors.white;

    IconData? icon;
    if (isFulltime) {
      icon = Icons.sports_score_rounded;
    } else if (isHalftime) {
      icon = Icons.coffee_rounded;
    } else if (isStats) {
      icon = Icons.bar_chart_rounded;
    } else if (isDirect) {
      icon = Icons.circle;
    } else {
      icon = Icons.timer_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: chipColor.withAlpha(18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: chipColor.withAlpha(isFulltime || isHalftime ? 100 : 70),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: isDirect ? 6 : 11,
            color: isDirect ? Colors.greenAccent : chipColor,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.barlowCondensed(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

