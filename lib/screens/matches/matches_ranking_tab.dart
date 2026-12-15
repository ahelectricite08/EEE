import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../navigation/main_shell_insets.dart';
import '../../services/fff_sync_service.dart';
import '../../services/ranking_season_service.dart';
import '../../services/user_preferences_service.dart';
import '../../services/user_service.dart';
import '../../widgets/cssa_favorite_ranking_share_button.dart';
import '../../widgets/dvcr_toast.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import '../calendar/widgets/calendar_ui.dart';
import 'matches_division_bar.dart';
import 'matches_helpers.dart';
import 'ranking_collapsing_header.dart';
import 'ranking_table_ui.dart';

export 'ranking_table_ui.dart'
    show RankingTableRow, rankingTableChildren, RankingZone, rankingZoneFor;

/// Copie les lignes FFF déjà stockées. Ne recalcule ni les points ni le rang.
List<RankingTableRow> rankingRowsFromSeason(RankingSeasonTable table) {
  return [
    for (final r in table.rows)
      if (r.team.trim().isNotEmpty)
        RankingTableRow(
          '${r.position}',
          r.team.trim(),
          (r.logo ?? '').trim().isEmpty ? null : r.logo!.trim(),
          r.mj,
          r.v,
          r.n,
          r.d,
          r.bf,
          r.bc,
          r.pts,
          journee: r.journee > 0 ? r.journee : table.journee,
          forme: (r.forme ?? '').trim().isEmpty ? null : r.forme!.trim(),
          updatedAt: r.updatedAt ?? table.updatedAt,
        ),
  ];
}

class MatchesRankingTab extends StatefulWidget {
  /// Division affichée à l’ouverture (suit l’onglet R1 / R2 du calendrier).
  final MatchesFffDivision initialDivision;

  /// Si faux, pas de 2ᵉ sélecteur R1/R2 : la division suit [initialDivision].
  final bool showDivisionSwitcher;

  const MatchesRankingTab({
    super.key,
    this.initialDivision = MatchesFffDivision.r1,
    this.showDivisionSwitcher = true,
  });

  @override
  State<MatchesRankingTab> createState() => _MatchesRankingTabState();
}

class _MatchesRankingTabState extends State<MatchesRankingTab> {
  /// Null = saison courante (défaut [RankingSeasonService.fetchRanking]).
  String? _pickedSeason;
  String? _favoriteTeam;
  MatchesFffDivision _division = MatchesFffDivision.r1;
  Set<UserRole> _roles = const {};
  bool _syncingRanking = false;

  final RankingSeasonService _seasonsApi = RankingSeasonService();
  final ScrollController _scroll = ScrollController();
  Stream<List<String>>? _seasonsStream;
  Stream<RankingSeasonTable>? _tableStream;
  String? _boundKey;
  int _queryGen = 0;

  /// Logos manquants dans le tableau FFF → matchs + cache `fff_club_logos`.
  final Map<String, String> _matchLogoByTeam = {};
  String _lastHydrateKey = '';

  bool get _isAdmin => _roles.contains(UserRole.admin);

  @override
  void initState() {
    super.initState();
    _division = widget.initialDivision;
    _favoriteTeam = UserPreferencesService.instance.favoriteTeam;
    UserPreferencesService.instance.addListener(_handleFavoriteTeamChanged);
    unawaited(UserPreferencesService.instance.init());
    unawaited(_loadRoles());
  }

  Future<void> _loadRoles() async {
    final roles = await UserService.getCurrentRoles();
    if (!mounted) return;
    setState(() => _roles = roles);
  }

  Future<void> _syncRankingTables() async {
    if (_syncingRanking) return;
    setState(() => _syncingRanking = true);
    try {
      final report = await FffSyncService.instance.syncRankingScoresAndPronos(
        force: true,
        source: 'admin_button',
      );
      if (!mounted) return;
      showDvcrToast(
        context,
        fffAdminSyncSnackMessage(report),
        variant: report.ok
            ? DvcrToastVariant.success
            : DvcrToastVariant.error,
      );
    } catch (_) {
      if (!mounted) return;
      showDvcrErrorToast(context, 'Sync classement impossible. Réessaie.');
    } finally {
      if (mounted) setState(() => _syncingRanking = false);
    }
  }

  @override
  void didUpdateWidget(covariant MatchesRankingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDivision != widget.initialDivision) {
      _division = widget.initialDivision;
      _lastHydrateKey = '';
      _scrollToTop();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    UserPreferencesService.instance.removeListener(_handleFavoriteTeamChanged);
    super.dispose();
  }

