import 'package:flutter/material.dart';

import '../../../services/live_state_service.dart';
import '../theme/calendar_theme.dart';
import '../../../widgets/dvcr_wordmark_tab.dart';
import '../../../widgets/season_calendar_sync_button.dart';
import 'calendar_v2_feed.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_list_view.dart';
import 'calendar_v2_logic.dart';
import 'calendar_v2_month_view.dart';
import 'calendar_v2_style.dart';
import 'calendar_v2_team_sheet.dart';

/// Sous-onglets de la vue liste (index public = onglets historiques :
/// 0 à venir, 1 résultats, 2 classement, 3 récap).
enum CalendarV2SubTab { upcoming, past, classement, recap, effectif }

/// Onglet Calendrier : en-tête logo + titre condensé, bascule liste / mois,
/// onglets « logo » par catégorie, sous-onglets en vue liste.
class CalendarV2Screen extends StatefulWidget {
  final CalendarV2Source source;
  final CalendarV2Hooks hooks;

  /// Équipe favorite du profil (lue à chaque notification de
  /// [favoriteTeamChanged]).
  final String? Function() favoriteTeam;
  final Listenable? favoriteTeamChanged;

  /// Enregistre le choix de la feuille « Mon équipe favorite ».
  final Future<void> Function(String? team)? onFavoriteTeamPicked;
  final DateTime Function()? now;

  final bool initialMonthView;
  final CalendarV2SubTab initialSubTab;

  /// Direct lancé (`live/current`). Vide dans les tests : le statut `live`
  /// de la fiche suffit.
  final LiveHubState liveHub;

  /// Filtre d’ouverture. [CalendarCat.tous] = tous les matchs, aucun onglet
  /// compétition souligné.
  final String initialCategory;

  const CalendarV2Screen({
    super.key,
    required this.source,
    required this.hooks,
    required this.favoriteTeam,
    this.favoriteTeamChanged,
    this.onFavoriteTeamPicked,
    this.now,
    this.initialMonthView = true,
    this.initialSubTab = CalendarV2SubTab.upcoming,
    this.initialCategory = CalendarCat.tous,
    this.liveHub = LiveHubState.empty,
  });

  @override
  CalendarV2ScreenState createState() => CalendarV2ScreenState();
}

class CalendarV2ScreenState extends State<CalendarV2Screen> {
  late final CalendarV2Feed _feed;
  late bool _monthView;
  late CalendarV2SubTab _subTab;
  late CalendarFilter _filter;
  late final List<DateTime> _months;

