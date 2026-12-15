part of 'main.dart';

class MainNavigation extends StatefulWidget {
  /// Lecture des actus sans compte (conformité App Store).
  final bool guestMode;
  final VoidCallback? onRequestSignIn;

  const MainNavigation({
    super.key,
    this.guestMode = false,
    this.onRequestSignIn,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  bool _globalSearchOpen = false;
  late final AnimationController _tabSwitchAnim;
  late final Animation<double> _tabSwitchFade;
  late final Animation<Offset> _tabSwitchSlide;

  final GlobalKey<NavigatorState> _homeTabNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<MatchesScreenState> _matchesScreenKey =
      GlobalKey<MatchesScreenState>();
  late final NavigatorObserver _homeNavObserver;
  bool _homeHasPushedRoute = false;

  /// Pas `late final` + [initState] seul : après un **hot reload**, [initState] ne
  /// repasse pas et les `late` restent non initialisés.
  Widget? _homeNavigatorCache;
  Widget? _matchesScreenCache;

  StreamSubscription<HubHeroBannersSettings>? _hubHeroWarmSub;
  StreamSubscription<SoutenezDvcrBannersSettings>? _soutenezWarmSub;
  StreamSubscription<PartnerBannerCatalog>? _partnerEncartWarmSub;
  HubHeroBannersSettings? _lastHubHeroes;
  SoutenezDvcrBannersSettings? _lastSoutenez;
  PartnerBannerCatalog? _lastPartnerEncarts;

  bool _lastChatVisible = false;
  bool _lastPronoVisible = false;

  // Scroll-aware nav — ValueNotifier : seul le widget nav se repaint
  final _navScaleNotifier = ValueNotifier<double>(1.0);
  Timer? _navScaleResetTimer;
  double _navScrollAccum = 0;

  Timer? _guestActusSignupTimer;
  bool _guestSignupPromptShown = false;
  bool _guestSheetOpen = false;

  Widget _guestLockedTabChild(_MainNavSemantic semantic) {
    return GuestLockedGate(
      eyebrow: _guestGateKicker(semantic),
      body: _guestGateBody(semantic),
      onCreateAccount: widget.onRequestSignIn,
      onLogin: () => Navigator.of(context).pushNamed('/login'),
    );
  }

  void _presentGuestGate(_MainNavSemantic semantic) {
    if (!mounted || _guestSheetOpen) return;
    _guestSheetOpen = true;
    HapticFeedback.lightImpact();
    showGuestConnectSheet(
      context,
      kicker: _guestGateKicker(semantic),
      title: 'Connecte-toi',
      body: _guestGateBody(semantic),
      primaryLabel: 'CRÉER UN COMPTE',
      onPrimary: () => widget.onRequestSignIn?.call(),
      secondaryLabel: 'SE CONNECTER',
      onSecondary: () => Navigator.of(context).pushNamed('/login'),
      footnote: 'Les actus restent lisibles sans compte.',
    ).whenComplete(() {
      _guestSheetOpen = false;
    });
  }

  List<_NavEntry> _navEntries() {
    final guest = widget.guestMode;

    final entries = <_NavEntry>[
      _NavEntry(
        semantic: _MainNavSemantic.home,
        child: guest
            ? _guestLockedTabChild(_MainNavSemantic.home)
            : _homeNavigatorChild(),
        guestLocked: guest,
        tab: const _Tab(
          icon: Icons.home_rounded,
          activeIcon: Icons.home_rounded,
          label: 'ACCUEIL',
        ),
      ),
      _NavEntry(
        semantic: _MainNavSemantic.live,
        child: guest
            ? _guestLockedTabChild(_MainNavSemantic.live)
            : const DvcrTvTab(),
        guestLocked: guest,
        tab: const _Tab(
          icon: Icons.live_tv_outlined,
          activeIcon: Icons.live_tv_rounded,
          label: 'DVCR TV',
        ),
      ),
      _NavEntry(
        semantic: _MainNavSemantic.matches,
        child: guest
            ? _guestLockedTabChild(_MainNavSemantic.matches)
            : _matchesScreenChild(),
        guestLocked: guest,
        tab: const _Tab(
          icon: Icons.emoji_events_outlined,
          activeIcon: Icons.emoji_events_rounded,
          label: 'CALENDRIER',
        ),
      ),
      _NavEntry(
        semantic: _MainNavSemantic.articles,
        child: guest
            ? ArticlesScreen(
                guestMode: true,
                onRequestSignIn: widget.onRequestSignIn,
              )
            : const ArticlesScreen(),
        tab: const _Tab(
          icon: Icons.article_outlined,
          activeIcon: Icons.article_rounded,
          label: 'ACTUS',
        ),
      ),
    ];

    final showChat = guest ||
        (!guest &&
            FirebaseAuth.instance.currentUser != null &&
            CommunityChatRollout.isVisible);
    if (showChat) {
      entries.add(
        _NavEntry(
          semantic: _MainNavSemantic.chat,
          child: guest
              ? _guestLockedTabChild(_MainNavSemantic.chat)
              : const TribunePage(),
          guestLocked: guest,
          tab: const _Tab(
            icon: Icons.people_outline,
            activeIcon: Icons.people_rounded,
            label: 'COMMUNAUTÉ',
            shortLabel: 'CHAT',
          ),
        ),
      );
    }

    final showProno = guest ||
        (!guest &&
            FirebaseAuth.instance.currentUser != null &&
            PronoChampionshipRollout.isHubVisible);
    if (showProno) {
      entries.add(
        _NavEntry(
          semantic: _MainNavSemantic.prono,
          child: guest
              ? _guestLockedTabChild(_MainNavSemantic.prono)
              : const PronoRootShell(),
          guestLocked: guest,
          tab: const _Tab(
            icon: Icons.stadium_outlined,
            activeIcon: Icons.stadium_rounded,
            label: 'PRONOS',
          ),
        ),
      );
    }

    return entries;
  }

  _MainNavSemantic? _semanticAt(int i) {
    final entries = _navEntries();
    if (i < 0 || i >= entries.length) return null;
    return entries[i].semantic;
  }

  int _indexForSemantic(_MainNavSemantic semantic) {
    final i = _navEntries().indexWhere((e) => e.semantic == semantic);
    return i >= 0 ? i : 0;
  }

  Widget _homeNavigatorChild() {
    return _homeNavigatorCache ??= Navigator(
      key: _homeTabNavigatorKey,
      observers: [_homeNavObserver],
      initialRoute: '/',
      onGenerateRoute: (RouteSettings settings) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => HomeScreen(
            onSwitchTab: _setMainTab,
            onOpenGlobalSearch: () {
              setState(() => _globalSearchOpen = true);
              _publishPipClearance();
            },
          ),
        );
      },
    );
  }