  void _bindStreams() {
    final key = '${_division.name}|${_pickedSeason ?? ''}|$_queryGen';
    if (_boundKey == key && _seasonsStream != null && _tableStream != null) {
      return;
    }
    _boundKey = key;
    final competition = _division == MatchesFffDivision.r2
        ? RankingCompetition.r2
        : RankingCompetition.r1;
    // watch* rappelle listSeasons / fetchRanking puis suit Firestore.
    _seasonsStream = _seasonsApi.watchSeasons(competition);
    _tableStream = _seasonsApi.watchRanking(
      competition: competition,
      season: _pickedSeason,
    );
  }

  void _retryLoad() => setState(() => _queryGen++);

  void _selectSeason(String season) {
    if (season == _pickedSeason) return;
    setState(() {
      _pickedSeason = season;
      _lastHydrateKey = '';
    });
    _scrollToTop();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients || _scroll.offset == 0) return;
      _scroll.jumpTo(0);
    });
  }

  String _fallbackLeague() => _division == MatchesFffDivision.r2
      ? 'Régional 2'
      : 'Régional 1';

  void _handleFavoriteTeamChanged() {
    final next = UserPreferencesService.instance.favoriteTeam;
    if (!mounted || _favoriteTeam == next) {
      return;
    }
    setState(() => _favoriteTeam = next);
  }

  void _scheduleLogoHydration(String seasonKey, List<RankingTableRow> entries) {
    if (entries.isEmpty) return;
    final needs = entries.where((e) => (e.logo ?? '').trim().isEmpty).toList();
    if (needs.isEmpty) return;

    final key = '$seasonKey|${entries.map((e) => e.team).join('\u0001')}';
    if (key == _lastHydrateKey) return;
    _lastHydrateKey = key;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_hydrateLogosFromMatches(needs.map((e) => e.team).toSet()));
    });
  }

  Future<void> _hydrateLogosFromMatches(Set<String> teamsNeeding) async {
    if (teamsNeeding.isEmpty) return;
    try {
      final byExact = <String, String>{};
      final byNorm = <String, String>{};

      void put(String team, String? logo) {
        final t = team.trim();
        final u = logo?.trim();
        if (t.isEmpty || u == null || u.isEmpty) return;
        byExact.putIfAbsent(t, () => u);
        byNorm.putIfAbsent(normalizeTeamLabel(t), () => u);
      }

      final matchesSnap = await FirebaseFirestore.instance
          .collection('matches')
          .orderBy('date', descending: true)
          .limit(160)
          .get();
      for (final doc in matchesSnap.docs) {
        final d = doc.data();
        put((d['team1'] as String?) ?? '', d['logo1'] as String?);
        put((d['team2'] as String?) ?? '', d['logo2'] as String?);
      }

      try {
        final r2Matches = await FirebaseFirestore.instance
            .collection('matches_r2')
            .orderBy('date', descending: true)
            .limit(160)
            .get();
        for (final doc in r2Matches.docs) {
          final d = doc.data();
          put((d['team1'] as String?) ?? '', d['logo1'] as String?);
          put((d['team2'] as String?) ?? '', d['logo2'] as String?);
        }
      } catch (_) {}

      try {
        final cache =
            await FirebaseFirestore.instance.collection('fff_club_logos').get();
        for (final doc in cache.docs) {
          final d = doc.data();
          put(
            (d['shortName'] as String?) ?? (d['team'] as String?) ?? '',
            d['logo'] as String?,
          );
        }
      } catch (_) {}

      String? pickLogo(String rankingTeam) {
        final t = rankingTeam.trim();
        if (t.isEmpty) return null;
        final direct = byExact[t] ?? byNorm[normalizeTeamLabel(t)];
        if (direct != null) return direct;
        for (final e in byExact.entries) {
          if (teamMatchesPreference(t, e.key) ||
              teamMatchesPreference(e.key, t)) {
            return e.value;
          }
        }
        return null;
      }

      var changed = false;
      final next = Map<String, String>.from(_matchLogoByTeam);
      for (final team in teamsNeeding) {
        final url = pickLogo(team);
        if (url != null && next[team] != url) {
          next[team] = url;
          changed = true;
        }
      }
      if (changed && mounted) {
        setState(() {
          _matchLogoByTeam
            ..clear()
            ..addAll(next);
        });
      }
    } catch (_) {
      // Pas d’index / réseau : rester sur initiales + logo ranking si présent
    }
  }

  String? _resolvedLogo(RankingTableRow e) {
    final fromRanking = e.logo?.trim();
    if (fromRanking != null && fromRanking.isNotEmpty) return fromRanking;
    final cached = _matchLogoByTeam[e.team.trim()];
    if (cached != null && cached.isNotEmpty) return cached;
    for (final o in _matchLogoByTeam.entries) {
      if (teamMatchesPreference(e.team, o.key) ||
          teamMatchesPreference(o.key, e.team)) {
        return o.value;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    _bindStreams();
    return StreamBuilder<List<String>>(
      key: ValueKey('seasons-${_division.name}-$_queryGen'),
      stream: _seasonsStream,
      builder: (context, seasonSnap) {
        final seasons = seasonSnap.data ?? const <String>[];
        return StreamBuilder<RankingSeasonTable>(
          key: ValueKey(
            'rank-${_division.name}-${_pickedSeason ?? 'live'}-$_queryGen',
          ),
          stream: _tableStream,
          builder: (context, tableSnap) {
            if (tableSnap.hasError && !tableSnap.hasData) {
              return _rankingView(
                seasons: seasons,
                seasonLabel: _pickedSeason ?? '',
                leagueLabel: _fallbackLeague(),
                entries: const [],
                placeholder: _RankingErrorCard(onRetry: _retryLoad),
              );
            }
            final table = tableSnap.data;
            if (table == null) {
              return _rankingView(
                seasons: seasons,
                seasonLabel: _pickedSeason ??
                    (seasons.isNotEmpty ? seasons.first : ''),
                leagueLabel: _fallbackLeague(),
                entries: const [],
                placeholder: const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: CalendarLoadingTape(rows: 8),
                ),
              );
            }
            final entries = rankingRowsFromSeason(table);
            if (entries.isNotEmpty) {
              _scheduleLogoHydration(table.seasonLabel, entries);
            }
            final shownSeasons = seasons.isNotEmpty
                ? seasons
                : (table.seasonLabel.trim().isEmpty
                    ? const <String>[]
                    : [table.seasonLabel]);
            return _rankingView(
              seasons: shownSeasons,
              seasonLabel: table.seasonLabel,
              leagueLabel: table.leagueLabel,
              entries: entries,
              placeholder: entries.isEmpty
                  ? (_division == MatchesFffDivision.r2 && table.isLive
                      ? const _RankingR2SyncWaitCard()
                      : _RankingEmptyCard(
                          season: table.seasonLabel,
                          leagueLabel: table.leagueLabel,
                          archived: !table.isLive,
                        ))
                  : null,
            );
          },
        );
      },
    );
  }

  Widget _rankingView({
    required List<String> seasons,
    required String seasonLabel,
    required String leagueLabel,
    required List<RankingTableRow> entries,
    Widget? placeholder,
  }) {
    RankingTableRow? favoriteEntry;
    if (_favoriteTeam != null) {
      for (final entry in entries) {
        if (teamMatchesPreference(entry.team, _favoriteTeam)) {
          favoriteEntry = entry;
          break;
        }
      }
    }
    final logo = favoriteEntry == null ? null : _resolvedLogo(favoriteEntry);
    return _rankingRefresh(
      rankingTableScrollView(
        controller: _scroll,
        entries: entries,
        favoriteEntry: favoriteEntry,
        favoriteTeam: _favoriteTeam,
        logoFor: _resolvedLogo,
        showInlineHero: false,
        showUpdatedAt: _isAdmin,
        emptyPlaceholder: placeholder,
        headerSlivers: [
          rankingCollapsingHeaderSliver(
            RankingScrollChrome(
              leagueLabel: leagueLabel,
              division: _division,
              onDivisionChanged: (next) {
                if (next == _division) return;
                setState(() {
                  _division = next;
                  _lastHydrateKey = '';
                });
                _scrollToTop();
              },
              showDivisionSwitcher: widget.showDivisionSwitcher,
              seasonLabel: seasonLabel,
              seasons: seasons,
              onSeasonSelected: _selectSeason,
              trailing: _headerTrailing(leagueLabel, seasonLabel),
              favoriteEntry: favoriteEntry,
              favoriteTeam: _favoriteTeam,
              favoriteLogo: logo,
              table: entries,
            ),
          ),
        ],
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          0,
          0,
          0,
          MainShellInsets.tabScrollTail(context, extra: 8),
        ),
      ),
    );
  }

  Widget? _headerTrailing(String leagueLabel, String season) {
    if (_isAdmin) {
      return _RankingSyncIconButton(
        busy: _syncingRanking,
        onTap: _syncingRanking ? null : _syncRankingTables,
      );
    }
    if (_division == MatchesFffDivision.r2 || season.trim().isEmpty) {
      return null;
    }
    return CssaFavoriteRankingShareButton(
      season: season,
      favoriteTeam: _favoriteTeam,
      leagueLabel: leagueLabel,
      style: CssaRankingShareStyle.matchesCard,
    );
  }

  Widget _rankingRefresh(Widget child) {
    return RefreshIndicator(
      color: CalendarTheme.accent,
      displacement: 48,
      notificationPredicate: (n) => n.depth <= 2,
      onRefresh: () => FffSyncService.instance.refreshOnCalendarOpen(
        forceMatches: true,
      ),
      child: child,
    );
  }
}