  /// Incrémenté à chaque retour « vue mois + aujourd’hui ».
  int _monthFocus = 0;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _feed = CalendarV2Feed(widget.source, now: widget.now);
    _monthView = widget.initialMonthView;
    _subTab = widget.initialSubTab;
    _filter = CalendarFilter(
      tab: widget.initialCategory,
      favoriteTeam: widget.favoriteTeam(),
    );
    _months = calendarMonthRange(parisDay(_now));
    widget.favoriteTeamChanged?.addListener(_onFavoriteTeam);
  }

  @override
  void dispose() {
    widget.favoriteTeamChanged?.removeListener(_onFavoriteTeam);
    _feed.dispose();
    super.dispose();
  }

  void _onFavoriteTeam() {
    final next = widget.favoriteTeam();
    if (!mounted || next == _filter.favoriteTeam) return;
    setState(() => _filter = _filter.copyWith(favoriteTeam: () => next));
  }

  /// Icône du jour : planning général (grille du mois), ancré sur aujourd’hui.
  void showMonth() {
    if (!mounted) return;
    setState(() {
      _monthView = true;
      _monthFocus++;
    });
  }

  /// Onglet bas Calendrier : liste « À venir ». Favoris si une équipe est
  /// choisie, sinon Régional 1.
  void showListLanding() {
    if (!mounted) return;
    setState(() {
      _monthView = false;
      _subTab = CalendarV2SubTab.upcoming;
      _filter = _filter.copyWith(
        tab: _filter.hasFavorite ? CalendarCat.favoris : CalendarCat.r1,
      );
    });
  }

  /// Depuis la navigation principale : ouvre la liste sur le sous-onglet.
  void selectSubTab(int index) {
    if (!mounted) return;
    final i = index.clamp(0, CalendarV2SubTab.values.length - 1);
    final next = CalendarV2SubTab.values[i];
    setState(() {
      _monthView = false;
      if (next == CalendarV2SubTab.classement &&
          !calendarTabShowsClassement(_filter.tab)) {
        _filter = _filter.copyWith(tab: CalendarCat.r1);
      }
      _subTab = next;
    });
  }

  CalendarV2SubTab get _effectiveSubTab {
    if (_subTab == CalendarV2SubTab.classement &&
        !calendarTabShowsClassement(_filter.tab)) {
      return CalendarV2SubTab.upcoming;
    }
    return _subTab;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: CalendarTheme.scaffold,
      body: ListenableBuilder(
        listenable: _feed,
        builder: (context, _) {
          final tabs = calendarTabKeys(
            eventCategories: _feed.categories,
            presentMatchCategories: _feed.presentMatchCategories,
          );
          if (_filter.tab != CalendarCat.tous && !tabs.contains(_filter.tab)) {
            _filter = _filter.copyWith(tab: CalendarCat.tous);
          }
          // -1 : fil général (tous les matchs), aucun onglet souligné.
          final selected = tabs.indexOf(_filter.tab);
          final subTabs = _visibleSubTabs(_filter.tab);
          if (!subTabs.contains(_subTab)) {
            _subTab = CalendarV2SubTab.upcoming;
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: top),
              _Masthead(
                monthView: _monthView,
                favorite: _FavoriteButton(
                  team: _filter.favoriteTeam,
                  crest: _filter.hasFavorite
                      ? widget.hooks.crest(
                          context,
                          _feed.favoriteLogo(_filter.favoriteTeam),
                          _filter.favoriteTeam!,
                          26,
                        )
                      : null,
                  onTap: _openTeamSheet,
                ),
                onToggle: (month) {
                  if (month) {
                    showMonth();
                  } else {
                    setState(() => _monthView = false);
                  }
                },
                today: parisDay(_now).day,
              ),
              if (!_monthView)
                DvcrWordmarkTabStrip(
                  skins: [
                    for (final k in tabs) calendarTabSkin(k, _feed.categories),
                  ],
                  selected: selected,
                  onSelected: (i) => setState(() {
                    final picked = tabs[i];
                    final tab =
                        picked == _filter.tab ? CalendarCat.tous : picked;
                    _filter = _filter.copyWith(tab: tab);
                    final next = _visibleSubTabs(tab);
                    if (!next.contains(_subTab)) {
                      _subTab = CalendarV2SubTab.upcoming;
                    }
                  }),
                ),
              if (!_monthView)
                _SubTabs(
                  tabs: subTabs,
                  selected: _subTab,
                  onSelected: (t) => setState(() => _subTab = t),
                ),
              const ColoredBox(
                color: CalendarTheme.hairline,
                child: SizedBox(height: 1),
              ),
              if (!_monthView &&
                  _filter.tab == CalendarCat.favoris &&
                  _filter.hasFavorite)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CalendarTheme.gutter,
                    10,
                    CalendarTheme.gutter,
                    4,
                  ),
                  child: SeasonCalendarSyncButton(
                    team: _filter.favoriteTeam,
                    accent: CalendarTheme.greenBright,
                    surface: CalendarTheme.surface,
                  ),
                ),
              Expanded(child: _body(context)),
            ],
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context) {
    final now = _now;
    if (!_monthView &&
        _filter.tab == CalendarCat.favoris &&
        !_filter.hasFavorite &&
        _subTab.index < CalendarV2SubTab.classement.index) {
      return _FavoriteEmptyState(
        crest: widget.hooks.crest(
          context,
          _feed.favoriteLogo(kCalendarSedanTeam),
          kCalendarSedanTeam,
          30,
        ),
        onChoose: _openTeamSheet,
        onSedan: () => _setFavorite(kCalendarSedanTeam),
      );
    }
    if (_monthView) {
      return CalendarV2MonthView(
        key: const ValueKey('month'),
        feed: _feed,
        filter: CalendarFilter(
          tab: CalendarCat.planning,
          favoriteTeam: _filter.favoriteTeam,
        ),
        hooks: widget.hooks,
        months: _months,
        now: now,
        focusToken: _monthFocus,
        liveHub: widget.liveHub,
      );
    }
    final today = parisDay(now);
    switch (_effectiveSubTab) {
      case CalendarV2SubTab.upcoming:
        return CalendarV2ListView(
          key: ValueKey('upcoming-${_filter.tab}'),
          feed: _feed,
          filter: _filter,
          hooks: widget.hooks,
          months: [
            for (final m in _months)
              if (!m.isBefore(DateTime.utc(today.year, today.month, 1))) m,
          ],
          past: false,
          now: now,
          liveHub: widget.liveHub,
        );
      case CalendarV2SubTab.past:
        return CalendarV2ListView(
          key: ValueKey('past-${_filter.tab}'),
          feed: _feed,
          filter: _filter,
          hooks: widget.hooks,
          months: [
            for (final m in _months.reversed)
              if (!m.isAfter(DateTime.utc(today.year, today.month, 1))) m,
          ],
          past: true,
          now: now,
          liveHub: widget.liveHub,
        );
      case CalendarV2SubTab.classement:
        return widget.hooks.classement(context, _filter.tab == CalendarCat.r2);
      case CalendarV2SubTab.recap:
        return widget.hooks.recap(context, _filter.tab);
      case CalendarV2SubTab.effectif:
        return widget.hooks.effectif(context, _filter.tab);
    }
  }

  static List<CalendarV2SubTab> _visibleSubTabs(String tab) => [
        CalendarV2SubTab.upcoming,
        CalendarV2SubTab.past,
        if (calendarTabShowsClassement(tab)) CalendarV2SubTab.classement,
        CalendarV2SubTab.recap,
        if (calendarTabShowsEffectif(tab)) CalendarV2SubTab.effectif,
      ];

  Future<void> _openTeamSheet() async {
    final pick = await showCalendarV2TeamSheet(
      context,
      current: _filter.favoriteTeam,
      teams: const [],
      hooks: widget.hooks,
      sedanLogo: _feed.favoriteLogo(kCalendarSedanTeam),
      moreTeams: widget.hooks.teamDirectory,
    );
    if (pick == null || !mounted) return;
    _setFavorite(pick.team);
  }

  void _setFavorite(String? team) {
    setState(() {
      var next = _filter.copyWith(favoriteTeam: () => team);
      if (team != null) {
        next = next.copyWith(tab: CalendarCat.favoris);
      } else if (_filter.tab == CalendarCat.favoris) {
        next = next.copyWith(tab: CalendarCat.tous);
      }
      _filter = next;
    });
    final persist = widget.onFavoriteTeamPicked;
    if (persist != null) {
      // Ignore: le listenable recalera l’écran.
      // ignore: discarded_futures
      persist(team);
    }
  }
}

