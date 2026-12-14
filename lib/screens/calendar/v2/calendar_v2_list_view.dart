import 'package:flutter/material.dart';

import '../../../navigation/main_shell_insets.dart';
import '../../../services/live_state_service.dart';
import '../theme/calendar_theme.dart';
import '../widgets/calendar_ui.dart';
import 'calendar_v2_cards.dart';
import 'calendar_v2_feed.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_logic.dart';

/// Liste « À venir » / « Passés » : un tronçon par mois, construit à la
/// demande (ListView.builder) — les mois hors écran ne sont pas lus.
class CalendarV2ListView extends StatelessWidget {
  final CalendarV2Feed feed;
  final CalendarFilter filter;
  final CalendarV2Hooks hooks;

  /// Mois dans l’ordre d’affichage (à venir : croissant, passés : décroissant).
  final List<DateTime> months;
  final bool past;
  final DateTime now;
  final LiveHubState liveHub;

  const CalendarV2ListView({
    super.key,
    required this.feed,
    required this.filter,
    required this.hooks,
    required this.months,
    required this.past,
    required this.now,
    this.liveHub = LiveHubState.empty,
  });

  List<CalendarEntry> _monthEntries(DateTime month) {
    final all = feed
        .entriesForMonth(month.year, month.month, filter.tab)
        .where((e) => calendarEntryPasses(e, filter));
    final split = splitCalendarEntries(all, now);
    return past ? split.past : split.upcoming;
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MainShellInsets.tabScrollTail(context, extra: 8);
    return ListenableBuilder(
      listenable: feed,
      builder: (context, _) {
        final allReady =
            months.every((m) => feed.isReady(m.year, m.month, filter.tab));
        final anyVisible = months.any(
          (m) =>
              feed.isReady(m.year, m.month, filter.tab) &&
              _monthEntries(m).isNotEmpty,
        );
        final Widget list;
        if (allReady && !anyVisible) {
          final failed =
              months.any((m) => feed.hasFailed(m.year, m.month, filter.tab));
          list = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottom),
            children: [
              if (failed)
                const CalendarErrorState(
                  title: 'Calendrier indisponible',
                  body: 'Impossible de charger les matchs. '
                      'Réessaie dans un instant.',
                )
              else
                CalendarEmptyState(
                  icon: past
                      ? Icons.sports_score_rounded
                      : Icons.event_busy_rounded,
                  title: past ? 'Aucun résultat' : 'Aucun rendez-vous à venir',
                  body: filter.tab == CalendarCat.favoris
                      ? 'Rien pour ${filter.favoriteTeam} sur cette période. '
                          'Change d’équipe avec le bouton en haut.'
                      : 'Change de catégorie ou passe en vue mois pour '
                          'parcourir la saison.',
                ),
            ],
          );
        } else {
          list = ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(top: 4, bottom: bottom),
            itemCount: months.length,
            itemBuilder: (context, i) => _MonthChunk(
              month: months[i],
              list: this,
            ),
          );
        }
        final refresh = hooks.onRefresh;
        return RefreshIndicator(
          color: CalendarTheme.accent,
          onRefresh: () async {
            await Future.wait([
              feed.refresh(),
              if (refresh != null) refresh(),
            ]);
          },
          child: list,
        );
      },
    );
  }
}

class _MonthChunk extends StatelessWidget {
  final DateTime month;
  final CalendarV2ListView list;

  const _MonthChunk({required this.month, required this.list});

  @override
  Widget build(BuildContext context) {
    final feed = list.feed;
    final tab = list.filter.tab;
    feed.requestFor(month.year, month.month, tab);
    if (!feed.isReady(month.year, month.month, tab)) {
      return const Padding(
        padding: EdgeInsets.only(top: 12),
        child: CalendarLoadingTape(rows: 2),
      );
    }
    final entries = list._monthEntries(month);
    if (entries.isEmpty) return const SizedBox.shrink();
    final today = parisDay(list.now);
    final groups = groupCalendarEntriesByDay(entries, descending: list.past);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups) ...[
          CalendarV2DayHeader(label: calendarDayHeaderLabel(g.day, today)),
          for (final e in g.entries)
            CalendarV2EntryCard(
              key: ValueKey(e.id),
              entry: e,
              now: list.now,
              categories: feed.categories,
              hooks: list.hooks,
              favoriteTeam: list.filter.favoriteTeam,
              liveHub: list.liveHub,
            ),
        ],
      ],
    );
  }
}
