import 'dart:ui' show ImageFilter;

import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'dvcr_youtube_embed_view.dart';
import 'home_palette.dart';

/// Lecteur 16:9 de la page « DVCR TV ». Dans l’app : iframe YouTube
/// (contrôles natifs, même lecteur que le mini-lecteur). Les tests
/// muxés montrent la vidéo nue, sans chrome par-dessus.
class HomeVideoInlinePlayer extends StatelessWidget {
  final VideoModel video;
  final Widget poster;

  /// `false` : affiche seule, jamais de réseau (aperçus / tests).
  final bool enabled;
  final DvcrVideoSession? session;

  const HomeVideoInlinePlayer({
    super.key,
    required this.video,
    required this.poster,
    this.enabled = true,
    this.session,
  });

  Future<void> _openYoutube() async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=${video.cleanId}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) return _poster(onTap: null);
    final s = session ?? DvcrVideoSession.instance;
    if (s.embedPlayback) {
      return ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final mine = s.isCurrent(video);
          final started = mine &&
              (s.phase == DvcrVideoPhase.ready ||
                  s.phase == DvcrVideoPhase.loading);
          if (!started) {
            return _poster(
              onTap: () => s.play(video),
              loading: mine && s.phase == DvcrVideoPhase.loading,
            );
          }
          // Déjà lancée par l’utilisateur : l’iframe (ou le noir du mini).
          return DvcrYoutubeEmbedView(
            place: DvcrYoutubePlace.page,
            session: s,
          );
        },
      );
    }
    if (kIsWeb) return _poster(onTap: _openYoutube, external: true);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final mine = s.isCurrent(video);
        final phase = mine ? s.phase : DvcrVideoPhase.idle;
        final controller = s.controller;
        if (phase == DvcrVideoPhase.ready &&
            controller != null &&
            controller.value.isInitialized) {
          // Mini : le dock tient le décodeur. Pas de chrome Chewie :
          // ses contrôles volent le focus et bloquent le retour d’onglet.
          if (s.mode == DvcrVideoMode.mini) {
            return const ColoredBox(color: Colors.black);
          }
          return ColoredBox(
            color: Colors.black,
            child: VideoPlayer(controller),
          );
        }
        return switch (phase) {
          DvcrVideoPhase.loading => _poster(onTap: null, loading: true),
          DvcrVideoPhase.failed => _poster(
              onTap: _openYoutube,
              external: true,
              failed: true,
            ),
          _ => _poster(onTap: () => s.play(video)),
        };
      },
    );
  }

  Widget _poster({
    required VoidCallback? onTap,
    bool loading = false,
    bool external = false,
    bool failed = false,
  }) {
    return Semantics(
      button: onTap != null,
      label: external
          ? 'Regarder ${video.title} sur YouTube'
          : 'Lire ${video.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            poster,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00062921), Color(0x40062921)],
                ),
              ),
            ),
            Center(
              child: loading
                  ? const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        color: homeGold,
                        strokeWidth: 3,
                      ),
                    )
                  : const _PlayBadge(),
            ),
            if (external)
              Positioned(
                left: 12,
                bottom: 12,
                child: _YoutubeChip(
                  label: failed
                      ? 'Lecture impossible ici · Regarder sur YouTube'
                      : 'Regarder sur YouTube',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
              color: Color(0x1F000000), blurRadius: 12, offset: Offset(0, 2)),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.22),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.7),
                width: 1.2,
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.only(left: 3),
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YoutubeChip extends StatelessWidget {
  final String label;

  const _YoutubeChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
      decoration: BoxDecoration(
        color: const Color(0xD90A1C18),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.open_in_new_rounded, size: 13, color: homeGold),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
