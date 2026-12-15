import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../features/home/domain/home_affiche.dart';
import '../../../navigation/main_shell_insets.dart';
import '../../../services/live_state_service.dart';
import '../../../utils/match_competition.dart';
import '../../../widgets/dvcr_match_card.dart' show dvcrWeekMarkerColor;
import '../theme/calendar_theme.dart';
import 'calendar_v2_cards.dart';
import 'calendar_v2_feed.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_logic.dart';
import 'calendar_v2_style.dart';

/// Vue mois : grilles empilées, défilement vertical continu sur une plage
/// bornée. Seuls les mois visibles (± cache du ListView) sont lus.
class CalendarV2MonthView extends StatefulWidget {
  final CalendarV2Feed feed;
  final CalendarFilter filter;
  final CalendarV2Hooks hooks;
  final List<DateTime> months;
  final DateTime now;

  /// Change pour recentrer la grille sur le mois en cours.
  final int focusToken;

  final LiveHubState liveHub;

  const CalendarV2MonthView({
    super.key,
    required this.feed,
    required this.filter,
    required this.hooks,
    required this.months,
    required this.now,
    this.focusToken = 0,
    this.liveHub = LiveHubState.empty,
  });

  static const double rowHeight = 84;
  static const double labelHeight = 34;
  static const double monthGap = 14;

  static double monthExtent(DateTime month) =>
      labelHeight +
      calendarMonthWeekCount(month.year, month.month) * rowHeight +
      monthGap;

  @override
  State<CalendarV2MonthView> createState() => _CalendarV2MonthViewState();
}

class _CalendarV2MonthViewState extends State<CalendarV2MonthView> {
  late final ScrollController _scroll;
  late int _visible;

  int get _todayIndex {
    final today = parisDay(widget.now);
    final i = widget.months.indexWhere(
      (m) => m.year == today.year && m.month == today.month,
    );
    return i < 0 ? 0 : i;
  }

  double _offsetOf(int index) {
    var o = 0.0;
    for (var i = 0; i < index && i < widget.months.length; i++) {
      o += CalendarV2MonthView.monthExtent(widget.months[i]);
    }
    return o;
  }

  @override
  void initState() {
    super.initState();
    _visible = _todayIndex;
    _scroll = ScrollController(initialScrollOffset: _offsetOf(_visible))
      ..addListener(_onScroll);
  }

  void _onScroll() {
    final probe = _scroll.offset + CalendarV2MonthView.labelHeight;
    var acc = 0.0;
    var idx = widget.months.length - 1;
    for (var i = 0; i < widget.months.length; i++) {
      acc += CalendarV2MonthView.monthExtent(widget.months[i]);
      if (probe < acc) {
        idx = i;
        break;
      }
    }
    if (idx != _visible) setState(() => _visible = idx);
  }

