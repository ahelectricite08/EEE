import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../models/match_model.dart';
import '../../admin_form_widgets.dart';
import '../../admin_module_colors.dart';
import '../../admin_navigation.dart';
import '../../admin_palette.dart';

/// Vrai pendant que CE match est le `live/current` (score officiel = Direct).
Future<bool> officialScoreIsInDirect(String matchId) async {
  final id = matchId.trim();
  if (id.isEmpty) return false;
  final live =
      await FirebaseFirestore.instance.collection('live').doc('current').get();
  if (!live.exists) return false;
  return (live.data()?['matchId'] ?? '').toString().trim() == id;
}

Map<String, dynamic> staffMatchScorePayload(int score1, int score2) {
  return {
    'score1': score1,
    'score2': score2,
    'scoreHome': score1,
    'scoreAway': score2,
    'manual': true,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

Future<void> saveStaffMatchScore(
  DocumentReference ref,
  int score1,
  int score2,
) {
  return ref.set(staffMatchScorePayload(score1, score2), SetOptions(merge: true));
}

Future<void> showStaffMatchScoreDialog(
  BuildContext context,
  DocumentSnapshot doc,
) async {
  if (await officialScoreIsInDirect(doc.id)) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Match en direct : le score se saisit dans Direct.',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        backgroundColor: adminOrange,
      ),
    );
    AdminNavigation.goToDirect(context);
    return;
  }
  if (!context.mounted) return;
  final d = (doc.data() as Map<String, dynamic>?) ?? {};
  final t1 = (d['team1'] ?? 'Domicile').toString().trim();
  final t2 = (d['team2'] ?? 'Extérieur').toString().trim();
  final s1 = MatchModel.parseScoreField(d['score1'] ?? d['homeScore']) ?? 0;
  final s2 = MatchModel.parseScoreField(d['score2'] ?? d['awayScore']) ?? 0;
  final c1 = TextEditingController(text: '$s1');
  final c2 = TextEditingController(text: '$s2');
  try {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withAlpha(120),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            decoration: adminCardDecoration(radius: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'SCORE',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AdminModuleColors.preparation,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$t1  —  $t2',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: adminTextPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'La synchro FFF met à jour la fiche, mais ne change plus ce score.',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: adminGrey,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: AdminField(
                        ctrl: c1,
                        label: t1.isEmpty ? 'Domicile' : t1,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '–',
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: adminTextPrimary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: AdminField(
                        ctrl: c2,
                        label: t2.isEmpty ? 'Extérieur' : t2,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: adminTextPrimary,
                          side: const BorderSide(color: adminBorder),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          'Annuler',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AdminModuleColors.preparation,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          'ENREGISTRER',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true) return;
    final n1 = int.tryParse(c1.text.trim());
    final n2 = int.tryParse(c2.text.trim());
    if (n1 == null || n2 == null || n1 < 0 || n2 < 0) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Score invalide — mets deux nombres (ex. 0 et 5).',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: adminRed,
          ),
        );
      }
      return;
    }
    await saveStaffMatchScore(doc.reference, n1, n2);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Score enregistré : $n1–$n2',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFF4CAF50),
        ),
      );
    }
  } finally {
    c1.dispose();
    c2.dispose();
  }
}
