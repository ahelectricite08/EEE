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
class DvcrYoutubeEmbedView extends StatelessWidget {
  final DvcrYoutubePlace place;
  final DvcrVideoSession session;

  const DvcrYoutubeEmbedView({
    super.key,
    required this.place,
    required this.session,
  });

  @override
  Widget build(BuildContext context) {
    final embed = DvcrYoutubeEmbed.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([session, embed]),
      builder: (context, _) {
        final onPage = session.mode != DvcrVideoMode.mini;
        final here = place == DvcrYoutubePlace.page ? onPage : !onPage;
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
