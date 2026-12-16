import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../navigation/app_store_safe_mode.dart';
import '../services/helloasso_adhesion_service.dart';

/// Vert CSSA / Sedan (même token que [AppColors.green] / homeGreen).
const _kCssaGreen = Color(0xFF0A4438);
const _kCssaGreenDeep = Color(0xFF062921);
const _kCssaGreenLift = Color(0xFF167A5F);
const _kGold = Color(0xFFC8A436);
const _kIvory = Color(0xFFF4F0E6);

/// Bottom sheet badass après un vote Homme du match → HelloAsso + clic tracké.
Future<void> showMotmDvcrSupportSheet(BuildContext context) async {
  if (AppStoreSafeMode.isHidingNow) return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _MotmDvcrSupportSheet(),
  );
}

Future<void> openMotmDvcrSupportCheckout({
  HelloAssoAdhesionConfig? config,
}) async {
  final cfg = config ??
      HelloAssoAdhesionService.instance.lastKnownConfig;
  final url = cfg.buildMotmSupportTrackedUrl();
  if (url.isEmpty) return;
  await HelloAssoAdhesionService.instance.logBannerClick(slot: 'motm_vote');
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

class _MotmDvcrSupportSheet extends StatelessWidget {
  const _MotmDvcrSupportSheet();

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AppStoreMonetizationGate(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottom),
        child: Material(
          color: _kCssaGreen,
          elevation: 12,
          shadowColor: Colors.black54,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kCssaGreenLift, _kCssaGreen, _kCssaGreenDeep],
                stops: [0, 0.45, 1],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'VOTE ENREGISTRÉ',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.4,
                      color: _kGold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'LA DIFFUSION\nT’A PLU ?',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 36,
                      height: 0.98,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      color: _kIvory,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Merci pour votre soutien.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: () async {
                      await openMotmDvcrSupportCheckout();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _kGold,
                      foregroundColor: _kCssaGreenDeep,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      'SOUTENIR DVCR',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white54,
                    ),
                    child: Text(
                      'Pas maintenant',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bandeau compact sous « vote enregistré » (re-vote / retour sur la carte).
class MotmDvcrSupportStrip extends StatelessWidget {
  const MotmDvcrSupportStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return AppStoreMonetizationGate(
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Material(
          color: _kCssaGreen,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => openMotmDvcrSupportCheckout(),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LA DIFFUSION T’A PLU ?',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: _kGold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Merci pour votre soutien.',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    color: _kGold,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
