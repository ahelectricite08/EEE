part of 'main.dart';

class DVCRApp extends StatelessWidget {
  final Future<void> bootstrap;

  const DVCRApp({super.key, required this.bootstrap});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: dvcrNavigatorKey,
      title: 'DVCR',
      debugShowCheckedModeBanner: false,
      theme: DVCRTheme.lightTheme,
      // FR app-wide : les pickers admin héritent de ça.
      // Ne PAS repasser locale: à showDatePicker (Localizations.override
      // async → crash DatePickerDialog / No MaterialLocalizations).
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Portail admin = build navigateur seulement (kIsWeb).
      // Tablette Android, DeX, multi-fenêtre, largeur > 800 : shell mobile.
      // kIsWeb est une constante de compilation, jamais vrai dans l’APK.
      home: kIsWeb
          ? AdminWebScreen(bootstrap: bootstrap)
          : _AppEntry(bootstrap: bootstrap),
      routes: buildDvcrAppRoutes(),
      builder: (context, child) {
        Widget wrapped = NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification ||
                notification is ScrollUpdateNotification) {
              AppHourlyPresenceService.instance.onScrollActivity();
            }
            return false;
          },
          child: child ?? const SizedBox.shrink(),
        );
        // Mobile : hosts au-dessus du Navigator (salon chat, splash, etc.).
        if (!kIsWeb) {
          wrapped = SizedBox.expand(
            child: Stack(
              fit: StackFit.expand,
              children: [
                wrapped,
                // Mini vidéo / podcast : au-dessus des routes racine, sous
                // les overlays cinéma / partage (qui doivent tout couvrir).
                const _DvcrFloatingMediaHost(),
                const LineupCinematicHost(),
                const MatchSheetShareHost(),
              ],
            ),
          );
        }
        return wrapped;
      },
    );
  }
}

// ── Point d'entrée : actus invité → inscription (option) → app ─────────────────
// Flux :
//   1. Pas connecté  → MainNavigation mode invité (actus), compte optionnel
//   2. Connecté      → MainNavigation
enum _Phase { loading, register, guest, app }

class _AppEntry extends ConsumerStatefulWidget {
  final Future<void> bootstrap;