  @override
  void didUpdateWidget(covariant CalendarV2MonthView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusToken != oldWidget.focusToken) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _jumpToday();
      });
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _jumpToday() {
    _scroll.animateTo(
      _offsetOf(_todayIndex),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.months[_visible.clamp(0, widget.months.length - 1)];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CalendarTheme.gutter,
            8,
            CalendarTheme.gutter,
            6,
          ),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    calendarMonthTitle(month.year, month.month),
                    style: CalendarV2Type.monthTitle,
                  ),
                ),
              ),
              TextButton(
                onPressed: _jumpToday,
                style: TextButton.styleFrom(
                  foregroundColor: CalendarTheme.ink,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  "Aujourd'hui",
                  style: CalendarV2Type.action.copyWith(
                    fontSize: 15,
                    color: CalendarTheme.green,
                  ),
                ),
              ),
            ],
          ),
        ),
        const _WeekdayHeader(),
        _MonthMarkerLegend(favoriteTeam: widget.filter.favoriteTeam),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: EdgeInsets.only(
              bottom: MainShellInsets.tabScrollTail(context, extra: 8),
            ),
            itemCount: widget.months.length,
            itemExtentBuilder: (i, _) => i < widget.months.length
                ? CalendarV2MonthView.monthExtent(widget.months[i])
                : null,
            itemBuilder: (context, i) => _MonthGrid(
              month: widget.months[i],
              feed: widget.feed,
              filter: widget.filter,
              hooks: widget.hooks,
              now: widget.now,
              liveHub: widget.liveHub,
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  @override
  Widget build(BuildContext context) {
    const labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: SizedBox(
        height: 26,
        child: Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Center(
                  child: Text(
                    l,
                    style: CalendarV2Type.kicker.copyWith(
                      color: CalendarTheme.textSoft,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Légende bâtons : nom d’équipe suivie · Régional 1 · Coupe.
class _MonthMarkerLegend extends StatelessWidget {
  final String? favoriteTeam;

  const _MonthMarkerLegend({this.favoriteTeam});

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: CalendarV2Type.kicker.copyWith(fontSize: 9.5),
              ),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final t in HomeWeekMarkerTone.values)
              item(
                dvcrWeekMarkerColor(t),
                homeWeekMarkerShort(t, favoriteTeam: favoriteTeam),
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final CalendarV2Feed feed;
  final CalendarFilter filter;
  final CalendarV2Hooks hooks;
  final DateTime now;
  final LiveHubState liveHub;

  const _MonthGrid({
    required this.month,
    required this.feed,
    required this.filter,
    required this.hooks,
    required this.now,
    this.liveHub = LiveHubState.empty,
  });

  @override
  Widget build(BuildContext context) {
    feed.requestFor(month.year, month.month, filter.tab);
    return ListenableBuilder(
      listenable: feed,
      builder: (context, _) {
        final entries = feed
            .entriesForMonth(month.year, month.month, filter.tab)
            .where((e) => calendarEntryPasses(e, filter));
        final byDay = <DateTime, List<CalendarEntry>>{};
        for (final g in groupCalendarEntriesByDay(entries, descending: false)) {
          byDay[g.day] = g.entries;
        }
        final cells = calendarMonthGrid(month.year, month.month);
        final today = parisDay(now);
        final ready = feed.isReady(month.year, month.month, filter.tab);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: CalendarV2MonthView.labelHeight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CalendarTheme.gutter,
                  12,
                  CalendarTheme.gutter,
                  0,
                ),
                child: Row(
                  children: [
                    Text(
                      calendarMonthTitle(month.year, month.month),
                      style: CalendarV2Type.kicker.copyWith(
                        color: CalendarTheme.goldDeep,
                      ),
                    ),
                    if (!ready) ...[
                      const SizedBox(width: 10),
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.6,
                          color: CalendarTheme.textSoft,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            for (var w = 0; w < cells.length ~/ 7; w++)
              Container(
                height: CalendarV2MonthView.rowHeight,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: CalendarTheme.hairline),
                  ),
                ),
                child: Row(
                  children: [
                    for (final c in cells.sublist(w * 7, w * 7 + 7))
                      Expanded(
                        child: c.inMonth
                            ? _DayCell(
                                day: c.date,
                                today: today,
                                now: now,
                                entries: byDay[c.date] ?? const [],
                                feed: feed,
                                hooks: hooks,
                                favoriteTeam: filter.favoriteTeam,
                                liveHub: liveHub,
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final DateTime today;
  final DateTime now;
  final List<CalendarEntry> entries;
  final CalendarV2Feed feed;
  final CalendarV2Hooks hooks;
  final String? favoriteTeam;
  final LiveHubState liveHub;

  const _DayCell({
    required this.day,
    required this.today,
    required this.now,
    required this.entries,
    required this.feed,
    required this.hooks,
    required this.favoriteTeam,
    this.liveHub = LiveHubState.empty,
  });

  @override
  Widget build(BuildContext context) {
    final isToday = day == today;
    final isPast = day.isBefore(today);
    final live = entries.any((e) => e.isLive(now, hub: liveHub));
    // Tons distincts (vert+rouge / bleu+autre) — pas un seul bâton « dominant ».
    final shown = live
        ? entries.take(1).toList()
        : calendarDayToneMarks(entries, favoriteTeam: favoriteTeam);
    final extra = entries.length - shown.length;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        Text(
          '${day.day}',
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w700,
            height: 1,
            color: isToday
                ? CalendarTheme.green
                : isPast
                    ? CalendarTheme.textSoft
                    : CalendarTheme.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < shown.length; i++) ...[
          _CellMark(
            entry: shown[i],
            categoryColor:
                calendarCategoryColor(shown[i].category, feed.categories),
            hooks: hooks,
            favoriteTeam: favoriteTeam,
            dim: isPast && !isToday,
            // 1er mark : blasons si dispo ; suivants : bâton seul (évite
            // de répéter l’heure / croquer la case).
            showCrests: i == 0,
          ),
          const SizedBox(height: 4),
        ],
        if (live) const _LivePill(),
        // Deux bâtons (vert+rouge / etc.) : pas de « +N » — ça chevauche.
        // Un seul bâton + autres matchs : « +N » OK.
        if (extra > 0 && shown.length < 2)
          Text(
            '+$extra',
            style: CalendarV2Type.kicker.copyWith(fontSize: 9),
          ),
      ],
    );

    final semantics = entries.isEmpty
        ? '${day.day}'
        : '${day.day}, ${entries.length} rendez-vous${live ? ', en direct' : ''}';

    return Semantics(
      button: entries.isNotEmpty,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: entries.isEmpty
            ? null
            : () => showCalendarV2DaySheet(
                  context,
                  day: day,
                  entries: entries,
                  now: now,
                  feed: feed,
                  hooks: hooks,
                  favoriteTeam: favoriteTeam,
                  liveHub: liveHub,
                ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          decoration: isToday
              ? BoxDecoration(
                  color: CalendarTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: CalendarTheme.green.withValues(alpha: 0.55),
                    width: 1.4,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x140A1C18),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                )
              : null,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _CellMark extends StatelessWidget {
  final CalendarEntry entry;
  final Color categoryColor;
  final CalendarV2Hooks hooks;
  final String? favoriteTeam;
  final bool dim;
  final bool showCrests;

  const _CellMark({
    required this.entry,
    required this.categoryColor,
    required this.hooks,
    required this.favoriteTeam,
    required this.dim,
    this.showCrests = true,
  });

  @override
  Widget build(BuildContext context) {
    final m = entry.match;
    // Sans préférence profil : CSSA = favori (comme le semainier Accueil).
    final fav = favoriteTeam?.trim() ?? '';
    final isFavorite = m != null &&
        (fav.isNotEmpty
            ? calendarIsFavoriteMatch(m, favoriteTeam)
            : entry.involvesSedan);
    final isCup = entry.category == CalendarCat.coupe ||
        (m != null && MatchCompetition.isCup(m.competition));
    final markColor = m != null
        ? calendarMatchMarkColor(
            isCup: isCup,
            isFavorite: isFavorite,
            fallback: categoryColor,
          )
        : categoryColor;

    Widget? top;
    if (showCrests) {
      if (m != null) {
        final opp = calendarOpponent(m, favoriteTeam: favoriteTeam);
        final hasLogo = (m.logo1?.trim().isNotEmpty ?? false) ||
            (m.logo2?.trim().isNotEmpty ?? false);
        // Case mois serrée : côte à côte. Sans logo → une seule heure.
        top = opp.home != null && hasLogo
            ? SizedBox(
                width: 34,
                height: 22,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      child: hooks.crest(context, m.logo1, m.team1, 20),
                    ),
                    Positioned(
                      right: 0,
                      child: hooks.crest(context, m.logo2, m.team2, 20),
                    ),
                  ],
                ),
              )
            : _hour(m.date);
      } else {
        top = _hour(entry.start);
      }
    }

    return Opacity(
      opacity: dim ? 0.62 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (top != null) ...[
            SizedBox(height: 22, child: Center(child: top)),
            const SizedBox(height: 3),
          ],
          Container(
            width: isFavorite ? 28 : 26,
            height: isFavorite ? 4 : 3,
            decoration: BoxDecoration(
              color: markColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hour(DateTime start) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          calendarHourShort(start),
          maxLines: 1,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            height: 1,
            color: CalendarTheme.ink,
          ),
        ),
      );
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: CalendarV2Palette.live,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                'LIVE',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  height: 1,
                  color: CalendarTheme.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 26,
          height: 3,
          decoration: BoxDecoration(
            color: CalendarV2Palette.live,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

/// Feuille du jour : les cartes de la liste, triées comme la liste.
Future<void> showCalendarV2DaySheet(
  BuildContext context, {
  required DateTime day,
  required List<CalendarEntry> entries,
  required DateTime now,
  required CalendarV2Feed feed,
  required CalendarV2Hooks hooks,
  String? favoriteTeam,
  LiveHubState liveHub = LiveHubState.empty,
}) {
  final today = parisDay(now);
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: CalendarTheme.scaffold,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetCtx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.82,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: CalendarTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CalendarTheme.gutter,
                14,
                CalendarTheme.gutter,
                12,
              ),
              child: Text(
                calendarDayHeaderLabel(day, today),
                style: CalendarV2Type.monthTitle.copyWith(fontSize: 24),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: entries.length,
                itemBuilder: (_, i) => CalendarV2EntryCard(
                  entry: entries[i],
                  now: now,
                  categories: feed.categories,
                  hooks: hooks,
                  favoriteTeam: favoriteTeam,
                  liveHub: liveHub,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
