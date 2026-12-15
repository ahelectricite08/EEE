import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../services/live_test_match_service.dart';
import '../../admin_dialogs.dart';
import '../../admin_palette.dart';
import '../../widgets/motm_vote_admin_panel.dart';

/// Direct → Mode test match (admin only) : sandbox live complet.
class LiveTestMatchAdminSection extends StatefulWidget {
  final Map<String, dynamic>? liveData;

  const LiveTestMatchAdminSection({super.key, this.liveData});

  @override
  State<LiveTestMatchAdminSection> createState() =>
      _LiveTestMatchAdminSectionState();
}

class _LiveTestMatchAdminSectionState extends State<LiveTestMatchAdminSection> {
  bool _busy = false;
  String? _status;
  bool? _hasConflict;
  bool? _hasBackup;

  bool get _liveIsTest =>
      LiveTestMatchService.liveIsThisTest(widget.liveData);

  @override
  void initState() {
    super.initState();
    _refreshConflict();
  }

  @override
  void didUpdateWidget(covariant LiveTestMatchAdminSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.liveData != widget.liveData) {
      _refreshConflict();
    }
  }

  Future<void> _refreshConflict() async {
    try {
      final conflict = await LiveTestMatchService.hasRealLiveConflict();
      final backup = await LiveTestMatchService.hasBackup();
      if (!mounted) return;
      setState(() {
        _hasConflict = conflict;
        _hasBackup = backup;
      });
    } catch (_) {}
  }

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() => _status = '$label — OK');
      await _refreshConflict();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(label, style: GoogleFonts.inter(fontSize: 12)),
          backgroundColor: adminCard,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Erreur : $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e', style: GoogleFonts.inter(fontSize: 12)),
          backgroundColor: adminOrange,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _launchLive() async {
    final conflict = await LiveTestMatchService.hasRealLiveConflict();
    if (!mounted) return;
    if (conflict) {
      final ok = await adminConfirm(
        context,
        'Un VRAI live tourne déjà sur live/current.\n\n'
        'Le mode test va le sauvegarder (live/current_backup), '
        'puis le restaurer quand tu finis / supprimes le test.\n\n'
        'Continuer ?',
      );
      if (!ok || !mounted) return;
    }
    await _run('Match test EN LIVE', () async {
      final r = await LiveTestMatchService.launchLive();
      if (r.displacedRealLive && mounted) {
        setState(
          () => _status =
              'Live test OK — live prod sauvegardé, restauré à la fin.',
        );
      }
    });
  }

  Future<void> _finishLive() async {
    await _run('Live test terminé', () async {
      final r = await LiveTestMatchService.finishLive();
      if (r.restoredRealLive && mounted) {
        setState(() => _status = 'Live test fini — live prod restauré.');
      }
    });
  }

  Future<void> _deleteMatch() async {
    final ok = await adminConfirm(
      context,
      'Supprimer la fiche ${LiveTestMatchService.matchId} '
      '(et couper le live test si besoin) ?',
    );
    if (!ok || !mounted) return;
    await _run('Fiche test supprimée', () async {
      final r = await LiveTestMatchService.deleteTestMatch();
      if (r.restoredRealLive && mounted) {
        setState(() => _status = 'Fiche supprimée — live prod restauré.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('matches')
          .doc(LiveTestMatchService.matchId)
          .snapshots(),
      builder: (context, snap) {
        final exists = snap.data?.exists == true;
        final matchData = snap.data?.data();
        final status = (matchData?['status'] ?? '—').toString();
        final motmStatus =
            (widget.liveData?['motmVoteStatus'] as String? ?? '').trim();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MODE TEST MATCH',
              style: GoogleFonts.barlowCondensed(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: adminGold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Sandbox admin : faux match live (score, buts, compo, stats, '
              'MOTM, Live Activity). Invisible pour les autres comptes '
              '(accueil, calendrier, push, LA).',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: adminGrey,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            if (_hasConflict == true)
              _WarnBox(
                text:
                    'Un live PROD occupe live/current. « Passer en LIVE » le '
                    'sauvegardera puis le restaurera à la fin du test.',
              ),
            if (_hasBackup == true && _liveIsTest) ...[
              const SizedBox(height: 8),
              _WarnBox(
                text:
                    'Backup live prod présent (live/current_backup) — '
                    'restauré au « Finir » / « Supprimer ».',
                soft: true,
              ),
            ],
            const SizedBox(height: 10),
            _InfoBox(
              lines: [
                'ID : ${LiveTestMatchService.matchId}',
                'Équipes : ${LiveTestMatchService.team1} vs ${LiveTestMatchService.team2}',
                'Fiche : ${exists ? 'présente ($status)' : 'absente'}',
                'Live actuel : ${_liveIsTest ? 'CE MATCH TEST' : (widget.liveData != null ? 'autre match / prod' : 'aucun')}',
                if (_liveIsTest && motmStatus.isNotEmpty)
                  'MOTM : $motmStatus',
              ],
            ),
            const SizedBox(height: 10),
            const _HowToSandbox(),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ActionChip(
                  label: 'Créer / upsert fiche',
                  icon: Icons.add_box_outlined,
                  enabled: !_busy,
                  onTap: () => _run(
                    'Fiche test prête',
                    LiveTestMatchService.ensureTestMatch,
                  ),
                ),
                _ActionChip(
                  label: 'Passer en LIVE',
                  icon: Icons.sensors_rounded,
                  accent: adminRed,
                  enabled: !_busy,
                  onTap: _launchLive,
                ),
                _ActionChip(
                  label: 'Chrono ▶',
                  icon: Icons.timer_outlined,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'Chrono démarré',
                    LiveTestMatchService.startChrono,
                  ),
                ),
                _ActionChip(
                  label: 'Compo + stats',
                  icon: Icons.groups_rounded,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'Compo & stats seed',
                    LiveTestMatchService.seedLineupAndStats,
                  ),
                ),
                _ActionChip(
                  label: 'Score +1 domicile',
                  icon: Icons.add_rounded,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'Score domicile +1',
                    LiveTestMatchService.bumpHomeScore,
                  ),
                ),
                _ActionChip(
                  label: 'But domicile',
                  icon: Icons.sports_soccer_rounded,
                  accent: adminGreenAccent,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'But test enregistré',
                    LiveTestMatchService.addHomeGoal,
                  ),
                ),
                _ActionChip(
                  label: 'Score +1 extérieur',
                  icon: Icons.add_rounded,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'Score extérieur +1',
                    LiveTestMatchService.bumpAwayScore,
                  ),
                ),
                _ActionChip(
                  label: 'Lancer MOTM',
                  icon: Icons.emoji_events_rounded,
                  accent: adminGold,
                  enabled: !_busy && _liveIsTest,
                  onTap: () => _run(
                    'Vote Homme du match lancé',
                    LiveTestMatchService.launchMotmVote,
                  ),
                ),
                _ActionChip(
                  label: 'Finir le live',
                  icon: Icons.stop_circle_outlined,
                  enabled: !_busy && _liveIsTest,
                  onTap: _finishLive,
                ),
                _ActionChip(
                  label: 'Supprimer fiche',
                  icon: Icons.delete_outline_rounded,
                  accent: adminOrange,
                  enabled: !_busy && exists,
                  onTap: _deleteMatch,
                ),
              ],
            ),
            if (_status != null) ...[
              const SizedBox(height: 10),
              Text(
                _status!,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: adminTextPrimary,
                ),
              ),
            ],
            if (_liveIsTest && widget.liveData != null) ...[
              const SizedBox(height: 16),
              Text(
                'Régie MOTM (admin)',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              MotmVoteAdminPanel(data: widget.liveData!),
              const SizedBox(height: 12),
              Text(
                'Aussi : « Score & chrono » plus bas pour cartons, mi-temps, '
                'XI détaillé, note du match, etc.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: adminGrey,
                  height: 1.4,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _HowToSandbox extends StatelessWidget {
  const _HowToSandbox();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: adminBlue.withAlpha(16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: adminBlue.withAlpha(70)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sur ton téléphone (admin)',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: adminTextPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '1. Compte admin, sticky score / LA activé.\n'
            '2. Passer en LIVE → verrouiller l’écran = Live Activity.\n'
            '3. But / score / chrono → MAJ bandeau (via Firestore, pas FCM public).\n'
            '4. Lancer MOTM → carte visible sur TON accueil seulement.\n'
            '5. Lambda : pas d’accueil live, pas de calendrier, pas de push, pas de LA.\n'
            '6. Finir / supprimer restaure un live prod sauvegardé s’il y en avait un.',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              color: adminTextPrimary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _WarnBox extends StatelessWidget {
  final String text;
  final bool soft;

  const _WarnBox({required this.text, this.soft = false});

  @override
  Widget build(BuildContext context) {
    final color = soft ? adminBlue : adminOrange;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(120)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            soft ? Icons.info_outline_rounded : Icons.warning_amber_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: adminTextPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final List<String> lines;

  const _InfoBox({required this.lines});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: adminCard,
        borderRadius: BorderRadius.circular(adminPaperRadius),
        border: Border.all(color: adminHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Text(
              line,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: adminTextPrimary,
                height: 1.4,
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool enabled;
  final Color? accent;
  final VoidCallback onTap;

  const _ActionChip({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? adminGold;
    return Material(
      color: enabled ? color.withAlpha(28) : adminCard.withAlpha(120),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled ? color.withAlpha(140) : adminHairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: enabled ? color : adminGrey),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: enabled ? adminTextPrimary : adminGrey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
