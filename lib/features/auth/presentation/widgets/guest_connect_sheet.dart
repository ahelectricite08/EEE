import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_canvas.dart';
import 'auth_palette.dart';

/// Carte « Connecte-toi » — feuille invité et rappel sur les Actus.
class GuestConnectCard extends StatelessWidget {
  const GuestConnectCard({
    super.key,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.kicker,
    this.secondaryLabel,
    this.onSecondary,
    this.dismissLabel,
    this.onDismiss,
    this.footnote,
    this.showHandle = false,
  });

  final String? kicker;
  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? dismissLabel;
  final VoidCallback? onDismiss;
  final String? footnote;
  final bool showHandle;

  @override
  Widget build(BuildContext context) {
    final bottom = showHandle ? MediaQuery.paddingOf(context).bottom : 0.0;
    return ColoredBox(
      color: AuthPalette.bg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const AuthHeroBand(
                  height: 112,
                  alignment: Alignment(0, -0.05),
                ),
                if (showHandle)
                  const Align(
                    alignment: Alignment(0, -0.72),
                    child: _SheetHandle(),
                  ),
              ],
            ),
          ),
          const ColoredBox(
            color: AuthPalette.greenBright,
            child: SizedBox(height: 2),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AuthCrestMark(size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'DRAPEAU VERT CARTON ROUGE',
                              maxLines: 1,
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                                color: AuthPalette.greenBright,
                              ),
                            ),
                          ),
                          if (kicker != null)
                            Text(
                              kicker!,
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.3,
                                color: AuthPalette.greenBright,
                              ),
                            ),
                          Text(
                            title,
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              height: 0.95,
                              color: AuthPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: AuthPalette.muted,
                  ),
                ),
                const SizedBox(height: 16),
                AuthPrimaryButton(
                  label: primaryLabel,
                  onPressed: onPrimary,
                ),
                if (secondaryLabel != null) ...[
                  const SizedBox(height: 10),
                  AuthSecondaryButton(
                    label: secondaryLabel!,
                    onPressed: onSecondary,
                  ),
                ],
                if (dismissLabel != null) ...[
                  const SizedBox(height: 2),
                  Center(
                    child: TextButton(
                      onPressed: onDismiss,
                      child: Text(
                        dismissLabel!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AuthPalette.muted,
                        ),
                      ),
                    ),
                  ),
                ],
                if (footnote != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    footnote!,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: AuthPalette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(210),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

/// Feuille invité. Les callbacks sont appelés après la fermeture.
Future<void> showGuestConnectSheet(
  BuildContext context, {
  String? kicker,
  required String title,
  required String body,
  required String primaryLabel,
  required VoidCallback onPrimary,
  String? secondaryLabel,
  VoidCallback? onSecondary,
  String? footnote,
}) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    backgroundColor: AuthPalette.bg,
    barrierColor: const Color(0x73000000),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) {
      return GuestConnectCard(
          kicker: kicker,
          title: title,
          body: body,
          primaryLabel: primaryLabel,
          secondaryLabel: secondaryLabel,
          footnote: footnote,
          showHandle: true,
          onPrimary: () {
            Navigator.pop(ctx);
            onPrimary();
          },
          onSecondary: onSecondary == null
              ? null
              : () {
                  Navigator.pop(ctx);
                  onSecondary();
                },
      );
    },
  );
}

/// Rappel après quelques secondes sur les Actus, même carte que la feuille.
Future<void> showGuestJoinDialog(
  BuildContext context, {
  required VoidCallback onRegister,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: const Color(0x660A1C18),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: GuestConnectCard(
        kicker: 'COMMUNAUTÉ',
        title: 'Rejoins DVCR',
        body:
            'Les actus restent en lecture libre. Un compte ouvre la tribune, les pronos, le direct et le calendrier.',
        primaryLabel: 'CRÉER UN COMPTE',
        dismissLabel: 'Plus tard',
        onPrimary: () {
          Navigator.pop(ctx);
          onRegister();
        },
        onDismiss: () => Navigator.pop(ctx),
        ),
      ),
    ),
  );
}

/// Plein écran si un onglet réservé est affiché sans la feuille.
class GuestLockedGate extends StatelessWidget {
  const GuestLockedGate({
    super.key,
    required this.eyebrow,
    required this.body,
    this.onCreateAccount,
    this.onLogin,
  });

  final String eyebrow;
  final String body;
  final VoidCallback? onCreateAccount;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return AuthCanvas(
      eyebrow: eyebrow,
      title: 'Connecte-toi',
      subtitle: body,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthPrimaryButton(
            label: 'CRÉER UN COMPTE',
            onPressed: onCreateAccount,
          ),
          const SizedBox(height: 10),
          AuthSecondaryButton(
            label: 'SE CONNECTER',
            onPressed: onLogin,
          ),
          const SizedBox(height: 14),
          Text(
            'Les actus restent lisibles sans compte.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AuthPalette.muted,
            ),
          ),
        ],
      ),
    );
  }
}
