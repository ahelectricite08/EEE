import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../screens/previews/pack_stade_tcg_preview.dart';
import '../../admin_palette.dart';
import 'settings_card.dart';

/// Accès preview TCG saison — réservé back-office admin.
class PackStadeTcgAdminSection extends StatelessWidget {
  const PackStadeTcgAdminSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      title: 'Cartes TCG',
      icon: Icons.style_rounded,
      color: adminGreenAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Preview boosters & collection — saison 2026-2027. '
            'Visible aussi depuis le profil admin.',
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.35,
              color: adminGrey,
            ),
          ),
          const SizedBox(height: 12),
          const PackStadeTcgPreviewPlate(),
        ],
      ),
    );
  }
}
