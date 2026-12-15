part of '../home_screen.dart';

void _openHomeMatchDetail(BuildContext context, MatchModel match) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => MatchDetailScreen(match: match)),
  );
}

Future<void> _launchHomeExternal(String raw) async {
  final clean = YoutubeParser.sanitizeShareUrl(raw);
  final uri = Uri.tryParse(clean);
  if (uri == null || !uri.hasScheme) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

void _openHomeBilletterie(BuildContext context, Uri uri) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => InAppWebScreen(title: 'Billetterie', uri: uri),
    ),
  );
}

/// Effectif / billetterie club → WebView in-app (pas le navigateur externe).
void _openHomeClubLink(
  BuildContext context,
  String raw, {
  String title = 'CS Sedan',
}) {
  final clean = YoutubeParser.sanitizeShareUrl(raw);
  final uri = Uri.tryParse(clean);
  if (uri == null || !uri.hasScheme) return;
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();
  if (host.contains('cs-sedan.fr') &&
      (path.contains('effectifs') || path.contains('billetterie'))) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InAppWebScreen(
          title: path.contains('billetterie') ? 'Billetterie' : title,
          uri: uri,
        ),
      ),
    );
    return;
  }
  unawaited(_launchHomeExternal(raw));
}

/// « À l’affiche » : une seule carte (direct ou prochain match Sedan) en tête.
/// Pendant un direct, c’est le **seul** endroit avec score, minute et faits de jeu.
class _HomeAfficheSection extends StatefulWidget {
  final VoidCallback onShowStats;
  final void Function(int initialTab) onOpenLiveMatch;

  /// Admin / CM : crayon pour corriger date / heure (match ou événement).
  final bool canManage;

  /// Admin : affiche le hub sandbox `isTest` (invisible pour les autres).
  final bool includeTestLive;

  const _HomeAfficheSection({
    required this.onShowStats,
    required this.onOpenLiveMatch,
    this.canManage = false,
    this.includeTestLive = false,
  });

  @override
  State<_HomeAfficheSection> createState() => _HomeAfficheSectionState();
}

class _HomeAfficheSectionState extends State<_HomeAfficheSection> {
  Timer? _minuteTick;

