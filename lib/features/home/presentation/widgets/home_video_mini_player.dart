import 'package:dvcr/features/home/presentation/screens/home_videos_page.dart';
import 'package:dvcr/services/dvcr_video_session.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:dvcr/widgets/dvcr_pip.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'dvcr_youtube_embed_view.dart';
import 'home_palette.dart';

/// Lecteur vidéo flottant DVCR TV (même carte PiP que le podcast), au-dessus
/// de la barre de navigation. Monté via le `MaterialApp.builder` pour rester
/// visible au-dessus des routes racine (salon tribune, etc.).
class HomeVideoMiniPlayerHost extends StatelessWidget {
  final DvcrVideoSession? session;
  final double navClearance;

  /// Remplace la vidéo (aperçus / tests, pas de décodeur).
  final Widget? videoOverride;
  final ValueChanged<BuildContext>? onExpand;

  const HomeVideoMiniPlayerHost({
    super.key,
    this.session,
    this.navClearance = 88,
    this.videoOverride,
    this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    final s = session ?? DvcrVideoSession.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => DvcrPipDock(
        visible: s.showMini,
        navClearance: navClearance,
        child: HomeVideoMiniPlayer(
          session: s,
          videoOverride: videoOverride,
          onExpand: () => onExpand != null
              ? onExpand!(context)
              : openHomeVideosPage(context),
        ),
      ),
    );
  }
}

/// Carte PiP : vidéo 16:9 en direct ; ✕, lecture/pause, son.
class HomeVideoMiniPlayer extends StatelessWidget {
  final DvcrVideoSession session;
  final VoidCallback onExpand;
  final Widget? videoOverride;

  const HomeVideoMiniPlayer({
    super.key,
    required this.session,
    required this.onExpand,
    this.videoOverride,
  });

  @override
  Widget build(BuildContext context) {
    final v = session.video;
    if (v == null) return const SizedBox.shrink();
    final embed = session.embedPlayback && videoOverride == null;
    final c = session.controller;
    final ready = !embed &&
        session.phase == DvcrVideoPhase.ready &&
        c != null &&
        c.value.isInitialized;

    Widget media;
    if (videoOverride != null) {
      media = videoOverride!;
    } else if (embed) {
      media = DvcrYoutubeEmbedView(
        place: DvcrYoutubePlace.mini,
        session: session,
      );
    } else if (ready) {
      media = FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: c.value.size.width > 0 ? c.value.size.width : 16,
          height: c.value.size.height > 0 ? c.value.size.height : 9,
          child: VideoPlayer(c),
        ),
      );
    } else {
      media = DvcrNetworkImage(
        v.youtubeThumbnail,
        fit: BoxFit.cover,
        cacheWidth: dvcrImageCacheWidth(context, 204, max: 480),
        errorBuilder: (_, __, ___) => const ColoredBox(color: homeGreenDeep),
      );
    }
    if (session.phase == DvcrVideoPhase.loading) {
      media = Stack(
        fit: StackFit.expand,
        children: [
          media,
          const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: homeGold,
                strokeWidth: 2.4,
              ),
            ),
          ),
        ],
      );
    }

    return DvcrPipCard(
      media: media,
      width: embed ? 280 : 204,
      passMediaPointers: embed,
      semanticLabel: 'Agrandir la vidéo ${v.title}',
      onTap: embed ? null : onExpand,
      progressBar: ready
          ? VideoProgressIndicator(
              c,
              allowScrubbing: false,
              padding: EdgeInsets.zero,
              colors: const VideoProgressColors(
                playedColor: homeGold,
                bufferedColor: Color(0x55FFFFFF),
                backgroundColor: Colors.transparent,
              ),
            )
          : null,
      actions: [
        DvcrPipAction(
          icon: Icons.close_rounded,
          label: 'Fermer le lecteur vidéo',
          onTap: session.close,
        ),
        if (embed)
          DvcrPipAction(
            icon: Icons.open_in_full_rounded,
            label: 'Agrandir la vidéo ${v.title}',
            onTap: onExpand,
          )
        else ...[
          DvcrPipAction(
            icon: session.isPlaying
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            label: session.isPlaying ? 'Pause' : 'Lecture',
            onTap: session.togglePlay,
          ),
          DvcrPipAction(
            icon: session.isMuted
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            label: session.isMuted ? 'Activer le son' : 'Couper le son',
            onTap: session.toggleMute,
          ),
        ],
      ],
    );
  }
}