  const _AppEntry({required this.bootstrap});
  @override
  ConsumerState<_AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends ConsumerState<_AppEntry>
    with WidgetsBindingObserver {
  _Phase _phase = _Phase.loading;
  StreamSubscription<AuthSession?>? _authSub;
  StreamSubscription<Map<String, dynamic>>? _versionPolicySub;
  AuthSession? _currentSession;
  bool _bootstrapReady = false;
  bool _guestBrowsing = false;
  bool _authAttached = false;
  bool _versionWatchAttached = false;
  int _resolveVersion = 0;
  AppVersionEvaluation _versionEval = AppVersionEvaluation.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startBootstrap());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _versionPolicySub?.cancel();
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    if (AndroidRuntimeProfile.lowRam) {
      unawaited(DvcrVideoSession.instance.close());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(LiveMatchActivityService.syncNow(hardRefresh: true));
      unawaited(AppHourlyPresenceService.instance.ping());
      // Chaque retour foreground → check Open-Meteo (debounce anti-spam).
      unawaited(MatchWeatherService.instance.refreshFromAppOpen());
    }
  }

  Future<void> _refreshVersionGate() async {
    final eval = await AppVersionPolicyService.evaluateCurrent();
    if (!mounted) return;
    setState(() => _versionEval = eval);
  }

  Future<void> _startBootstrap() async {
    var timedOut = false;
    try {
      await widget.bootstrap.timeout(const Duration(seconds: 20));
    } catch (e, st) {
      timedOut = true;
      debugPrint('DVCR: bootstrap wait: $e\n$st');
    }
    if (!mounted) return;
    await _openAfterBootstrap();
    if (!timedOut || !mounted) return;
    // Firebase encore en cours : réattacher l’auth dès qu’il finit,
    // sinon l’utilisateur resterait invité après un démarrage lent.
    unawaited(
      widget.bootstrap.then((_) async {
        if (!mounted) return;
        await _openAfterBootstrap();
      }).catchError((Object e, StackTrace st) {
        debugPrint('DVCR: bootstrap late: $e\n$st');
      }),
    );
  }

  Future<void> _openAfterBootstrap() async {
    _attachAuth();
    _attachVersionWatch();
    // La gate version ne bloque plus le splash : l’écran forcé arrive
    // dès que Firestore répond, l’accueil s’ouvre sur le cache.
    unawaited(_refreshVersionGate().timeout(const Duration(seconds: 8)).catchError(
      (Object e, StackTrace st) {
        debugPrint('DVCR: version gate: $e\n$st');
      },
    ));
    if (!mounted) return;
    _bootstrapReady = true;
    try {
      await _resolveForCurrentUser();
    } catch (e, st) {
      debugPrint('DVCR: resolve entry: $e\n$st');
      if (!mounted || _phase != _Phase.loading) return;
      setState(() => _phase = _Phase.guest);
    }
  }

  void _attachVersionWatch() {
    if (_versionWatchAttached) return;
    try {
      _versionPolicySub = AppVersionPolicyService.configStream().listen(
        (_) {
          unawaited(_refreshVersionGate());
        },
        onError: (Object e, StackTrace st) {
          debugPrint('DVCR: version policy stream: $e\n$st');
        },
      );
      _versionWatchAttached = true;
    } catch (e, st) {
      debugPrint('DVCR: version watch: $e\n$st');
    }
  }

  void _attachAuth() {
    if (_authAttached) return;
    try {
      final authRepo = ref.read(authRepositoryProvider);
      _currentSession = authRepo.currentSession;
      _authSub = authRepo.watchSession().listen((session) {
        if (!mounted) {
          return;
        }
        _currentSession = session;
        if (session != null) {
          _guestBrowsing = false;
          unawaited(FcmTokenService.syncToken());
          unawaited(AppHourlyPresenceService.instance.ping());
        }
        if (_bootstrapReady) {
          unawaited(_resolveForCurrentUser());
        }
      }, onError: (Object e, StackTrace st) {
        debugPrint('DVCR: auth stream: $e\n$st');
      });
      _authAttached = true;
    } catch (e) {
      debugPrint('DVCR: auth attach: $e');
    }
  }

  Future<void> _resolveForCurrentUser() async {
    try {
      _currentSession = ref.read(authRepositoryProvider).currentSession;
    } catch (e, st) {
      debugPrint('DVCR: current session: $e\n$st');
      _currentSession = null;
    }
    final ticket = ++_resolveVersion;
    final session = _currentSession;
    final next = session == null
        ? (_guestBrowsing ? _Phase.register : _Phase.guest)
        : _Phase.app;
    if (!mounted || ticket != _resolveVersion) {
      return;
    }
    if (_phase != next) {
      setState(() => _phase = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_versionEval.mustBlock && _versionEval.required != null) {
      return ForceUpdateScreen(
        update: _versionEval.required!,
        onRetry: () => _refreshVersionGate(),
      );
    }

    final Widget phaseChild;
    switch (_phase) {
      case _Phase.loading:
        phaseChild = const _SplashScreen();
        break;
      case _Phase.register:
        phaseChild = RegisterScreen(
          onRegistered: () {
            if (!mounted) return;
            _guestBrowsing = false;
            _currentSession = ref.read(authRepositoryProvider).currentSession;
            unawaited(_resolveForCurrentUser());
          },
          onBrowseArticlesAsGuest: () {
            if (!mounted) return;
            setState(() {
              _guestBrowsing = false;
              _phase = _Phase.guest;
            });
          },
          onBackToGuest: () {
            if (!mounted) return;
            setState(() {
              _guestBrowsing = false;
              _phase = _Phase.guest;
            });
          },
        );
        break;
      case _Phase.guest:
        phaseChild = MainNavigation(
          guestMode: true,
          onRequestSignIn: () {
            if (!mounted) return;
            setState(() {
              _guestBrowsing = true;
              _phase = _Phase.register;
            });
          },
        );
        break;
      case _Phase.app:
        phaseChild = const MainNavigation();
        break;
    }

    final base = Theme.of(context).scaffoldBackgroundColor;
    final optional = _versionEval.optional;
    Widget body = ColoredBox(
      color: base,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
          return Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: <Widget>[
              ColoredBox(color: base),
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.024),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey<_Phase>(_phase),
          child: phaseChild,
        ),
      ),
    );

    if (optional != null) {
      body = Stack(
        fit: StackFit.expand,
        children: [
          body,
          Align(
            alignment: Alignment.topCenter,
            child: AppUpdateOptionalBanner(
              prompt: optional,
              onDismissed: _refreshVersionGate,
            ),
          ),
        ],
      );
    }

    // Écran promo adhésion : guest + app (pas loading / register).
    final splashActive =
        _phase == _Phase.guest || _phase == _Phase.app;
    if (splashActive) {
      body = Stack(
        fit: StackFit.expand,
        children: [
          body,
          AdhesionSplashOverlay(active: splashActive),
        ],
      );
    }

    return body;
  }
}

enum _MainNavSemantic { home, live, matches, articles, chat, prono }

String _guestGateKicker(_MainNavSemantic semantic) {
  switch (semantic) {
    case _MainNavSemantic.home:
      return 'ACCUEIL';
    case _MainNavSemantic.live:
      return 'DVCR TV';
    case _MainNavSemantic.matches:
      return 'CALENDRIER';
    case _MainNavSemantic.articles:
      return 'ACTUS';
    case _MainNavSemantic.chat:
      return 'TRIBUNE';
    case _MainNavSemantic.prono:
      return 'PRONOS';
  }
}

String _guestGateBody(_MainNavSemantic semantic) {
  switch (semantic) {
    case _MainNavSemantic.home:
      return 'Le fil du club — match du jour, émissions et vidéos — est réservé aux membres.';
    case _MainNavSemantic.live:
      return 'Les directs, les replays et les shorts DVCR TV s’ouvrent avec un compte.';
    case _MainNavSemantic.matches:
      return 'Calendrier, fiches de match et classements demandent une inscription.';
    case _MainNavSemantic.articles:
      return 'Les actus se lisent librement. Un compte permet de commenter.';
    case _MainNavSemantic.chat:
      return 'La tribune est le salon des membres : échanges et communauté.';
    case _MainNavSemantic.prono:
      return 'Les pronos du week-end sont ouverts aux comptes DVCR.';
  }
}

class _NavEntry {
  final _MainNavSemantic semantic;
  final Widget child;
  final _Tab tab;
  final bool guestLocked;

  const _NavEntry({
    required this.semantic,
    required this.child,
    required this.tab,
    this.guestLocked = false,
  });
}


