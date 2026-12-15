part of '../home_screen.dart';

mixin _HomeScreenBodyMixin on _HomeScreenController {
  @override
  Widget build(BuildContext context) {
    _layoutHints = ref.watch(homeLayoutHintsProvider).asData?.value ??
        HomeLayoutHints.defaults;
    _homeBannerUrl = ref.watch(homeBannerPhotoUrlProvider).asData?.value;
    final anyLive = _isLive || _isEmissionLive;
    final showPodcast =
        !(anyLive && _layoutHints.hidePodcastBlockWhenAnyLive);
    return Scaffold(
      backgroundColor: HomeTheme.scaffold,
      body: RefreshIndicator(
        color: HomeTheme.green,
        backgroundColor: HomeTheme.surface,
        onRefresh: () async {
          await FffSyncService.instance.refreshOnCalendarOpen(
            forceMatches: true,
          );
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            // â"€â"€ AppBar + Hero intégrés (photo du tout haut) â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€â"€
            _buildAppBarWithHero(),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),

            // ── Le programme d’abord : à l’affiche → semaine → actus ──
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 28),
                child: _HomeAfficheSection(
                  onShowStats: () => _showLiveStats(context),
                  onOpenLiveMatch: (tab) =>
                      _openLiveMatch(context, initialTab: tab),
                  canManage: canEditHomeCalendarEvents(_roles),
                  includeTestLive: _roles.contains(UserRole.admin),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 34),
                child: LiveInteractionHomeSlot(
                  isAdmin: _roles.contains(UserRole.admin),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 22)),
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 40),
                child: _HomeWeekSection(
                  canManageEvents: canEditHomeCalendarEvents(_roles),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: HomeFeedRule()),
            SliverToBoxAdapter(
              child: HomeSectionHeader(
                title: 'LES DERNIÈRES ACTUS',
                icon: Icons.article_outlined,
                showBadge: false,
                onSeeAll: () => _switchMain(3),
              ),
            ),
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 48),
                child: const _HomeNewsRail(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // Contextuels (jour de match / émission en direct) : vides sinon.
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 50),
                child: const DugauguezPlaceHomeSlot(),
              ),
            ),
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 56),
                child: const EmissionPollHomeSlot(),
              ),
            ),
            // ── Le bas : univers | vidéos → podcast → reprendre → partenaire
            //    → résultats → pronos. Titres condensés + →, sans filets.
            const SliverToBoxAdapter(
              child: SizedBox(height: HomeShelfStyle.sectionGap - 18),
            ),
            SliverToBoxAdapter(
              child: HomeReveal(
                delay: const Duration(milliseconds: 60),
                child: _HomeUniversVideosDuo(
                  showVideos: !(anyLive &&
                      _layoutHints.hideDvcrTvBlockWhenAnyLive),
                  showPodcast: showPodcast,
                  onOpenTv: () => _switchMain(1),
                  onOpenPodcast: () => openHomePodcastsPage(
                    context,
                    onEditRendezVous: _roles.contains(UserRole.admin)
                        ? _openPodcastRendezVousEditor
                        : null,
                  ),
                  onOpenClassement: () => _switchMain(2, matchesSubTab: 2),
                ),
              ),
            ),

            const SliverToBoxAdapter(
              child: MediaResumeRail(tone: MediaResumeRailTone.home),
            ),

            if (!(anyLive && _layoutHints.hideDonationBannerWhenAnyLive))
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: HomeShelfStyle.sectionGap),
                  child: DonationBanner(slot: SoutenezDvcrBannerSlot.home),
                ),
              ),

            const SliverToBoxAdapter(
              child: SizedBox(height: HomeShelfStyle.sectionGap),
            ),
            SliverToBoxAdapter(
              child: HomeShelfHeader(
                title: 'Derniers résultats',
                onTap: () => _switchMain(2, matchesSubTab: 1),
              ),
            ),
            SliverToBoxAdapter(child: _ResultsFeed()),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            SliverToBoxAdapter(
              child: SizedBox(height: MainShellInsets.tabScrollTail(context)),
            ),
          ],
        ),
      ),
    );
  }
}