/// Tableau statique (sans Firestore) : mêmes widgets que l’onglet, pour les
/// aperçus et tests.
class MatchesRankingTableView extends StatelessWidget {
  final List<RankingTableRow> rows;
  final String season;
  final String leagueLabel;
  final String? favoriteTeam;
  final double bottomPadding;
  final MatchesFffDivision division;
  final List<String> seasons;
  final ValueChanged<String>? onSeasonSelected;
  final bool showSync;
  final bool showDivisionSwitcher;

  /// Horodatage « mis à jour le … ». Réservé à l’aperçu admin.
  final bool showUpdatedAt;

  const MatchesRankingTableView({
    super.key,
    required this.rows,
    required this.season,
    required this.leagueLabel,
    this.favoriteTeam,
    this.bottomPadding = 120,
    this.division = MatchesFffDivision.r1,
    this.seasons = const [],
    this.onSeasonSelected,
    this.showSync = false,
    this.showDivisionSwitcher = false,
    this.showUpdatedAt = false,
  });

  @override
  Widget build(BuildContext context) {
    RankingTableRow? fav;
    for (final r in rows) {
      if (teamMatchesPreference(r.team, favoriteTeam)) {
        fav = r;
        break;
      }
    }
    return rankingTableScrollView(
      entries: rows,
      favoriteEntry: fav,
      favoriteTeam: favoriteTeam,
      showInlineHero: false,
      showUpdatedAt: showUpdatedAt,
      headerSlivers: [
        rankingCollapsingHeaderSliver(
          RankingScrollChrome(
            leagueLabel: leagueLabel,
            division: division,
            onDivisionChanged: (_) {},
            showDivisionSwitcher: showDivisionSwitcher,
            seasonLabel: season,
            seasons: seasons,
            onSeasonSelected: onSeasonSelected,
            trailing: showSync
                ? const _RankingSyncIconButton(busy: false, onTap: null)
                : null,
            favoriteEntry: fav,
            favoriteTeam: favoriteTeam,
            favoriteLogo: fav?.logo,
            table: rows,
          ),
        ),
      ],
      padding: EdgeInsets.only(bottom: bottomPadding),
    );
  }
}


