import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../services/fff_sync_service.dart';
import '../../admin_palette.dart';

/// Bandeau « Synchroniser maintenant » (Admin › Matchs).
///
/// Affiche le dernier succès (`lastOkAt` / `script` / `device`).
/// Bouton = sync appareil (secours). Cron hors GCP = source primaire.
class FffSyncNowCard extends StatefulWidget {
  const FffSyncNowCard({super.key, required this.accent});

  final Color accent;

  @override
  State<FffSyncNowCard> createState() => _FffSyncNowCardState();
}

class _FffSyncNowCardState extends State<FffSyncNowCard> {
  bool _running = false;

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _status =
      FirebaseFirestore.instance
          .collection('app_config')
          .doc(FffSyncService.statusDoc)
          .snapshots();

  Future<void> _syncNow() async {
    if (_running) return;
    setState(() => _running = true);
    try {
      final report = await FffSyncService.instance.syncRankingScoresAndPronos(
        force: true,
        source: 'admin_button',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fffAdminSyncSnackMessage(report),
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: report.ok ? adminGreenAccent : adminRed,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Synchro FFF impossible : $e'),
          backgroundColor: adminRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: adminCardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _status,
              builder: (context, snap) {
                final line = fffSyncStatusLine(snap.data?.data());
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SYNCHRO FFF',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: widget.accent,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      line.text,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: line.isError ? adminRed : adminTextPrimary,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: _running ? null : _syncNow,
            icon: _running
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: adminGreen,
                    ),
                  )
                : const Icon(Icons.sync_rounded, size: 16, color: adminGreen),
            label: Text(
              _running ? 'Synchro…' : 'Synchroniser',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: adminGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Résumé lisible : préfère `lastOkAt` (script/PC/cron), puis `device`.
/// Filet stale : > 6 h depuis le dernier succès → isError.
@visibleForTesting
({String text, bool isError}) fffSyncStatusLine(
  Map<String, dynamic>? doc, {
  DateTime? now,
  Duration staleAfter = const Duration(hours: 6),
}) {
  final clock = now ?? DateTime.now();
  int n(Object? v) => v is num ? v.round() : 0;

  final lastOkAt = doc?['lastOkAt'];
  if (lastOkAt is Timestamp) {
    final okAt = lastOkAt.toDate();
    final source = (doc?['lastOkSource'] as String?)?.trim();
    final sourceLabel = switch (source) {
      'script' => 'cron/PC',
      'device' || 'admin_button' => 'téléphone',
      'cloud' => 'cloud (souvent bloqué)',
      null || '' => 'sync',
      _ => source,
    };
    final payload = doc?[source ?? ''] is Map
        ? doc![source] as Map
        : (doc?['script'] is Map
            ? doc!['script'] as Map
            : (doc?['device'] is Map ? doc!['device'] as Map : const {}));
    final bits = <String>[
      if (n(payload['matchesWritten']) > 0)
        '${n(payload['matchesWritten'])} fiche(s) match',
      if (n(payload['rankingJournee']) > 0)
        'classement J${n(payload['rankingJournee'])}',
    ];
    final stale = clock.difference(okAt) > staleAfter;
    final when = _ago(okAt, clock);
    final detail = bits.isEmpty ? sourceLabel : '$sourceLabel · ${bits.join(' · ')}';
    if (stale) {
      return (
        text: 'Sync en retard (dernier OK $when, $detail).',
        isError: true,
      );
    }
    return (text: 'Dernière synchro $when · $detail', isError: false);
  }

  final device = doc?['device'];
  if (device is! Map) {
    return (
      text: 'Jamais synchronisé (cron PC / téléphone admin).',
      isError: false,
    );
  }
  final at = device['at'];
  final when = at is Timestamp ? _ago(at.toDate(), clock) : '';
  if (device['ok'] != true) {
    return (
      text: 'Dernier essai $when : API FFF injoignable, rien modifié.',
      isError: true,
    );
  }
  final bits = <String>[
    '${n(device['matchesWritten'])} fiche(s) match',
    if (n(device['rankingJournee']) > 0) 'classement J${n(device['rankingJournee'])}',
    if (n(device['fetchFail']) > 0) '${n(device['fetchFail'])} erreur(s) FFF',
  ];
  return (text: 'Dernière synchro $when · ${bits.join(' · ')}', isError: false);
}

String _ago(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'à l’instant';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  if (d.inHours < 24) return 'il y a ${d.inHours} h';
  return 'le ${DateFormat('dd/MM HH:mm').format(at)}';
}
