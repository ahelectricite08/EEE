import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_palette.dart';

/// Photo déjà utilisée sur l’ancien hero connexion / les héros du hub.
const kAuthHeroAsset =
    'assets/images/0a9898b9-c241-40e2-bcca-05670bfa3d8e.jpg';

/// Ivoire plat de l’accueil — pas de motif inventé.
class AuthAtmosphere extends StatelessWidget {
  const AuthAtmosphere({super.key, required this.child, this.expand = false});

  final Widget child;

  /// Remplit l’écran. La feuille « Connecte-toi » reste à la taille du contenu.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AuthPalette.bg,
      child: expand ? SizedBox.expand(child: child) : child,
    );
  }
}

/// Bande photo + filet vert, comme l’accueil et les Actus.
class AuthHeroBand extends StatelessWidget {
  const AuthHeroBand({
    super.key,
    required this.height,
    this.foreground,
    this.alignment = const Alignment(0, 0.15),
  });

  final double height;
  final Widget? foreground;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            kAuthHeroAsset,
            fit: BoxFit.cover,
            alignment: alignment,
            filterQuality: FilterQuality.medium,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x59000000),
                  Color(0x14000000),
                  Color(0x73000000),
                ],
                stops: [0.0, 0.42, 1.0],
              ),
            ),
          ),
          if (foreground != null) foreground!,
        ],
      ),
    );
  }
}

class AuthCrestMark extends StatelessWidget {
  const AuthCrestMark({super.key, this.size = 58});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      'assets/images/logo dvcr.png',
      height: size,
      cacheHeight: (size * dpr).round(),
      filterQuality: FilterQuality.medium,
    );
  }
}

/// Écran d’entrée : écusson, wordmark, grand titre, puis le formulaire.
class AuthCanvas extends StatelessWidget {
  const AuthCanvas({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.kicker = 'DRAPEAU VERT CARTON ROUGE',
    this.eyebrow,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final String kicker;
  final String? eyebrow;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = 24.0 + MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: AuthPalette.bg,
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          AuthHeroBand(
            height: top + 128,
            foreground: onBack == null
                ? null
                : Positioned(
                    top: top + 8,
                    left: 12,
                    child: _AuthBackButton(onPressed: onBack!),
                  ),
          ),
          const ColoredBox(
            color: AuthPalette.greenBright,
            child: SizedBox(height: 2, width: double.infinity),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 14, 20, bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AuthCrestMark(size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                kicker,
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.6,
                                  color: AuthPalette.greenBright,
                                ),
                              ),
                            ),
                            if (eyebrow != null)
                              Text(
                                eyebrow!,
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
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                height: 0.95,
                                letterSpacing: 0.2,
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
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: AuthPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  child,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthBackButton extends StatelessWidget {
  const _AuthBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(26),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withAlpha(70)),
          ),
          child: const Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: enabled
              ? AuthPalette.green
              : AuthPalette.green.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x1A0A1C18),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(14),
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      label,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.15,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AuthPalette.green,
          backgroundColor: AuthPalette.surface,
          side: const BorderSide(color: AuthPalette.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.barlowCondensed(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.05,
            color: AuthPalette.green,
          ),
        ),
      ),
    );
  }
}

class AuthInlineLink extends StatelessWidget {
  const AuthInlineLink({
    super.key,
    required this.prefix,
    required this.action,
    required this.onTap,
  });

  final String prefix;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          child: Text.rich(
            TextSpan(
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AuthPalette.muted,
                height: 1.3,
              ),
              children: [
                TextSpan(text: prefix),
                TextSpan(
                  text: action,
                  style: const TextStyle(
                    color: AuthPalette.green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