  void _syncHomeStackFlag() {
    final canPop = _homeTabNavigatorKey.currentState?.canPop() ?? false;
    if (canPop == _homeHasPushedRoute) return;
    setState(() => _homeHasPushedRoute = canPop);
    _publishPipClearance();
  }

  bool get _hideFloatingNav => _globalSearchOpen || _homeHasPushedRoute;

  void _publishPipClearance() {
    final v = _hideFloatingNav ? 16.0 : 88.0;
    if (DvcrPipDock.shellNavClearance.value != v) {
      DvcrPipDock.shellNavClearance.value = v;
    }
    if (DvcrPipDock.shellSuppressFloating.value != _globalSearchOpen) {
      DvcrPipDock.shellSuppressFloating.value = _globalSearchOpen;
    }
  }

  Widget _matchesScreenChild() {
    return _matchesScreenCache ??= MatchesScreen(key: _matchesScreenKey);
  }

  @override
  void initState() {
    super.initState();
    _homeNavObserver = _HomeNavStackObserver(onStackChanged: _syncHomeStackFlag);
    if (widget.guestMode) {
      _index = _indexForSemantic(_MainNavSemantic.articles);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduleGuestActusSignupPrompt();
      });
    }
    _lastChatVisible =
        !widget.guestMode && CommunityChatRollout.isVisible;
    _lastPronoVisible =
        !widget.guestMode && PronoChampionshipRollout.isHubVisible;
    AppShellNavigation.register(
      onRequest: _handleShellNavigationRequest,
      homeNavigatorKey: _homeTabNavigatorKey,
    );
    if (!widget.guestMode) {
      FeatureFlagsService.notifier.addListener(_onNavRolloutFlagsChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(FffSyncService.instance.refreshOnCalendarOpen());
      });
    }
    _tabSwitchAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..value = 1.0;
    final curve = CurvedAnimation(
      parent: _tabSwitchAnim,
      curve: Curves.easeOutCubic,
    );
    // Micro crossfade onglets : masque le 1er build LazyTab sans « effet ».
    _tabSwitchFade = Tween<double>(begin: 0.92, end: 1.0).animate(curve);
    _tabSwitchSlide = Tween<Offset>(
      begin: const Offset(0, 0.008),
      end: Offset.zero,
    ).animate(curve);
    _startHeroImageWarming();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _publishPipClearance();
    });
  }

  void _warmRemotePhoto(String raw, [int revisionMillis = 0]) {
    final t = raw.trim();
    if (t.isEmpty) return;
    unawaited(
      DvcrNetworkImage.warm(cacheBustedImageUrl(t, revisionMillis)),
    );
  }

  void _startHeroImageWarming() {
    _hubHeroWarmSub = AppSettingsService.hubHeroBannersStream().listen((b) {
      _lastHubHeroes = b;
      _warmVisibleTabPhotos();
    });
    _soutenezWarmSub =
        AppSettingsService.soutenezDvcrBannersStream().listen((b) {
      _lastSoutenez = b;
      _warmVisibleTabPhotos();
    });
    _partnerEncartWarmSub =
        PartnerBannersService.instance.watchCatalog().listen((c) {
      _lastPartnerEncarts = c;
      _warmVisibleTabPhotos();
    });
  }

  HubHeroSlot? _hubSlotForSemantic(_MainNavSemantic sem) {
    switch (sem) {
      case _MainNavSemantic.home:
        return HubHeroSlot.home;
      case _MainNavSemantic.live:
        return null;
      case _MainNavSemantic.matches:
        return HubHeroSlot.calendar;
      case _MainNavSemantic.articles:
        return HubHeroSlot.articles;
      case _MainNavSemantic.chat:
        return HubHeroSlot.community;
      case _MainNavSemantic.prono:
        return null;
    }
  }

  SoutenezDvcrBannerSlot? _soutenezSlotForSemantic(_MainNavSemantic sem) {
    switch (sem) {
      case _MainNavSemantic.home:
        return SoutenezDvcrBannerSlot.home;
      case _MainNavSemantic.live:
        return SoutenezDvcrBannerSlot.live;
      case _MainNavSemantic.articles:
        return SoutenezDvcrBannerSlot.articles;
      case _MainNavSemantic.prono:
        return SoutenezDvcrBannerSlot.prono;
      case _MainNavSemantic.matches:
      case _MainNavSemantic.chat:
        return null;
    }
  }

  void _warmVisibleTabPhotos() {
    final sem = _semanticAt(_index) ?? _MainNavSemantic.home;
    final hub = _lastHubHeroes;
    final hubSlot = _hubSlotForSemantic(sem);
    if (hub != null && hubSlot != null) {
      _warmRemotePhoto(hub.urlForSlot(hubSlot), hub.revisionMillis);
    }
    final bannerSlot = _soutenezSlotForSemantic(sem);
    if (bannerSlot != null) {
      final fromCatalog = _lastPartnerEncarts?.activeForSlot(bannerSlot.name);
      if (fromCatalog != null) {
        _warmRemotePhoto(
          fromCatalog.imageUrl,
          _lastPartnerEncarts?.revisionMillis ?? 0,
        );
      } else {
        final soutenez = _lastSoutenez;
        if (soutenez != null) {
          _warmRemotePhoto(
            soutenez.forSlot(bannerSlot).imageUrl,
            soutenez.revisionMillis,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _cancelGuestActusSignupPrompt();
    AppShellNavigation.unregister();
    if (!widget.guestMode) {
      FeatureFlagsService.notifier.removeListener(_onNavRolloutFlagsChanged);
    }
    _hubHeroWarmSub?.cancel();
    _soutenezWarmSub?.cancel();
    _partnerEncartWarmSub?.cancel();
    _tabSwitchAnim.dispose();
    _navScaleResetTimer?.cancel();
    _navScaleNotifier.dispose();
    DvcrPipDock.shellNavClearance.value = 88;
    DvcrPipDock.shellSuppressFloating.value = false;
    super.dispose();
  }

  void _cancelGuestActusSignupPrompt() {
    _guestActusSignupTimer?.cancel();
    _guestActusSignupTimer = null;
  }

  void _scheduleGuestActusSignupPrompt() {
    _cancelGuestActusSignupPrompt();
    if (!widget.guestMode || _guestSignupPromptShown) return;
    if (_semanticAt(_index) != _MainNavSemantic.articles) return;
    _guestActusSignupTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      unawaited(_presentGuestSignupPrompt());
    });
  }

  Future<void> _presentGuestSignupPrompt() async {
    if (!mounted || !widget.guestMode || _guestSignupPromptShown) return;
    if (_semanticAt(_index) != _MainNavSemantic.articles) return;
    _guestSignupPromptShown = true;
    _cancelGuestActusSignupPrompt();
    await showGuestSignupPromptDialog(
      context,
      onRegister: () => widget.onRequestSignIn?.call(),
    );
  }

  _MainNavSemantic _semanticForShellTab(AppShellTab tab) {
    switch (tab) {
      case AppShellTab.home:
        return _MainNavSemantic.home;
      case AppShellTab.live:
        return _MainNavSemantic.live;
      case AppShellTab.matches:
        return _MainNavSemantic.matches;
      case AppShellTab.articles:
        return _MainNavSemantic.articles;
      case AppShellTab.chat:
        return _MainNavSemantic.chat;
      case AppShellTab.prono:
        return _MainNavSemantic.prono;
    }
  }

  void _handleShellNavigationRequest(AppShellNavigationRequest request) {
    if (request.popRootOverlays) {
      dvcrNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    final semantic = _semanticForShellTab(request.tab);
    _setMainTab(
      _indexForSemantic(semantic),
      matchesSubTab: request.matchesSubTab,
      pronoSubTab: request.pronoSubTab,
    );
    final after = request.afterSelected;
    if (after != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await after();
      });
    }
  }

  void _onNavRolloutFlagsChanged() {
    if (!mounted || widget.guestMode) return;
    final chat = CommunityChatRollout.isVisible;
    final prono = PronoChampionshipRollout.isHubVisible;
    if (chat == _lastChatVisible && prono == _lastPronoVisible) return;

    setState(() {
      final sem = _semanticAt(_index) ?? _MainNavSemantic.home;
      var adjusted = sem;
      if ((sem == _MainNavSemantic.chat && !chat) ||
          (sem == _MainNavSemantic.prono && !prono)) {
        adjusted = _MainNavSemantic.home;
      }
      _index = _indexForSemantic(adjusted);
      _lastChatVisible = chat;
      _lastPronoVisible = prono;
    });
  }

  List<Widget> _indexedStackChildren() => _navEntries()
      .map(
        (e) => KeyedSubtree(
          key: ValueKey(e.semantic),
          child: RepaintBoundary(child: e.child),
        ),
      )
      .toList(growable: false);

  List<_Tab> _bottomTabs() => _navEntries().map((e) => e.tab).toList(growable: false);

  void _setMainTab(int i, {int? matchesSubTab, int? pronoSubTab}) {
    final entries = _navEntries();
    if (widget.guestMode &&
        i >= 0 &&
        i < entries.length &&
        entries[i].guestLocked) {
      _presentGuestGate(entries[i].semantic);
      return;
    }
    final tabs = _bottomTabs();
    final maxIdx = tabs.length - 1;
    final iSafe = i.clamp(0, maxIdx);

    final changed = _index != iSafe;
    if (changed) {
      HapticFeedback.selectionClick();
      setState(() => _index = iSafe);
      _tabSwitchAnim.forward(from: 0);
      _warmVisibleTabPhotos();
    }
    final semantic = _semanticAt(iSafe);
    if (semantic == _MainNavSemantic.home ||
        semantic == _MainNavSemantic.matches) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(FffSyncService.instance.refreshOnCalendarOpen());
      });
    }
    if (_semanticAt(iSafe) == _MainNavSemantic.matches &&
        matchesSubTab != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _matchesScreenKey.currentState?.selectTab(matchesSubTab);
      });
    }
    if (_semanticAt(iSafe) == _MainNavSemantic.prono && pronoSubTab != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PronoRootShell.selectTab(pronoSubTab);
      });
    }
    // Re-tap sur Accueil (ou retour sur cet onglet) : dépile profil / autres
    // écrans poussés sur le Navigator interne de l’onglet Home.
    if (iSafe == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _homeTabNavigatorKey.currentState
            ?.popUntil((route) => route.isFirst);
      });
    }
    if (widget.guestMode) {
      if (_semanticAt(iSafe) == _MainNavSemantic.articles) {
        _scheduleGuestActusSignupPrompt();
      } else {
        _cancelGuestActusSignupPrompt();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_handleSystemBack()) return;
        SystemNavigator.pop();
      },
      child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: (notif) {
          if (notif is ScrollUpdateNotification) {
            final delta = notif.scrollDelta ?? 0;
            if (delta < 0) {
              _navScrollAccum = 0;
              if (_navScaleNotifier.value != 1.0) _navScaleNotifier.value = 1.0;
            } else {
              _navScrollAccum += delta;
              if (_navScrollAccum > 40 && _navScaleNotifier.value != 0.82) {
                _navScaleNotifier.value = 0.82;
              }
            }
          } else if (notif is ScrollEndNotification) {
            _navScrollAccum = 0;
          }
          return false;
        },
        child: Stack(
          children: [
            FadeTransition(
              opacity: _tabSwitchFade,
              child: SlideTransition(
                position: _tabSwitchSlide,
                child: LazyTabStack(
                  index: _index.clamp(0, _bottomTabs().length - 1),
                  children: _indexedStackChildren(),
                ),
              ),
            ),
            const NetworkBanner(),
            // Mini vidéo / podcast : [_DvcrFloatingMediaHost] dans
            // MaterialApp.builder (au-dessus des routes racine, ex. salon).
            if (_globalSearchOpen)
              Positioned.fill(
                child: GlobalSearchScreen(
                  onDismiss: () {
                    setState(() => _globalSearchOpen = false);
                    _publishPipClearance();
                  },
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _hideFloatingNav ? null : _buildBottomNav(),
    ),
    );
  }

  /// Touche retour Android : overlay → page empilée → onglet Accueil → quitter.
  bool _handleSystemBack() {
    if (_globalSearchOpen) {
      setState(() => _globalSearchOpen = false);
      _publishPipClearance();
      return true;
    }
    final root = dvcrNavigatorKey.currentState;
    if (root != null && root.canPop()) {
      root.pop();
      return true;
    }
    final homeNav = _homeTabNavigatorKey.currentState;
    if (_semanticAt(_index) == _MainNavSemantic.home &&
        homeNav != null &&
        homeNav.canPop()) {
      homeNav.pop();
      return true;
    }
    if (_semanticAt(_index) == _MainNavSemantic.prono &&
        PronoRootShell.maybePopNested()) {
      return true;
    }
    if (_semanticAt(_index) != _MainNavSemantic.home) {
      _setMainTab(_indexForSemantic(_MainNavSemantic.home));
      return true;
    }
    return false;
  }

  Widget _buildBottomNav() {
    final tabs = _bottomTabs();
    final navHeight = tabs.length >= 6 ? 60.0 : 54.0;
    const radius = 36.0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: ValueListenableBuilder<double>(
          valueListenable: _navScaleNotifier,
          builder: (context, scale, child) => AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
          child: Container(
          height: navHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              // Ombre profonde — effet "suspendu"
              BoxShadow(
                color: Colors.black.withAlpha(32),
                blurRadius: 36,
                spreadRadius: -2,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: Colors.black.withAlpha(12),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              children: [
                // ── Layers décoratifs : IgnorePointer pour ne jamais absorber les taps
                // 1. Blur fort
                Positioned.fill(
                  child: IgnorePointer(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 42, sigmaY: 42),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                // 2. Fill verre chaud translucide
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: const Color(0xFFF8F6F2).withAlpha(172),
                    ),
                  ),
                ),
                // 3. Reflet spéculaire
                Positioned(
                  top: 0, left: 0, right: 0,
                  height: navHeight * 0.52,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withAlpha(150),
                            Colors.white.withAlpha(30),
                            Colors.white.withAlpha(0),
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                // ── 4. Contenu des onglets (seul layer qui répond aux taps)
                SizedBox(
                  height: navHeight,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Row(
                      children: List.generate(tabs.length, _buildTab),
                    ),
                  ),
                ),
                // 5. Bordure prismatique irisée
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _LiquidGlassBorderPainter(radius: radius),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ), // ValueListenableBuilder
      ),
    );
  }

  void _onBottomTabTap(int i) {
    final entries = _navEntries();
    if (i < 0 || i >= entries.length) return;
    if (widget.guestMode && entries[i].guestLocked) {
      _presentGuestGate(entries[i].semantic);
      return;
    }
    _setMainTab(i);
    if (_semanticAt(i) == _MainNavSemantic.matches) {
      _openCalendarOnList();
    }
  }

  /// L’onglet bas Calendrier ouvre toujours la liste « À venir »
  /// (Favoris si une équipe est choisie, sinon Régional 1).
  void _openCalendarOnList() {
    final state = _matchesScreenKey.currentState;
    if (state != null) {
      state.showListLanding();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_semanticAt(_index) != _MainNavSemantic.matches) return;
      _matchesScreenKey.currentState?.showListLanding();
    });
  }

  Widget _navTabIcon(_Tab tab, {required bool selected, required bool locked}) {
    Widget icon = Icon(
      selected ? tab.activeIcon : tab.icon,
      size: 22,
      color: locked
          ? AppColorsLight.textMuted.withValues(alpha: 0.42)
          : (selected ? AppColors.green : AppColorsLight.textMuted),
    );
    if (locked) {
      icon = Opacity(opacity: 0.4, child: icon);
    }
    return icon;
  }

  Widget _buildTab(int i) {
    final entries = _navEntries();
    final tab = entries[i].tab;
    final locked = widget.guestMode && entries[i].guestLocked;
    final selected = _index == i;

    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 62;
          final label = compact && tab.shortLabel != null
              ? tab.shortLabel!
              : tab.label;

          return GestureDetector(
            onTap: () => _onBottomTabTap(i),
            behavior: HitTestBehavior.opaque,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(
                    horizontal: selected ? 11 : 10,
                    vertical: selected ? 5 : 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected && !locked
                        ? AppColors.green.withAlpha(26)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: selected && !locked
                        ? [
                            BoxShadow(
                              color: AppColors.green.withAlpha(36),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: AnimatedScale(
                    scale: selected && !locked ? 1.045 : 1.0,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    child: _navTabIcon(tab, selected: selected, locked: locked),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  style: GoogleFonts.inter(
                    fontSize: compact ? 8 : 9,
                    fontWeight: selected && !locked
                        ? FontWeight.w800
                        : FontWeight.w500,
                    letterSpacing: selected ? 0.4 : 0.35,
                    color: locked
                        ? AppColorsLight.textMuted.withValues(alpha: 0.38)
                        : (selected
                            ? AppColors.green
                            : AppColorsLight.textMuted),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HomeNavStackObserver extends NavigatorObserver {
  final VoidCallback onStackChanged;

  _HomeNavStackObserver({required this.onStackChanged});

  void _notify() {
    // Defer to after the navigator frame so canPop() is up to date.
    WidgetsBinding.instance.addPostFrameCallback((_) => onStackChanged());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _notify();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _notify();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _notify();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _notify();
}

/// Bordure prismatique / irisée pour l'effet liquid glass.
/// Dessine un trait arrondi avec un dégradé qui simule la réfraction de la
/// lumière sur les bords d'un verre (blanc → bleu glace → blanc → rose → mint).