  @override
  void initState() {
    super.initState();
    // Le chrono tourne côté client : on rafraîchit la minute sans nouveau listener.
    _minuteTick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && const HomeLiveHubAdapter().latest.isMatchLive) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _minuteTick?.cancel();
    super.dispose();
  }

  List<Widget> _liveActions(HomeAfficheState state) {
    if (!state.isLive) return const [];
    final d = state.liveDetails;
    final match = state.match;
    final shareUrl = state.watchUrl;
    return [
      if (d != null && d.statsAvailable)
        HomeLiveChip(
          icon: Icons.bar_chart_rounded,
          label: 'STATS',
          onTap: widget.onShowStats,
        ),
      if (d != null)
        HomeLiveChip(
          icon: Icons.groups_rounded,
          label: 'COMPO',
          onTap: () => showLiveCompoSheet(context),
        ),
      if (d != null && d.radioLive && !state.canWatch)
        const _HomeLiveRadioChip(),
      if (match != null && shareUrl != null)
        HomeLiveChip(
          icon: Icons.ios_share_rounded,
          label: 'PARTAGER',
          onTap: () => DvcrShare.share(
            calendarLiveShareText(match, shareUrl),
            context: context,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SeasonLifecycleConfig>(
      stream: SeasonLifecycleService.stream(),
      builder: (context, lifeSnap) {
        final life = lifeSnap.data ?? SeasonLifecycleConfig.defaults;
        if (life.betweenSeasons) {
          return _HomeBetweenSeasonsFeaturedBody(config: life);
        }
        return StreamBuilder<LiveHubState>(
          stream: const HomeLiveHubAdapter().watch(),
          initialData: const HomeLiveHubAdapter().latest,
          builder: (context, hubSnap) {
            final hub = hubSnap.data ?? LiveHubState.empty;
            final catalog = const HomeMatchCatalogAdapter();
            final calendar = CalendarEventsService.instance;
            return ListenableBuilder(
              listenable: Listenable.merge([catalog.listenable, calendar]),
              builder: (context, _) {
                final state = resolveHomeAffiche(
                  upcoming: catalog.upcoming,
                  results: catalog.results,
                  hub: hub,
                  now: DateTime.now(),
                  events: calendar.events,
                  categories: calendar.categories,
                  includeTestLive: widget.includeTestLive,
                );
                if (state.kind == HomeAfficheKind.none) {
                  return const SizedBox.shrink();
                }
                final match = state.match;
                final event = state.event;
                final canEditMatch = match != null &&
                    match.id.trim().isNotEmpty &&
                    match.id != homeLiveHubSyntheticId;
                final onEdit = widget.canManage &&
                        (event != null || canEditMatch)
                    ? () => _editHomeAffiche(
                          context,
                          match: match,
                          event: event,
                        )
                    : null;
                final billetterieUri = match == null || state.isLive
                    ? null
                    : MatchTicketingService.instance.lastKnown.discreetHomeUri(
                        sedanIsHome: isSedanTeam(match.team1),
                        isR1Championship:
                            MatchCompetition.isPronoChampionshipPoule(
                          match.competition,
                        ),
                      );
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    HomeTheme.gutter,
                    4,
                    HomeTheme.gutter,
                    0,
                  ),
                  child: HomeScaleOnPress(
                    child: HomeAfficheCard(
                      state: state,
                      liveActions: _liveActions(state),
                      onAvantMatchTap: _openDvcrYoutubeChannel,
                      onBilletterieTap: billetterieUri == null
                          ? null
                          : () => _openHomeBilletterie(context, billetterieUri),
                      onEdit: onEdit,
                      onTap: () => event != null
                          ? _showHomeCalendarEventSheet(context, event)
                          : _showHomeAfficheSheet(
                              context,
                              state,
                              hub: hub,
                              onShowStats: widget.onShowStats,
                              onOpenLiveMatch: widget.onOpenLiveMatch,
                            ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _HomeLiveRadioChip extends StatelessWidget {
  const _HomeLiveRadioChip();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LiveRadioService.instance,
      builder: (context, _) {
        final radio = LiveRadioService.instance;
        final listening = radio.isListening;
        final connecting = radio.isConnecting;
        return HomeLiveChip(
          icon: connecting
              ? Icons.hourglass_top_rounded
              : listening
                  ? Icons.stop_rounded
                  : Icons.headphones_rounded,
          label: connecting
              ? 'CONNEXION…'
              : listening
                  ? 'EN DIRECT — AUDIO'
                  : 'ÉCOUTER EN AUDIO',
          active: listening,
          onTap: connecting
              ? null
              : () async {
                  try {
                    if (listening) {
                      await radio.stop();
                    } else {
                      await radio.startListening();
                    }
                  } catch (e) {
                    if (!context.mounted) return;
                    showDvcrErrorToast(
                      context,
                      LiveRadioService.userFacingMessage(e),
                    );
                  }
                },
        );
      },
    );
  }
}

/// Admin / CM : événement → [showCalendarEventEditor] ; match → fiche admin
/// ([MatchEditorScreen], date / heure incluses).
Future<void> _editHomeAffiche(
  BuildContext context, {
  MatchModel? match,
  CalendarEvent? event,
}) async {
  if (event != null) {
    final saved = await showCalendarEventEditor(context, event: event);
    if (saved == true && context.mounted) {
      showDvcrSuccessToast(context, 'Événement enregistré.');
    }
    return;
  }
  if (match == null) return;
  final id = match.id.trim();
  if (id.isEmpty || id == homeLiveHubSyntheticId) {
    if (!context.mounted) return;
    showDvcrInfoToast(
      context,
      'Lie ce direct à un match du calendrier pour l’éditer.',
    );
    return;
  }
  try {
    final snap = await FirebaseFirestore.instance
        .collection('matches')
        .doc(id)
        .get();
    if (!context.mounted) return;
    if (!snap.exists) {
      showDvcrErrorToast(context, 'Match introuvable');
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MatchEditorScreen(doc: snap),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    showDvcrErrorToast(context, 'Impossible d’ouvrir l’éditeur : $e');
  }
}

Future<void> _showHomeAfficheSheet(
  BuildContext context,
  HomeAfficheState state, {
  required LiveHubState hub,
  required VoidCallback onShowStats,
  required void Function(int initialTab) onOpenLiveMatch,
}) {
  final match = state.match;
  if (match == null) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: HomeTheme.scaffold,
    shape: homeSheetShape,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (sheetCtx) {
      final details = state.liveDetails;
      void closeThen(void Function() action) {
        Navigator.of(sheetCtx).pop();
        action();
      }

      return _HomeReminderScope(
        match: match,
        enabled: !state.isLive &&
            match.id != homeLiveHubSyntheticId &&
            isSedanMatch(match),
        builder: (_, reminder) => SingleChildScrollView(
          child: HomeAfficheSheetBody(
            state: state,
            actions: _homeMatchSheetActions(
              context,
              sheetCtx,
              match,
              phase:
                  state.isLive ? HomeMatchPhase.live : HomeMatchPhase.upcoming,
              now: DateTime.now(),
              hub: hub,
              watchUrl: state.watchUrl,
              reminder: reminder,
              liveExtras: [
                if (state.isLive && details != null && details.statsAvailable)
                  HomeSheetAction(
                    icon: Icons.bar_chart_rounded,
                    title: 'Stats en direct',
                    subtitle: 'Possession, tirs, cartons',
                    onTap: () => closeThen(onShowStats),
                  ),
                if (state.isLive)
                  HomeSheetAction(
                    icon: Icons.groups_rounded,
                    title: 'Voir la compo',
                    subtitle: 'Sedan et l’adversaire',
                    onTap: () => closeThen(() => showLiveCompoSheet(context)),
                  ),
              ],
              openDetail: state.isLive ? () => onOpenLiveMatch(0) : null,
            ),
          ),
        ),
      );
    },
  );
}

/// Lien YouTube d’un match : flux du direct s’il le couvre, sinon `youtubeUrl`.
HomeAfficheState _homeStateForMatch(
  MatchModel m,
  LiveHubState hub,
  DateTime now,
) {
  final s = resolveHomeAffiche(
    upcoming: [m],
    results: const [],
    hub: hub,
    now: now,
  );
  if (s.match?.id == m.id) return s;
  final raw = m.youtubeUrl?.trim() ?? '';
  return HomeAfficheState.next(
    match: m,
    watchUrl: raw.isEmpty ? null : YoutubeParser.canonicalUrl(raw),
  );
}

void _openHomeReplay(BuildContext context, MatchModel m) {
  final id = (m.replayVideoId ?? '').trim().isNotEmpty
      ? m.replayVideoId!.trim()
      : (YoutubeParser.extractId(m.youtubeUrl ?? '')?.trim() ?? '');
  if (id.isEmpty) return;
  unawaited(openHomeVideosPage(context, videoId: id));
}

/// Groupe d’actions d’un match (feuilles À l’affiche et semaine).
List<HomeSheetAction> _homeMatchSheetActions(
  BuildContext context,
  BuildContext sheetCtx,
  MatchModel match, {
  required HomeMatchPhase phase,
  required DateTime now,
  LiveHubState hub = LiveHubState.empty,
  String? watchUrl,
  _HomeReminder? reminder,
  List<HomeSheetAction> liveExtras = const [],
  VoidCallback? openDetail,
}) {
  void closeThen(void Function() action) {
    Navigator.of(sheetCtx).pop();
    action();
  }

  final realMatch = match.id != homeLiveHubSyntheticId;
  final upcoming = phase == HomeMatchPhase.upcoming;
  final liveShare = phase == HomeMatchPhase.live
      ? (watchUrl ?? calendarLiveShareUrl(match, hub: hub))
      : null;
  final prono = calendarMatchActions(
    match,
    now: now,
    pronoOpen: PronoChampionshipRollout.isHubVisible,
    hub: hub,
  );
  final avantMatch = upcoming && isSedanMatch(match)
      ? homeAvantMatchFor(HomeAfficheState.next(match: match), now: now)
      : null;
  final replayId = match.replayVideoId?.trim() ?? '';
  final ticketing = MatchTicketingService.instance.lastKnown;
  final billetterieUri = upcoming
      ? ticketing.discreetHomeUri(
          sedanIsHome: isSedanTeam(match.team1),
          isR1Championship:
              MatchCompetition.isPronoChampionshipPoule(match.competition),
        )
      : null;
  return [
    if (reminder != null)
      HomeSheetAction(
        icon: Icons.notifications_rounded,
        title: 'Me rappeler',
        subtitle: reminder.subtitle,
        toggleValue: reminder.on,
        onToggle: reminder.onToggle == null ? null : (_) => reminder.onToggle!(),
      ),
    if (watchUrl != null)
      HomeSheetAction.youtube(
        live: phase == HomeMatchPhase.live,
        onTap: () => _launchHomeExternal(watchUrl),
      ),
    if (avantMatch != null)
      HomeSheetAction(
        icon: Icons.mic_none_rounded,
        title: 'L’avant-match DVCR',
        subtitle: avantMatch.subtitle,
        primary: avantMatch.onAir,
        onTap: _openDvcrYoutubeChannel,
      ),
    if (billetterieUri != null)
      HomeSheetAction(
        icon: Icons.confirmation_number_outlined,
        title: 'Billetterie',
        subtitle: 'Réserver sur cs-sedan.fr',
        onTap: () => closeThen(
          () => _openHomeBilletterie(context, billetterieUri),
        ),
      ),
    ...liveExtras,
    if (phase == HomeMatchPhase.result && replayId.isNotEmpty)
      HomeSheetAction(
        icon: Icons.play_arrow_rounded,
        title: 'Replay',
        subtitle: 'Le match en vidéo',
        primary: true,
        onTap: () => closeThen(() => _openHomeReplay(context, match)),
      ),
    if (upcoming && realMatch && prono.pronoCanStart)
      HomeSheetAction(
        icon: Icons.sports_soccer_rounded,
        title: 'Faire mon prono',
        subtitle: 'Score, buteur, homme du match',
        onTap: () => closeThen(
          () => openPronoForMatch(
            context,
            matchId: match.id,
            competition: match.competition,
            team1: match.team1,
            team2: match.team2,
            matchDate: match.date,
          ),
        ),
      )
    else if (upcoming && realMatch && prono.pronoSoon)
      HomeSheetAction(
        icon: Icons.sports_soccer_rounded,
        title: pronoOpensInLabel(match.date, now: now),
        subtitle: 'Ouverture 7 jours avant le match',
        onTap: () => closeThen(
          () => openPronoForMatch(
            context,
            matchId: match.id,
            competition: match.competition,
            team1: match.team1,
            team2: match.team2,
            matchDate: match.date,
            now: now,
          ),
        ),
      ),
    if (realMatch &&
        PronoChampionshipRollout.isHubVisible &&
        prono.compoCanStart)
      HomeSheetAction(
        icon: Icons.groups_rounded,
        title: 'Faire ma compo',
        subtitle: 'Les 11 titulaires de Sedan',
        onTap: () => closeThen(() => openCompoForMatch(context, match)),
      )
    else if (realMatch &&
        PronoChampionshipRollout.isHubVisible &&
        prono.compoSoon)
      HomeSheetAction(
        icon: Icons.groups_rounded,
        title: compoOpensInLabel(match.date, now: now),
        subtitle: 'Ouverture 7 jours avant le match',
        onTap: () => closeThen(() => openCompoForMatch(context, match)),
      ),
    if (realMatch)
      HomeSheetAction(
        icon: Icons.article_outlined,
        title: 'Voir la fiche du match',
        subtitle: 'Compo, stats, infos pratiques',
        onTap: () => closeThen(
          openDetail ?? () => _openHomeMatchDetail(context, match),
        ),
      ),
    HomeSheetAction(
      icon: Icons.ios_share_rounded,
      title: liveShare == null
          ? 'Partager ce match'
          : calendarShareUrlIsYoutube(liveShare)
              ? 'Partager le lien YouTube'
              : 'Partager le direct',
      onTap: () => DvcrShare.share(
        liveShare == null
            ? ShareHelper.matchText(match)
            : calendarLiveShareText(match, liveShare),
        context: sheetCtx,
      ),
    ),
  ];
}

class _HomeReminder {
  final bool on;
  final String subtitle;
  final VoidCallback? onToggle;

  const _HomeReminder({
    required this.on,
    required this.subtitle,
    this.onToggle,
  });
}

/// Rappel local d’un match (favori + notification programmée) pour la ligne
/// « Me rappeler ». `null` si désactivé ou trop tard pour programmer.
class _HomeReminderScope extends StatefulWidget {
  final MatchModel match;
  final bool enabled;
  final Widget Function(BuildContext context, _HomeReminder? reminder) builder;

  const _HomeReminderScope({
    required this.match,
    required this.enabled,
    required this.builder,
  });

  @override
  State<_HomeReminderScope> createState() => _HomeReminderScopeState();
}

class _HomeReminderScopeState extends State<_HomeReminderScope> {
  StreamSubscription<bool>? _sub;
  MatchReminderMode _mode = MatchReminderMode.hourBefore;
  bool _on = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    _sub = FavoritesService.watchIsFavorite(FavoriteType.match, widget.match.id)
        .listen(
      (v) {
        if (mounted && !_busy) setState(() => _on = v);
      },
      onError: (_) {},
    );
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _mode = MatchReminderMode.fromKey(
          p.getString('notif_match_remind_mode'),
        );
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final was = _on;
    setState(() {
      _busy = true;
      _on = !was;
    });
    try {
      await _toggleHomeMatchReminder(context, widget.match, was);
    } catch (e) {
      debugPrint('[HomeReminder] ${widget.match.id}: $e');
      if (mounted) setState(() => _on = was);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.builder(context, null);
    final kickoff = widget.match.date;
    final fireAt = _mode.fireAt(kickoff, now: DateTime.now());
    if (fireAt == null && !_on) return widget.builder(context, null);
    return widget.builder(
      context,
      _HomeReminder(
        on: _on,
        subtitle: fireAt == null
            ? 'Rappel activé'
            : _mode.reminderSubtitle(kickoff, fireAt),
        onToggle: _busy ? null : _toggle,
      ),
    );
  }
}

Future<void> _openDvcrYoutubeChannel() async {
  var url = SocialLinkUrls.youtube;
  try {
    final specs = await SocialLinksSettings.watchVisible()
        .first
        .timeout(const Duration(seconds: 3));
    for (final s in specs) {
      if (s.id == 'youtube' && s.isOpenable) {
        url = s.url.trim();
        break;
      }
    }
  } catch (_) {}
  await _launchHomeExternal(url);
}

Future<void> _toggleHomeMatchReminder(
  BuildContext context,
  MatchModel m,
  bool reminderOn,
) async {
  if (reminderOn) {
    await FavoritesService.toggle(
      type: FavoriteType.match,
      itemId: m.id,
      title: '${m.team1} vs ${m.team2}',
      subtitle: m.competition,
      routeHint: 'match',
    );
    await NotificationService.cancelMatchReminder(m.id);
    if (context.mounted) {
      showDvcrInfoToast(context, 'Rappel retiré.');
    }
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final mode = MatchReminderMode.fromKey(
    prefs.getString('notif_match_remind_mode'),
  );
  await FavoritesService.toggle(
    type: FavoriteType.match,
    itemId: m.id,
    title: '${m.team1} vs ${m.team2}',
    subtitle: m.competition,
    routeHint: 'match',
    extra: {
      'team1': m.team1,
      'team2': m.team2,
      'date': m.date.toIso8601String(),
      'reminderMode': mode.key,
    },
  );
  await NotificationService.scheduleMatchReminder(
    matchId: m.id,
    team1: m.team1,
    team2: m.team2,
    matchDate: m.date,
    mode: mode,
  );
  if (context.mounted) {
    showDvcrSuccessToast(
      context,
      'Rappel programmé ${mode.label.toLowerCase()}.',
    );
  }
}

// ── Cette semaine ───────────────────────────────────────────────────────────

/// Semaine lun → dim, balayable (−8 / +12 semaines). Peint tout de suite avec
/// le cache Sedan ([MatchController]), puis complète par **une** lecture bornée
/// à la semaine visible (R1 + R2), différée au démarrage puis à l’arrêt du
/// balayage — pas de listener. Les événements hors match viennent d’une seule
/// lecture couvrant toute la plage ([CalendarEventsService]).
class _HomeWeekSection extends StatefulWidget {
  /// Admin / CM : crayon pour gérer émissions, DVCR FC, etc.
  final bool canManageEvents;

  const _HomeWeekSection({this.canManageEvents = false});

  @override
  State<_HomeWeekSection> createState() => _HomeWeekSectionState();
}

class _HomeWeekSectionState extends State<_HomeWeekSection> {
  /// Toute la plage balayable (−8…+12), une lecture ponctuelle — pas de
  /// listener, pas une requête par page (sinon janvier restait vide tant que
  /// la page n’avait pas fini de charger, ou si le cache d’une page manquait).
  static List<MatchModel>? _stripMatches;
  static DateTime? _stripLoadedAt;
  static Future<List<MatchModel>>? _inflight;
  static const _maxAge = Duration(minutes: 15);

  final _pager = PageController(initialPage: homeWeekPageForOffset(0));
  HomeWeekFilter _filter = HomeWeekFilter.favoris;
  int _offset = 0;
  Timer? _deferred;

  @override
  void initState() {
    super.initState();
    _deferred = Timer(AndroidRuntimeProfile.postFrameHeavyDelay, () {
      _ensureStripLoaded();
      CalendarEventsService.instance.ensureLoaded();
    });
  }

  @override
  void dispose() {
    _deferred?.cancel();
    _pager.dispose();
    super.dispose();
  }

  Future<void> _ensureStripLoaded({bool force = false}) async {
    final at = _stripLoadedAt;
    if (!force &&
        _stripMatches != null &&
        at != null &&
        DateTime.now().difference(at) < _maxAge) {
      return;
    }
    final now = DateTime.now();
    final range = homeWeekStripFetchRange(now);
    try {
      final list = await (_inflight ??= MatchService.fetchInDateRange(
        startInclusive: range.start,
        endExclusive: range.end,
        includeR2: true,
      ));
      _stripMatches = list;
      _stripLoadedAt = DateTime.now();
    } catch (e) {
      debugPrint('[HomeWeek] strip fetch: $e');
      // Ne pas figer un échec : un nouveau balayage pourra retenter.
      if (_stripMatches == null) _stripLoadedAt = null;
    } finally {
      _inflight = null;
    }
    if (mounted) setState(() {});
  }

  void _onPageChanged(int page) {
    final offset = homeWeekOffsetForPage(page);
    setState(() => _offset = offset);
    // Si la plage n’est pas encore là (démarrage lent / erreur), retente.
    if (_stripMatches == null) {
      _deferred?.cancel();
      _deferred = Timer(const Duration(milliseconds: 200), () {
        if (mounted) _ensureStripLoaded();
      });
    }
  }

  void _backToToday() {
    _pager.animateToPage(
      homeWeekPageForOffset(0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _onFilter(HomeWeekFilter f) {
    if (f == _filter) return;
    setState(() => _filter = f);
  }

  void _openDay(HomeWeekDay day) {
    final cats = CalendarEventsService.instance.categories;
    final fav = UserPreferencesService.instance.favoriteTeam;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: HomeTheme.scaffold,
      shape: homeSheetShape,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      builder: (sheetCtx) => StreamBuilder<LiveHubState>(
        stream: const HomeLiveHubAdapter().watch(),
        initialData: const HomeLiveHubAdapter().latest,
        builder: (context, snap) {
          final hub = snap.data ?? LiveHubState.empty;
          final now = DateTime.now();
          return HomeWeekDaySheetBody(
            day: day,
            categories: cats,
            now: now,
            liveHub: hub,
            favoriteTeam: fav,
            cardData: (entry) {
              final m = entry.match;
              if (m == null) {
                return homeSheetCardData(
                  entry,
                  now: now,
                  categories: cats,
                  favoriteTeam: fav,
                );
              }
              final live = homeMatchBroadcastLive(m, hub);
              final s = _homeStateForMatch(m, hub, now);
              // Pas de score ici : le 0-0 du hub au lancement n’est pas un
              // score de fiche. La carte affiche DIRECT, le score reste
              // sur « À l’affiche ».
              return DvcrMatchCardData.fromMatch(
                m,
                now: now,
                hub: hub,
                phase: live ? HomeMatchPhase.live : null,
                minuteLabel: live ? s.minuteLabel : null,
                favoriteTeam: fav,
              );
            },
            detailBuilder: (detailCtx, entry) {
              final event = entry.event;
              if (event != null) {
                final image = event.imageUrl;
                return HomeEventSheetDetails(
                  event: event,
                  now: now,
                  image: image == null
                      ? null
                      : DvcrNetworkImage(
                          image,
                          fit: BoxFit.cover,
                          cacheWidth: _homeArticleCacheWidth(detailCtx, 360),
                        ),
                  onWatch: event.hasLiveLink
                      ? () => _launchHomeExternal(event.youtubeUrl!)
                      : null,
                  onOpenLink: (event.linkUrl ?? '').trim().isNotEmpty
                      ? () => _openHomeClubLink(
                            context,
                            event.linkUrl!,
                            title: event.category == 'effectif'
                                ? 'Effectif'
                                : 'CS Sedan',
                          )
                      : null,
                );
              }
              final m = entry.match!;
              final s = _homeStateForMatch(m, hub, now);
              final phase = homeMatchPhase(m, now: now, hub: hub);
              return _HomeReminderScope(
                match: m,
                enabled: phase == HomeMatchPhase.upcoming && isSedanMatch(m),
                builder: (_, reminder) => HomeSheetActionGroup(
                  actions: _homeMatchSheetActions(
                    context,
                    sheetCtx,
                    m,
                    phase: phase,
                    now: now,
                    hub: hub,
                    watchUrl: s.watchUrl,
                    reminder: reminder,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = const HomeMatchCatalogAdapter();
    final events = CalendarEventsService.instance;
    return StreamBuilder<LiveHubState>(
      stream: const HomeLiveHubAdapter().watch(),
      initialData: const HomeLiveHubAdapter().latest,
      builder: (context, hubSnap) {
        final hub = hubSnap.data ?? LiveHubState.empty;
        return ListenableBuilder(
      listenable: Listenable.merge([
        catalog.listenable,
        UserPreferencesService.instance,
        events,
      ]),
      builder: (context, _) {
        final fav = UserPreferencesService.instance.favoriteTeam;
        final now = DateTime.now();
        final base = [...catalog.upcoming, ...catalog.results];
        final pool = filterHomeWeekMatches(
          [...base, ...?_stripMatches],
          _filter,
          favoriteTeam: fav,
        );
        List<HomeWeekDay> weekAt(int offset) {
          return buildHomeWeek(
            now: now,
            weekOffset: offset,
            matches: pool,
            events: events.events,
            categories: events.categories,
          );
        }

        final favoriteLabel =
            fav == null || fav.trim().isEmpty || isSedanTeam(fav)
                ? 'pour le CSSA'
                : 'pour $fav';
        final emptyFallback = _filter == HomeWeekFilter.favoris
            ? 'Rien $favoriteLabel cette semaine.'
            : 'Rien au programme cette semaine.';

        return HomeWeekStrip(
          weekOffset: _offset,
          monday: homeWeekMondayAt(now, _offset),
          controller: _pager,
          onPageChanged: _onPageChanged,
          // Catalogue (listener) ET lecture de plage : une page déjà peinte
          // vide doit se reconstruire, sinon janvier reste blanc.
          dataRevision: Object.hash(
            _stripLoadedAt?.millisecondsSinceEpoch,
            pool.length,
            pool.isEmpty ? '' : pool.first.id,
            pool.isEmpty ? '' : pool.last.id,
            _filter,
            fav,
            hub.isMatchLive,
            hub.liveMatchId,
          ),
          liveHub: hub,
          weekAt: weekAt,
          categories: events.categories,
          filter: _filter,
          onFilterChanged: _onFilter,
          onDayTap: _openDay,
          onBackToToday: _offset == 0 ? null : _backToToday,
          favoriteLabel: favoriteLabel,
          favoriteTeam: fav,
          onManageEvents: widget.canManageEvents
              ? () => showCalendarEventsManageSheet(context)
              : null,
          emptyLabelFor: (days) {
            if (days.any((d) => !d.isEmpty)) return emptyFallback;
            return homeWeekEmptyLabel(
              weekSunday: days.last.day,
              matches: pool,
              fallback: emptyFallback,
            );
          },
        );
      },
    );
      },
    );
  }
}

Future<void> _showHomeCalendarEventSheet(
  BuildContext context,
  CalendarEvent event,
) {
  final cats = CalendarEventsService.instance.categories;
  final image = event.imageUrl;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: HomeTheme.scaffold,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.88,
    ),
    shape: homeSheetShape,
    builder: (sheetCtx) => SingleChildScrollView(
      child: HomeCalendarEventSheetBody(
        event: event,
        category: calendarCategoryFor(event.category, cats),
        image: image == null
            ? null
            : DvcrNetworkImage(
                image,
                fit: BoxFit.cover,
                cacheWidth: _homeArticleCacheWidth(sheetCtx, 360),
              ),
        onWatch: event.hasLiveLink
            ? () => _launchHomeExternal(event.youtubeUrl!)
            : null,
        onOpenLink: (event.linkUrl ?? '').trim().isNotEmpty
            ? () => _openHomeClubLink(
                  context,
                  event.linkUrl!,
                  title: event.category == 'effectif'
                      ? 'Effectif'
                      : 'CS Sedan',
                )
            : null,
      ),
    ),
  );
}

// ── Les dernières actus (rail) ──────────────────────────────────────────────

class _HomeNewsRail extends StatelessWidget {
  const _HomeNewsRail();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HomeNewsRailCard.height,
      child: StreamBuilder<List<ArticleModel>>(
        stream: const HomeArticlesFeedAdapter().watchPublished(limit: 6),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) {
            return ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
              itemCount: 2,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => Container(
                width: HomeNewsRailCard.width,
                decoration: HomeTheme.paper(),
              ),
            );
          }
          final articles = [
            ...data.where((a) => a.featured),
            ...data.where((a) => !a.featured),
          ];
          if (articles.isEmpty) return const SizedBox.shrink();
          final thumbCache = _homeArticleCacheWidth(context, 88);
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            itemCount: articles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final a = articles[i];
              return HomeNewsRailCard(
                image: _HomeArticleCover(
                  url: a.imageUrl,
                  cacheWidth: thumbCache,
                  emptyChild: ColoredBox(
                    color: HomeTheme.surfaceMuted,
                    child: Icon(
                      Icons.article_outlined,
                      color: _catColor(a.category).withAlpha(90),
                    ),
                  ),
                ),
                kicker: a.displayCategoryLabel.isNotEmpty
                    ? a.displayCategoryLabel
                    : 'Actu',
                title: a.title,
                dateLabel: _relDate(a.date),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArticleDetailScreen(article: a),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
