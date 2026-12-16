import 'dart:async';

import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/services/dvcr_youtube_embed.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'home_palette.dart';

/// Où l’iframe est affichée. Une seule des deux est montée à la fois :
/// la page quand elle est ouverte, le mini-lecteur quand elle est cachée.
enum DvcrYoutubePlace { page, mini }

/// Iframe YouTube sans chrome DVCR par-dessus. Le noir autour est seulement
/// le fond du lecteur, le temps que la WebView se dessine.
class DvcrYoutubeEmbedView extends StatefulWidget {
  final DvcrYoutubePlace place;
  final DvcrVideoSession session;

  const DvcrYoutubeEmbedView({
    super.key,
    required this.place,
    required this.session,
  });

  @override
  State<DvcrYoutubeEmbedView> createState() => _DvcrYoutubeEmbedViewState();
}

class _DvcrYoutubeEmbedViewState extends State<DvcrYoutubeEmbedView> {
  bool _wasHere = false;

  bool _isHere() {
    final onPage = widget.session.mode != DvcrVideoMode.mini;
    return widget.place == DvcrYoutubePlace.page ? onPage : !onPage;
  }

  void _onSession() {
    final here = _isHere();
    if (here && !_wasHere && widget.session.isPlaying) {
      // Reparent page → mini : YouTube coupe souvent ; relancer une fois monté.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isHere() || !widget.session.isPlaying) return;
        unawaited(DvcrYoutubeEmbed.instance.resume());
      });
    }
    _wasHere = here;
  }

  @override
  void initState() {
    super.initState();
    _wasHere = _isHere();
    widget.session.addListener(_onSession);
  }

  @override
  void didUpdateWidget(covariant DvcrYoutubeEmbedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
      _wasHere = _isHere();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final embed = DvcrYoutubeEmbed.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([widget.session, embed]),
      builder: (context, _) {
        final here = _isHere();
        final controller = embed.controller;
        if (!here || controller == null) {
          return const ColoredBox(color: Color(0xFF000000));
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            YoutubePlayer(
              key: embed.playerKey,
              controller: controller,
              aspectRatio: 16 / 9,
              backgroundColor: const Color(0xFF000000),
              enableFullScreenOnVerticalDrag: false,
            ),
            if (embed.embedRefused)
              _EmbedRefused(
                onOpen: () => openDvcrYoutubeWatch(embed.videoId ?? ''),
              ),
          ],
        );
      },
    );
  }
}

/// Couvre l’erreur YouTube (152, 150, 101). Le bouton dans l’iframe
/// relance la même page au lieu d’ouvrir l’app.
class _EmbedRefused extends StatelessWidget {
  final VoidCallback onOpen;

  const _EmbedRefused({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xF2070908),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'LECTURE INTÉGRÉE REFUSÉE',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: homeGold,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 280,
                  child: Text(
                    'YouTube bloque cette vidéo dans l’app. '
                    'Le lien est bon : elle s’ouvre dans YouTube.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    foregroundColor: homeGreenDeep,
                    backgroundColor: homeGold,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: Text(
                    'Ouvrir dans YouTube',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
