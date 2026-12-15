import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../navigation/main_shell_insets.dart';

/// Variantes compactes du toast flottant DVCR.
///
/// Toutes partagent le même fond **paper** (feuille Univers) —
/// seul le filet / l’icône changent.
enum DvcrToastVariant {
  /// Filet + icône vert Sedan.
  success,

  /// Filet + icône rouge club.
  error,

  /// Filet or / icône neutre.
  info,
}

/// Durée d’auto-dismiss par défaut (succès / info).
const kDvcrToastDuration = Duration(milliseconds: 3500);

/// Durée un peu plus longue pour les erreurs (temps de lecture).
const kDvcrToastErrorDuration = Duration(seconds: 4);

// ── Tokens paper (alignés HomeTheme / feuille « L’univers DVCR ») ───────────
//
// Feuille Univers Accueil :
//   backgroundColor: HomeTheme.scaffold (#F4F0E6)
//   shape radius top: 22
// Cartes paper Accueil :
//   HomeTheme.surface (#FFFDF8), hairline, radius 14, ombre douce
const kDvcrToastPaper = Color(0xFFFFFDF8); // HomeTheme.surface / homeSurface
const kDvcrToastHairline = Color(0xFFE6E0D1); // homeHairline
const kDvcrToastInk = Color(0xFF14181A); // homeText
const kDvcrToastMuted = Color(0xFF5E6662); // homeMutedText
const kDvcrToastGreen = Color(0xFF0A4438); // homeGreen
const kDvcrToastGreenBright = Color(0xFF167A5F); // homeGreenBright
const kDvcrToastRed = Color(0xFFBA203C); // homeRed
const kDvcrToastGold = Color(0xFFC8A436); // homeGold
const kDvcrToastRadius = 12.0; // plus compact que paper 14 / sheet 22

/// Toast flottant bas — mini feuille « Univers DVCR » :
/// paper ivoire, filet accent discret, typo Inter, croix + auto-dismiss.
///
/// Remplace le SnackBar Material bandeau pour les validations in-app.
class DvcrToast extends StatelessWidget {
  final String message;
  final DvcrToastVariant variant;
  final VoidCallback? onClose;

  const DvcrToast({
    super.key,
    required this.message,
    this.variant = DvcrToastVariant.success,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(variant);
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: kDvcrToastPaper,
            borderRadius: BorderRadius.circular(kDvcrToastRadius),
            border: Border.all(color: kDvcrToastHairline, width: 1),
            boxShadow: const [
              // Même famille que HomeTheme.paper — un cran plus présent
              // pour flotter au-dessus du contenu.
              BoxShadow(
                color: Color(0x1A0A1C18),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
              BoxShadow(
                color: Color(0x0A0A1C18),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(kDvcrToastRadius),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ColoredBox(
                    color: accent,
                    child: const SizedBox(width: 3),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 2, 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            _iconOf(variant),
                            size: 16,
                            color: accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              message,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                height: 1.28,
                                color: kDvcrToastInk,
                              ),
                            ),
                          ),
                          if (onClose != null)
                            IconButton(
                              onPressed: onClose,
                              tooltip: 'Fermer',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: kDvcrToastMuted,
                              ),
                            ),
                        ],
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

  static Color _accentOf(DvcrToastVariant variant) {
    switch (variant) {
      case DvcrToastVariant.success:
        return kDvcrToastGreenBright;
      case DvcrToastVariant.error:
        return kDvcrToastRed;
      case DvcrToastVariant.info:
        return kDvcrToastGold;
    }
  }

  static IconData _iconOf(DvcrToastVariant variant) {
    switch (variant) {
      case DvcrToastVariant.success:
        return Icons.check_circle_rounded;
      case DvcrToastVariant.error:
        return Icons.error_outline_rounded;
      case DvcrToastVariant.info:
        return Icons.info_outline_rounded;
    }
  }
}

// ── Host Overlay ────────────────────────────────────────────────────────────

OverlayEntry? _activeEntry;

/// Affiche un toast flottant bas (slide-up + fade), auto-dismiss + croix.
///
/// Remplace `ScaffoldMessenger.of(context).showSnackBar(...)` pour les
/// validations in-app. Un seul toast à la fois : le précédent est retiré.
///
/// ```dart
/// showDvcrToast(context, 'XI probable enregistré !');
/// showDvcrSnack(context, 'Erreur…', variant: DvcrToastVariant.error);
/// ```
void showDvcrToast(
  BuildContext context,
  String message, {
  DvcrToastVariant variant = DvcrToastVariant.success,
  Duration? duration,
  double? bottomOffset,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  showDvcrToastOn(
    overlay,
    message,
    variant: variant,
    duration: duration,
    bottomOffset: bottomOffset,
  );
}

/// Variante sûre après un `Navigator.pop` : utiliser l’[OverlayState]
/// capturé **avant** le pop (`Overlay.maybeOf(context, rootOverlay: true)`).
void showDvcrToastOn(
  OverlayState overlay,
  String message, {
  DvcrToastVariant variant = DvcrToastVariant.success,
  Duration? duration,
  double? bottomOffset,
}) {
  final text = message.trim();
  if (text.isEmpty) return;

  final effectiveDuration = duration ??
      (variant == DvcrToastVariant.error
          ? kDvcrToastErrorDuration
          : kDvcrToastDuration);
  final offset = bottomOffset ?? MainShellInsets.floatingNavExtent();

  dismissDvcrToast();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) {
      final pad = MediaQuery.viewPaddingOf(ctx);
      return Positioned(
        left: 16,
        right: 16,
        bottom: pad.bottom + offset,
        child: _DvcrToastHost(
          message: text,
          variant: variant,
          duration: effectiveDuration,
          onFinished: () {
            if (identical(_activeEntry, entry)) {
              entry.remove();
              _activeEntry = null;
            }
          },
        ),
      );
    },
  );

