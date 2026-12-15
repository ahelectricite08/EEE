import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../models/match_model.dart';
import '../../admin_controller.dart';
import '../../admin_dialogs.dart';
import '../../admin_form_widgets.dart';
import '../../admin_module_colors.dart';
import '../../admin_navigation.dart';
import '../../admin_palette.dart';
import 'match_editor.dart';
import 'matchs_replay_sheet.dart';
import 'staff_match_score.dart';

/// Ligne match Admin — densifiée, accent Préparation, sans chrome décoratif.
class MatchAdminListTile extends StatelessWidget {
  final DocumentSnapshot docSnap;
  final bool staleUpcomingDate;

  const MatchAdminListTile({
    super.key,
    required this.docSnap,
    this.staleUpcomingDate = false,
  });

  static String _fieldStr(Map<String, dynamic> d, String key) {
    final v = d[key];
    if (v == null) return '';
    return v.toString().trim();
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'finished':
        return 'TERMINÉ';
      case 'live':
        return 'LIVE';
      default:
        return 'À VENIR';
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = docSnap.data() as Map<String, dynamic>;
    var t1 = _fieldStr(d, 'team1');
    var t2 = _fieldStr(d, 'team2');
    if (t1.isEmpty) t1 = 'Équipe 1';
    if (t2.isEmpty) t2 = 'Équipe 2';
    final s1 = MatchModel.parseScoreField(d['score1'] ?? d['homeScore']);
    final s2 = MatchModel.parseScoreField(d['score2'] ?? d['awayScore']);
    final status = (d['status'] ?? 'upcoming').toString();
    final comp = _fieldStr(d, 'competition');
    final hasReplay = d['replayVideoId'] != null;
    final isManual = d['manual'] == true;
    final accent = AdminModuleColors.preparation;
    final statusColor = status == 'finished'
        ? AdminModuleColors.apresMatch
        : status == 'live'
            ? AdminModuleColors.live
            : accent;
    final rawDate = d['date'];
    final dateStr = rawDate is Timestamp
        ? '${rawDate.toDate().day.toString().padLeft(2, '0')}/'
            '${rawDate.toDate().month.toString().padLeft(2, '0')}/'
            '${rawDate.toDate().year}'
        : '';
    final teamStyle = GoogleFonts.barlowCondensed(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: adminTextPrimary,
      height: 1.15,
    );

    return Material(
      color: adminCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: adminBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MatchEditorScreen(doc: docSnap),
            fullscreenDialog: true,
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t1,
                              style: teamStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Material(
                              color: AdminModuleColors.preparation.withAlpha(18),
                              borderRadius: BorderRadius.circular(8),
                              child: InkWell(
                                onTap: () =>
                                    showStaffMatchScoreDialog(context, docSnap),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    s1 != null && s2 != null ? '$s1–$s2' : 'SCORE',
                                    style: GoogleFonts.barlowCondensed(
                                      fontSize: s1 != null ? 16 : 11,
                                      fontWeight: FontWeight.w900,
                                      color: s1 != null
                                          ? adminTextPrimary
                                          : AdminModuleColors.preparation,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              t2,
                              style: teamStyle,
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            tooltip: 'Actions',
                            color: adminCard,
                            surfaceTintColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: const BorderSide(color: adminBorder),
                            ),
                            onSelected: (v) => _onMenu(context, v),
                            itemBuilder: (_) => [
                              _item('edit', Icons.edit_rounded, 'Modifier'),
                              _item(
                                'score',
                                Icons.scoreboard_rounded,
                                'Corriger le score',
                              ),
                              _item(
                                'stats',
                                Icons.bar_chart_rounded,
                                'Stats du match',
                              ),
                              _item(
                                'direct',
                                Icons.sensors_rounded,
                                'Ouvrir le direct',
                              ),
                              _item(
                                'rappel',
                                Icons.campaign_rounded,
                                'Rappel notification',
                              ),
                              _item(
                                'replay',
                                Icons.video_call_rounded,
                                hasReplay ? 'Éditer replay' : 'Ajouter replay',
                              ),
                              _item(
                                'delete',
                                Icons.delete_rounded,
                                'Supprimer',
                                color: adminRed,
                              ),
                            ],
                            icon: const Icon(
                              Icons.more_vert_rounded,
                              color: adminGrey,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (dateStr.isNotEmpty)
                            Text(
                              dateStr,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: adminGrey,
                              ),
                            ),
                          if (comp.isNotEmpty) ...[
                            if (dateStr.isNotEmpty)
                              Text(
                                ' · ',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: adminGreyLight,
                                ),
                              ),
                            Expanded(
                              child: Text(
                                comp,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: adminTextPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ] else
                            const Spacer(),
                          AdminStatusChip(
                            label: _statusLabel(status),
                            color: statusColor,
                          ),
                          if (staleUpcomingDate) ...[
                            const SizedBox(width: 6),
                            const AdminStatusChip(
                              label: 'DATE PASSÉE',
                              color: adminOrange,
                            ),
                          ],
                          if (isManual) ...[
                            const SizedBox(width: 6),
                            const AdminStatusChip(
                              label: 'MANUEL',
                              color: adminGrey,
                            ),
                          ],
                          if (hasReplay) ...[
                            const SizedBox(width: 6),
                            AdminStatusChip(label: 'REPLAY', color: accent),
                          ],
                        ],
                      ),
                      if (staleUpcomingDate) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Passe le statut en Terminé (ou Live) : la date est déjà passée.',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: adminOrange,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onMenu(BuildContext context, String v) async {
    if (v == 'edit') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchEditorScreen(doc: docSnap),
          fullscreenDialog: true,
        ),
      );
    } else if (v == 'score') {
      await showStaffMatchScoreDialog(context, docSnap);
    } else if (v == 'stats') {
      final d = docSnap.data() as Map<String, dynamic>;
      AdminNavigation.openStatsWorkbench(
        context,
        matchId: docSnap.id,
        team1: _fieldStr(d, 'team1'),
        team2: _fieldStr(d, 'team2'),
      );
    } else if (v == 'direct') {
      AdminNavigation.goToDirect(context);
    } else if (v == 'rappel') {
      final d = docSnap.data() as Map<String, dynamic>;
      final t1 = _fieldStr(d, 'team1');
      final t2 = _fieldStr(d, 'team2');
      final compRaw = _fieldStr(d, 'competition');
      final comp = (compRaw.isEmpty || compRaw.toLowerCase() == 'championnat')
          ? 'Régional 1'
          : compRaw;
      final dateRaw = d['date'];
      final kickoff = dateRaw is Timestamp ? dateRaw.toDate() : null;
      final kickLabel = kickoff == null
          ? null
          : DateFormat("EEE d MMM · HH:mm", 'fr_FR').format(kickoff);
      final bodyParts = <String>[
        if (comp.isNotEmpty) comp,
        if (kickLabel != null) kickLabel,
      ];
      AdminController.of(context).openNotif(
        AdminNotifDraft(
          intent: 'reminder',
          matchId: docSnap.id,
          title: '⚽ $t1 – $t2',
          body: bodyParts.isEmpty
              ? 'Tous les détails du match sont dans l’app.'
              : '${bodyParts.join(' · ')}. Tous les détails dans l’app.',
        ),
      );
    } else if (v == 'replay') {
      showMatchReplaySheet(context, docSnap);
    } else if (v == 'delete') {
      final ok = await adminConfirm(context, 'Supprimer ce match ?');
      if (ok) await docSnap.reference.delete();
    }
  }

  PopupMenuItem<String> _item(
    String v,
    IconData icon,
    String label, {
    Color? color,
  }) =>
      PopupMenuItem(
        value: v,
        child: Row(
          children: [
            Icon(icon, size: 16, color: color ?? adminTextPrimary),
            const SizedBox(width: 10),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color ?? adminTextPrimary,
              ),
            ),
          ],
        ),
      );
}
