import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Filet si une WebView reste blanche : après [blankAfter], propose
/// « Réessayer » et éventuellement « Ouvrir dans le navigateur ».
class WebViewBlankGuard extends StatefulWidget {
  final WebViewController controller;
  final Uri? externalUri;
  final Duration blankAfter;
  final Widget child;

  const WebViewBlankGuard({
    super.key,
    required this.controller,
    required this.child,
    this.externalUri,
    this.blankAfter = const Duration(seconds: 12),
  });

  @override
  State<WebViewBlankGuard> createState() => _WebViewBlankGuardState();
}

class _WebViewBlankGuardState extends State<WebViewBlankGuard> {
  Timer? _timer;
  bool _blank = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(covariant WebViewBlankGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _arm();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    _finished = false;
    _blank = false;
    widget.controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (_) {
          if (!mounted) return;
          _finished = true;
          _timer?.cancel();
          if (_blank) setState(() => _blank = false);
        },
        onWebResourceError: (_) {
          if (!mounted || _finished) return;
          _timer?.cancel();
          setState(() => _blank = true);
        },
      ),
    );
    _timer = Timer(widget.blankAfter, () {
      if (!mounted || _finished) return;
      setState(() => _blank = true);
    });
  }

  Future<void> _retry() async {
    setState(() => _blank = false);
    _arm();
    try {
      await widget.controller.reload();
    } catch (_) {}
  }

  Future<void> _openExternal() async {
    final uri = widget.externalUri;
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_blank)
          ColoredBox(
            color: const Color(0xF20A1C18),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Chargement trop long',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.barlowCondensed(
                        color: const Color(0xFFF4F0E6),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'La page ne s’affiche pas. Réessaie, ou ouvre-la dehors.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: const Color(0xCCF4F0E6),
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _retry,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFC8A436),
                        foregroundColor: const Color(0xFF0A1C18),
                      ),
                      child: const Text('Réessayer'),
                    ),
                    if (widget.externalUri != null) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _openExternal,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFF4F0E6),
                        ),
                        child: const Text('Ouvrir dans le navigateur'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
