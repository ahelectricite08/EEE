/// Feuilles « Cette semaine » / « À l’affiche » : état et titre (logique pure).
library;

import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/services/live_state_service.dart';

/// Phase d’un match vue par la feuille et la carte riche.
enum HomeMatchPhase { upcoming, live, result }

/// Au-delà, un match resté « à venir » sans mise à jour est considéré joué
/// (score affiché seulement s’il existe dans les données).
const homeMatchAssumedLength = Duration(hours: 2, minutes: 15);

HomeMatchPhase homeMatchPhase(
  MatchModel m, {
  required DateTime now,
  LiveHubState? hub,
}) {
  if (m.status == MatchStatus.finished) return HomeMatchPhase.result;
  if (homeMatchBroadcastLive(m, hub ?? LiveHubState.empty)) {
    return HomeMatchPhase.live;
  }
  return now.isAfter(m.date.add(homeMatchAssumedLength))
      ? HomeMatchPhase.result
      : HomeMatchPhase.upcoming;
}

const _weekdayLong = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

/// `SAMEDI` — jour de Paris de l’instant.
String homeWeekdayLong(DateTime instant) =>
    _weekdayLong[parisWallClock(instant).weekday - 1].toUpperCase();

/// `SAMEDI 16 JANV.` — [parisDay] est déjà un jour civil de Paris ([HomeWeekDay.day]).
String homeDaySheetTitle(DateTime parisDay) =>
    '${_weekdayLong[parisDay.weekday - 1]} ${parisDay.day} '
            '${frenchMonthShort(parisDay)}'
        .toUpperCase();

/// Une ligne de la feuille du jour : un match ou un événement du calendrier.
class HomeSheetEntry {
  final MatchModel? match;
  final CalendarEvent? event;

  const HomeSheetEntry.match(MatchModel this.match) : event = null;
  const HomeSheetEntry.event(CalendarEvent this.event) : match = null;

  DateTime get at => match?.date ?? event!.startsAt;
  bool get isMatch => match != null;
}

/// Matchs + événements du jour, par heure (à heure égale : Sedan, puis événements).
List<HomeSheetEntry> homeWeekSheetEntries(HomeWeekDay day) {
  int rank(HomeSheetEntry e) {
    final m = e.match;
    if (m == null) return 1;
    return isSedanMatch(m) ? 0 : 2;
  }

  return [
    for (final m in day.matches) HomeSheetEntry.match(m),
    for (final e in day.events) HomeSheetEntry.event(e),
  ]..sort((a, b) {
      final t = a.at.compareTo(b.at);
      return t != 0 ? t : rank(a).compareTo(rank(b));
    });
}

/// `MATCH À VENIR` / `EN DIRECT` / `RÉSULTAT` / catégorie de l’événement (`ÉMISSION`).
String homeSheetStateTitle(
  HomeSheetEntry entry, {
  required DateTime now,
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  LiveHubState? hub,
}) {
  final event = entry.event;
  if (event != null) {
    return calendarCategoryFor(event.category, categories).label.toUpperCase();
  }
  switch (homeMatchPhase(entry.match!, now: now, hub: hub)) {
    case HomeMatchPhase.upcoming:
      return 'MATCH À VENIR';
    case HomeMatchPhase.live:
      return 'EN DIRECT';
    case HomeMatchPhase.result:
      return 'RÉSULTAT';
  }
}

/// Un seul élément : titre d’état. Plusieurs : le jour (`SAMEDI 16 JANV.`).
String homeWeekSheetTitle(
  HomeWeekDay day, {
  required DateTime now,
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  LiveHubState? hub,
}) {
  final entries = homeWeekSheetEntries(day);
  if (entries.length == 1) {
    return homeSheetStateTitle(
      entries.single,
      now: now,
      categories: categories,
      hub: hub,
    );
  }
  return homeDaySheetTitle(day.day);
}
