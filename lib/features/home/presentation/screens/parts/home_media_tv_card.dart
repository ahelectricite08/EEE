part of '../home_screen.dart';

/// « Nos vidéos » : dernières vidéos DVCR TV, une à la fois, points à droite.
class _HomeVideoShelf extends StatefulWidget {
  final VoidCallback onOpenTv;

  const _HomeVideoShelf({required this.onOpenTv});

  @override
  State<_HomeVideoShelf> createState() => _HomeVideoShelfState();
}

class _HomeVideoShelfState extends State<_HomeVideoShelf> {
  late final Future<List<VideoModel>> _future = _loadHomeDvcrTvVideos();

  static const _fallbackAsset = 'assets/images/JOURDEMATCH.jpg';

  void _play(VideoModel v) => openHomeVideosPage(context, videoId: v.cleanId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<VideoModel>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(HomeShelfStyle.radius),
            child: const ColoredBox(color: HomeTheme.surfaceMuted),
          );
        }
        final videos = homeShelfVideos(snap.data ?? const <VideoModel>[]);
        if (videos.isEmpty) {
          // Catalogue indisponible : la tuile mène quand même à DVCR TV.
          return ClipRRect(
            borderRadius: BorderRadius.circular(HomeShelfStyle.radius),
            child: LayoutBuilder(
              builder: (context, c) => HomeUniversTile(
                image: HomeShelfAssetImage(_fallbackAsset, size: c.biggest),
                kicker: 'DVCR TV',
                title: 'Toutes nos vidéos',
                onTap: widget.onOpenTv,
              ),
            ),
          );
        }
        return HomeShelfPager(
          itemCount: videos.length,
          // Bascule à mi-chemin de l’univers voisin (5 s chacun).
          phase: const Duration(milliseconds: 2500),
          // Cache disque seulement pour la suivante : rien de décodé en plus.
          onPageShown: (i) => unawaited(
            DvcrNetworkImage.warm(
              videos[(i + 1) % videos.length].youtubeThumbnail,
            ),
          ),
          itemBuilder: (context, i) => LayoutBuilder(
            builder: (context, c) {
              final v = videos[i];
              final size = c.biggest;
              return HomeVideoShelfCard(
                image: DvcrNetworkImage(
                  v.youtubeThumbnail,
                  fit: BoxFit.cover,
                  cacheWidth: dvcrImageCacheWidth(
                    context,
                    size.height * 16 / 9,
                    max: 1280,
                  ),
                  errorBuilder: (_, __, ___) =>
                      HomeShelfAssetImage(_fallbackAsset, size: size),
                ),
                tag: homeVideoTag(category: v.category, title: v.title),
                title: v.title,
                duration: v.duration,
                progress: MediaResumeThumbProgress.video(v.cleanId),
                onTap: () => _play(v),
              );
            },
          ),
        );
      },
    );
  }
}

/// Catalogue déjà en cache (un seul fetch partagé avec l’onglet TV).
Future<List<VideoModel>> _loadHomeDvcrTvVideos() async {
  final results = await Future.wait([
    YoutubePlaylistService.getMatchday(),
    YoutubePlaylistService.getResumes(),
    YoutubePlaylistService.getEmissions(),
  ]);
  return [for (final list in results) ...list];
}
