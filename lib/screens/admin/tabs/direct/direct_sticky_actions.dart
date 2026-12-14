import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../admin_controller.dart';
import '../../admin_nav_model.dart';
import '../../admin_navigation.dart';
import '../../admin_palette.dart';
import 'direct_poste_desk.dart';

/// Bandeau sticky : score + START/STOP et raccourcis du poste.
class DirectStickyActionsBar extends StatelessWidget {
  final bool isLive;
  final Map<String, dynamic>? data;
  final bool loading;
  final VoidCallback onToggleLive;
  final DirectPosteDesk desk;

  const DirectStickyActionsBar({
    super.key,
    required this.isLive,
    required this.data,
    required this.loading,
    required this.onToggleLive,
    required this.desk,
  });

  @override
  Widget build(BuildContext context) {
    final team1 = (data?['team1'] as String? ?? '').trim();
    final team2 = (data?['team2'] as String? ?? '').trim();
    final home = (data?['scoreHome'] as int?) ?? 0;
    final away = (data?['scoreAway'] as int?) ?? 0;
    final title = isLive && team1.isNotEmpty
        ? '$team1 $home – $away $team2'
        : (isLive ? 'Match en direct' : 'Aucun live');
    final canStart = desk.allows(DirectLivePart.startStop);

    return Material(
      color: adminCard,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: adminBorder)),
          color: adminCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isLive ? adminRed : adminGreyLight,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: adminTextPrimary,
                      height: 1.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_showMore(desk, isLive))
                  PopupMenuButton<String>(
                    tooltip: 'Autres',
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      size: 22,
                      color: adminGrey,
                    ),
                    onSelected: (value) => _onMore(context, value),
                    itemBuilder: (ctx) => [
                      if (desk.allows(DirectLivePart.stats))
                        const PopupMenuItem(
                          value: 'stats',
                          child: Text('Stats du match'),
                        ),
                      if (desk.allows(DirectLivePart.push))
                        const PopupMenuItem(
                          value: 'push',
                          child: Text('Notification'),
                        ),
                      if (desk.allows(DirectLivePart.modo))
                        const PopupMenuItem(
                          value: 'modo',
                          child: Text('Modération chat'),
                        ),
                    ],
                  ),
                if (canStart)
                  FilledButton(
                    onPressed: loading ? null : onToggleLive,
                    style: FilledButton.styleFrom(
                      backgroundColor: isLive ? adminRed : adminGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      isLive ? 'STOP' : 'START',
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

bool _showMore(DirectPosteDesk desk, bool isLive) {
  if (!isLive) return false;
  return desk.allows(DirectLivePart.stats) ||
      desk.allows(DirectLivePart.push) ||
      desk.allows(DirectLivePart.modo);
}

void _onMore(BuildContext context, String value) {
  switch (value) {
    case 'stats':
      AdminNavigation.openLiveStatsWorkbench(context);
    case 'push':
      AdminController.of(context).navigateToDiffusion(subTab: 0);
    case 'modo':
      AdminController.of(context).navigateTo(AdminTabIndex.communaute);
  }
}

/// Stream helper pour le doc `live/current`.
Stream<DocumentSnapshot<Map<String, dynamic>>> liveCurrentStream() {
  return FirebaseFirestore.instance
      .collection('live')
      .doc('current')
      .snapshots();
}