/// Sync admin discrète — icône + tooltip (plus de pastille verte large).
class _RankingSyncIconButton extends StatelessWidget {
  final bool busy;
  final VoidCallback? onTap;

  const _RankingSyncIconButton({
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Synchroniser classement',
      child: Material(
        color: CalendarTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CalendarTheme.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: CalendarTheme.green,
                      ),
                    )
                  : const Icon(
                      Icons.sync_rounded,
                      size: 20,
                      color: CalendarTheme.green,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RankingErrorCard extends StatelessWidget {
  final VoidCallback onRetry;

  const _RankingErrorCard({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return CalendarErrorState(
      title: 'Classement indisponible',
      body:
          'Impossible de charger le tableau pour le moment. Vérifie ta connexion et réessaie.',
      action: TextButton(
        onPressed: onRetry,
        child: Text(
          'RÉESSAYER',
          style: CalendarType.kicker.copyWith(color: CalendarTheme.accent),
        ),
      ),
    );
  }
}

class _RankingEmptyCard extends StatelessWidget {
  final String season;
  final String leagueLabel;
  final bool archived;

  const _RankingEmptyCard({
    required this.season,
    required this.leagueLabel,
    this.archived = false,
  });

  @override
  Widget build(BuildContext context) {
    return CalendarEmptyState(
      icon: Icons.emoji_events_outlined,
      title: archived ? 'Saison sans tableau' : 'Classement à venir',
      body: archived
          ? '$leagueLabel · $season\n'
              'Aucun classement FFF n’est archivé pour cette année.'
          : '$leagueLabel · $season\n'
              'Le tableau sera publié dès le début de championnat '
              'ou après la prochaine journée.',
    );
  }
}

class _RankingR2SyncWaitCard extends StatelessWidget {
  const _RankingR2SyncWaitCard();

  @override
  Widget build(BuildContext context) {
    return const CalendarEmptyState(
      icon: Icons.emoji_events_outlined,
      title: 'Classement réserve en attente',
      body:
          'Régional 2 · ID FFF 449972 déjà branché.\n'
          'Tableau vide = synchro FFF bloquée (WAF Google) ou journée FFF '
          'incomplète. Pas la peine de recoller l’ID. Tire le classement vers '
          'le bas, ouvre l’accueil en staff, ou « Synchro maintenant » '
          'dans Réglages saison.',
    );
  }
}
