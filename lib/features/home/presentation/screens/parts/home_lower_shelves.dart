part of '../home_screen.dart';

// ── Bas de l’Accueil : « L’univers DVCR » | « Nos vidéos » ─────────────────

class _HomeUniversVideosDuo extends StatefulWidget {
  final bool showVideos;
  final bool showPodcast;
  final VoidCallback onOpenTv;
  final VoidCallback onOpenPodcast;
  final VoidCallback onOpenClassement;

  const _HomeUniversVideosDuo({
    required this.showVideos,
    required this.showPodcast,
    required this.onOpenTv,
    required this.onOpenPodcast,
    required this.onOpenClassement,
  });

  @override
  State<_HomeUniversVideosDuo> createState() => _HomeUniversVideosDuoState();
}

class _HomeUniversVideosDuoState extends State<_HomeUniversVideosDuo> {
  static const _headerPad = EdgeInsets.only(bottom: 10);

  // Mêmes flux que l’ancien bandeau adhésion — créés une fois, pas à chaque
  // rebuild de l’Accueil.
  late final Stream<Map<String, dynamic>> _flags = FeatureFlagsService.stream();
  late final Stream<HelloAssoAdhesionConfig> _adhesion =
      HelloAssoAdhesionService.instance.configStream();
  late final Stream<bool> _isAdherent =
      HelloAssoAdhesionService.instance.watchCurrentUserIsAdherentActive();

  Future<void> _openAdhesion(HelloAssoAdhesionConfig config) async {
    final url = config.buildBannerTrackedUrl();
    if (url.isEmpty) return;
    await HelloAssoAdhesionService.instance.logBannerClick(slot: 'home');
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _adhesionImage(
    BuildContext context,
    HelloAssoAdhesionConfig config,
    Size size,
  ) {
    final fallback = HomeShelfAssetImage(
      HelloAssoAdhesionConfig.defaultBackgroundAsset,
      size: size,
    );
    final url = config.backgroundUrl.trim();
    if (!config.useCustomBackground ||
        url.isEmpty ||
        shouldSkipNetworkImageUrl(url)) {
      return fallback;
    }
    return DvcrNetworkImage(
      cacheBustedImageUrl(url, 0),
      key: ValueKey(url),
      fit: BoxFit.cover,
      alignment: const Alignment(0, 0.15),
      cacheWidth: dvcrImageCacheWidth(
        context,
        size.height > size.width ? size.height * 1.6 : size.width,
      ),
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  List<HomeUniversCard> _cards(HelloAssoAdhesionConfig? adhesion) {
    final entries = buildHomeUnivers(
      showAdhesion: adhesion != null,
      showPodcast: widget.showPodcast,
    );
    return [
      for (final e in entries)
        switch (e) {
          HomeUniversEntry.adhesion => HomeUniversCard(
              id: 'adhesion',
              kicker: adhesion!.isAdhesionCampaignOpen()
                  ? 'Association'
                  : 'Soutien',
              title: adhesion.isAdhesionCampaignOpen()
                  ? 'Adhère'
                  : 'Soutiens DVCR',
              caption: adhesion.bannerDisplayTitle,
              image: (ctx, size) => _adhesionImage(ctx, adhesion, size),
              onTap: () => _openAdhesion(adhesion),
            ),
          HomeUniversEntry.podcast => HomeUniversCard(
              id: 'podcast',
              kicker: 'Audio',
              title: 'Le podcast',
              caption: 'Chroniques, débats et Dudule Quiz',
              image: (_, size) => HomeShelfAssetImage(
                'assets/images/IMG_0377.JPG',
                size: size,
                alignment: const Alignment(0.1, -0.3),
              ),
              onTap: widget.onOpenPodcast,
            ),
          HomeUniversEntry.reseaux => HomeUniversCard(
              id: 'reseaux',
              kicker: 'Communauté',
              title: 'Nos réseaux',
              caption: 'Suis DVCR partout',
              image: (_, size) => HomeShelfAssetImage(
                'assets/images/dvcrlive.JPG',
                size: size,
                alignment: const Alignment(0, -0.4),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const SocialLinksScreen(),
                ),
              ),
            ),
          HomeUniversEntry.classement => HomeUniversCard(
              id: 'classement',
              kicker: 'Championnat',
              title: 'Le classement',
              caption: 'Le tableau officiel FFF',
              image: (_, size) => HomeShelfAssetImage(
                'assets/images/terrain.jpg',
                size: size,
                alignment: const Alignment(0, 0.2),
              ),
              onTap: widget.onOpenClassement,
            ),
        },
    ];
  }

  void _showUniversSheet(List<HomeUniversCard> cards) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: HomeTheme.scaffold,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => HomeUniversSheetBody(
        cards: cards,
        onPick: (c) {
          Navigator.pop(sheetCtx);
          c.onTap();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: _flags,
      builder: (context, flagsSnap) {
        final monetizationOk = flagsSnap.hasData &&
            !AppStoreSafeMode.hidesUserMonetization(flagsSnap.data);
        return StreamBuilder<HelloAssoAdhesionConfig>(
          stream: _adhesion,
          initialData: HelloAssoAdhesionService.instance.lastKnownConfig,
          builder: (context, cfgSnap) {
            final config = cfgSnap.data ??
                HelloAssoAdhesionService.instance.lastKnownConfig;
            return StreamBuilder<bool>(
              stream: _isAdherent,
              builder: (context, adherentSnap) {
                // Adhérent actif ou statut inconnu : pas de tuile (pas de flash).
                final showAdhesion = monetizationOk &&
                    adherentSnap.data == false &&
                    config.shouldShowHomeBanner(isAdherentActive: false);
                return _duo(_cards(showAdhesion ? config : null));
              },
            );
          },
        );
      },
    );
  }

  Widget _duo(List<HomeUniversCard> cards) {
    return HomeShelfDuo(
      leftHeader: HomeShelfHeader(
        title: 'L’univers DVCR',
        padding: _headerPad,
        onTap: () => _showUniversSheet(cards),
      ),
      leftTile: HomeShelfPager(
        itemCount: cards.length,
        itemBuilder: (context, i) => LayoutBuilder(
          builder: (context, c) {
            final card = cards[i];
            return HomeUniversTile(
              image: card.image(context, c.biggest),
              kicker: card.kicker,
              title: card.title,
              caption: card.caption,
              onTap: card.onTap,
            );
          },
        ),
      ),
      rightHeader: widget.showVideos
          ? HomeShelfHeader(
              title: 'Nos vidéos',
              padding: _headerPad,
              onTap: () => openHomeVideosPage(context),
            )
          : null,
      rightTile:
          widget.showVideos ? _HomeVideoShelf(onOpenTv: widget.onOpenTv) : null,
    );
  }
}