  _activeEntry = entry;
  overlay.insert(entry);
}

/// Alias explicite « snack » pour migration depuis SnackBar.
void showDvcrSnack(
  BuildContext context,
  String message, {
  DvcrToastVariant variant = DvcrToastVariant.success,
  Duration? duration,
  double? bottomOffset,
}) {
  showDvcrToast(
    context,
    message,
    variant: variant,
    duration: duration,
    bottomOffset: bottomOffset,
  );
}

/// Raccourci succès.
void showDvcrSuccessToast(
  BuildContext context,
  String message, {
  Duration? duration,
}) =>
    showDvcrToast(
      context,
      message,
      variant: DvcrToastVariant.success,
      duration: duration,
    );

/// Raccourci erreur.
void showDvcrErrorToast(
  BuildContext context,
  String message, {
  Duration? duration,
}) =>
    showDvcrToast(
      context,
      message,
      variant: DvcrToastVariant.error,
      duration: duration,
    );

/// Raccourci info.
void showDvcrInfoToast(
  BuildContext context,
  String message, {
  Duration? duration,
}) =>
    showDvcrToast(
      context,
      message,
      variant: DvcrToastVariant.info,
      duration: duration,
    );

/// Ferme le toast actif (immédiat, sans animation de sortie).
void dismissDvcrToast() {
  _activeEntry?.remove();
  _activeEntry = null;
}

class _DvcrToastHost extends StatefulWidget {
  final String message;
  final DvcrToastVariant variant;
  final Duration duration;
  final VoidCallback onFinished;

  const _DvcrToastHost({
    required this.message,
    required this.variant,
    required this.duration,
    required this.onFinished,
  });

  @override
  State<_DvcrToastHost> createState() => _DvcrToastHostState();
}

class _DvcrToastHostState extends State<_DvcrToastHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 180),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.55),
      end: Offset.zero,
    ).animate(curved);
    _controller.forward();
    _timer = Timer(widget.duration, _close);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _timer?.cancel();
    if (!mounted) {
      widget.onFinished();
      return;
    }
    await _controller.reverse();
    if (mounted) widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: DvcrToast(
            message: widget.message,
            variant: widget.variant,
            onClose: _close,
          ),
        ),
      ),
    );
  }
}