class _Masthead extends StatelessWidget {
  final bool monthView;
  final Widget favorite;
  final ValueChanged<bool> onToggle;
  final int today;

  const _Masthead({
    required this.monthView,
    required this.favorite,
    required this.onToggle,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(CalendarTheme.gutter, 10, 4, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/logo dvcr.png',
            height: 38,
            cacheHeight: (38 * dpr).round(),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox(width: 30, height: 38),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'DRAPEAU VERT CARTON ROUGE',
                      maxLines: 1,
                      style: CalendarV2Type.brandEyebrow,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'LES MATCHS',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: CalendarV2Type.brandTitle,
                  ),
                ],
              ),
            ),
          ),
          _ToggleIcon(
            tooltip: 'Vue liste',
            selected: !monthView,
            onTap: () => onToggle(false),
            child: Icon(
              Icons.view_agenda_outlined,
              size: 21,
              color: !monthView ? CalendarTheme.ink : CalendarTheme.textSoft,
            ),
          ),
          _ToggleIcon(
            tooltip: 'Vue mois',
            selected: monthView,
            onTap: () => onToggle(true),
            child: _CalendarGlyph(day: today, active: monthView),
          ),
          favorite,
        ],
      ),
    );
  }
}

class _ToggleIcon extends StatelessWidget {
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  const _ToggleIcon({
    required this.tooltip,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 40,
            height: 44,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                child,
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: selected ? 18 : 0,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: CalendarTheme.ink,
                    borderRadius: BorderRadius.circular(2),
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

/// Pictogramme calendrier avec le jour du mois (comme l’icône M8).
class _CalendarGlyph extends StatelessWidget {
  final int day;
  final bool active;

  const _CalendarGlyph({required this.day, required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? CalendarTheme.ink : CalendarTheme.textSoft;
    return Container(
      width: 20,
      height: 21,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color, width: 1.6),
      ),
      child: Column(
        children: [
          Container(height: 4, color: color),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$day',
                softWrap: false,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubTabs extends StatelessWidget {
  final List<CalendarV2SubTab> tabs;
  final CalendarV2SubTab selected;
  final ValueChanged<CalendarV2SubTab> onSelected;

  const _SubTabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  static const _labels = {
    CalendarV2SubTab.upcoming: 'À venir',
    CalendarV2SubTab.past: 'Passés',
    CalendarV2SubTab.classement: 'Classement',
    CalendarV2SubTab.recap: 'Récap',
    CalendarV2SubTab.effectif: 'Effectif',
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: CalendarTheme.gutter),
        children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: Semantics(
                button: true,
                selected: t == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(t),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: t == selected
                                ? CalendarTheme.ink
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                      child: Transform(
                        transform: Matrix4.skewX(-0.12),
                        alignment: Alignment.center,
                        child: Text(
                          _labels[t]!,
                          style: CalendarV2Type.subTab(t == selected),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton d’en-tête : écusson de l’équipe favorite (étoile si aucune).
class _FavoriteButton extends StatelessWidget {
  final String? team;
  final Widget? crest;
  final VoidCallback onTap;

  const _FavoriteButton({
    required this.team,
    required this.crest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = team == null
        ? 'Choisir mon équipe favorite'
        : 'Mon équipe favorite : $team';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: CalendarTheme.surface,
                      border: Border.all(
                        color: crest == null
                            ? CalendarTheme.hairline
                            : CalendarTheme.gold,
                        width: 1.6,
                      ),
                    ),
                    child: crest == null
                        ? const Icon(
                            Icons.star_border_rounded,
                            size: 20,
                            color: CalendarTheme.ink,
                          )
                        : SizedBox(width: 26, height: 26, child: crest),
                  ),
                  if (crest != null)
                    const Positioned(
                      right: -3,
                      bottom: -3,
                      child: Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: CalendarTheme.gold,
                        shadows: [
                          Shadow(color: Colors.white, blurRadius: 3),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ★ Favoris sans équipe : invitation à choisir (CSSA suggéré).
class _FavoriteEmptyState extends StatelessWidget {
  final Widget crest;
  final VoidCallback onChoose;
  final VoidCallback onSedan;

  const _FavoriteEmptyState({
    required this.crest,
    required this.onChoose,
    required this.onSedan,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        CalendarTheme.gutter,
        36,
        CalendarTheme.gutter,
        140,
      ),
      children: [
        const Icon(Icons.star_rounded, size: 44, color: CalendarTheme.gold),
        const SizedBox(height: 10),
        Text(
          'CHOISIS TON ÉQUIPE',
          textAlign: TextAlign.center,
          style: CalendarV2Type.monthTitle,
        ),
        const SizedBox(height: 8),
        Text(
          'L’onglet Favoris n’affiche que ses matchs. '
          'Sans filtre, le calendrier montre tout le monde.',
          textAlign: TextAlign.center,
          style: CalendarV2Type.subTab(false).copyWith(fontSize: 14),
        ),
        const SizedBox(height: 22),
        Center(
          child: FilledButton.icon(
            onPressed: onChoose,
            style: FilledButton.styleFrom(
              backgroundColor: CalendarTheme.ink,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.search_rounded, size: 18),
            label: Text(
              'Choisis ton équipe',
              style: CalendarV2Type.action.copyWith(color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            onPressed: onSedan,
            icon: SizedBox(width: 22, height: 22, child: crest),
            label: Text(
              'Suivre le CS Sedan Ardennes',
              style: CalendarV2Type.action.copyWith(
                color: CalendarTheme.green,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
