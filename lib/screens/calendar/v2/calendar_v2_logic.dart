/// Calendrier V2 (structure M8, identité DVCR) — logique pure, sans Firebase.
///
/// Les jours, en-têtes et heures sont lus à l’heure de Paris quel que soit le
/// fuseau du téléphone : un match à 20 h au Dugauguez reste « 20h » et dans la
/// bonne case, même pour un supporter en déplacement.
library;

import '../../../features/home/domain/home_affiche.dart';
import '../../../features/home/domain/home_calendar_event.dart';
import '../../../models/fff_season_config.dart';
import '../../../models/season_palmares.dart';
import '../../../models/sedan_squad.dart';
import '../../../services/live_state_service.dart';
import '../../../features/prono/domain/prono_lock.dart';
import '../../../services/lineup_prediction_service.dart';
import '../../../models/match_model.dart';
import '../../../utils/match_calendar_filter.dart';
import '../../../utils/match_competition.dart';
import '../../../utils/youtube_parser.dart';
import '../../matches/matches_helpers.dart'
    show
        isSedanTeam,
        kFrenchMonthFull,
        kFrenchMonthShort,
        matchIncludesPreferredTeam,
        normalizeTeamLabel,
        teamMatchesPreference;

// ── Heure de Paris ──────────────────────────────────────────────────────────

DateTime _lastSundayAt1Utc(int year, int month) {
  final last = DateTime.utc(year, month + 1, 0);
  return DateTime.utc(year, month, last.day - (last.weekday % 7), 1);
}

/// Heure d’été UE : du dernier dimanche de mars au dernier dimanche
/// d’octobre, bascule à 01:00 UTC.
bool isParisSummerTime(DateTime instant) {
  final u = instant.toUtc();
  return !u.isBefore(_lastSundayAt1Utc(u.year, 3)) &&
      u.isBefore(_lastSundayAt1Utc(u.year, 10));
}

/// Champs = heure murale à Paris (objet marqué UTC, ne pas le reconvertir).
DateTime parisWallClock(DateTime instant) {
  final u = instant.toUtc();
  return u.add(Duration(hours: isParisSummerTime(u) ? 2 : 1));
}

/// Jour calendaire parisien (minuit, UTC — arithmétique sans piège DST).
DateTime parisDay(DateTime instant) {
  final w = parisWallClock(instant);
  return DateTime.utc(w.year, w.month, w.day);
}

DateTime _dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

int _daysBetween(DateTime from, DateTime to) =>
    _dateOnly(to).difference(_dateOnly(from)).inDays;

// ── Libellés ────────────────────────────────────────────────────────────────

const _weekdayShort = ['LUN', 'MAR', 'MER', 'JEU', 'VEN', 'SAM', 'DIM'];
const _weekdayFull = [
  'LUNDI',
  'MARDI',
  'MERCREDI',
  'JEUDI',
  'VENDREDI',
  'SAMEDI',
  'DIMANCHE',
];

String calendarMonthShortUpper(int month) =>
    kFrenchMonthShort[month - 1].replaceAll('.', '').toUpperCase();

/// « DÉCEMBRE 2026 ».
String calendarMonthTitle(int year, int month) =>
    '${kFrenchMonthFull[month - 1].toUpperCase()} $year';

/// « LUN 14 DÉC » (+ année si ce n’est pas celle d’aujourd’hui).
String calendarShortDate(DateTime day, {DateTime? today}) {
  final base =
      '${_weekdayShort[day.weekday - 1]} ${day.day} ${calendarMonthShortUpper(day.month)}';
  if (today != null && today.year != day.year) return '$base ${day.year}';
  return base;
}

/// En-tête de groupe : AUJOURD'HUI / DEMAIN / HIER / « LUN 14 DÉC ».
String calendarDayHeaderLabel(DateTime day, DateTime today) {
  switch (_daysBetween(today, day)) {
    case 0:
      return "AUJOURD'HUI";
    case 1:
      return 'DEMAIN';
    case -1:
      return 'HIER';
  }
  return calendarShortDate(day, today: today);
}

/// Petit libellé au-dessus de l’heure sur la carte : DEMAIN, JEUDI, SAM 3 JANV.
String calendarCardDayKicker(DateTime day, DateTime today) {
  final diff = _daysBetween(today, day);
  if (diff == 0) return "AUJOURD'HUI";
  if (diff == 1) return 'DEMAIN';
  if (diff == -1) return 'HIER';
  if (diff > 1 && diff < 7) return _weekdayFull[day.weekday - 1];
  return calendarShortDate(day, today: today);
}

/// « 19:00 ».
String calendarClock(DateTime instant) {
  final w = parisWallClock(instant);
  return '${w.hour.toString().padLeft(2, '0')}:${w.minute.toString().padLeft(2, '0')}';
}

/// « 19h », « 19h30 » (cases de la grille).
String calendarHourShort(DateTime instant) {
  final w = parisWallClock(instant);
  return w.minute == 0
      ? '${w.hour}h'
      : '${w.hour}h${w.minute.toString().padLeft(2, '0')}';
}

/// Heure du 1er rendez-vous (chrono) + « +N » pour les autres — jamais
/// plusieurs heures répétées dans une case jour.
String calendarDayHourSummary(Iterable<CalendarEntry> entries) {
  final list = entries.toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  if (list.isEmpty) return '';
  final lead = calendarHourShort(list.first.start);
  final extra = list.length - 1;
  return extra > 0 ? '$lead +$extra' : lead;
}

/// Jusqu’à [max] matchs aux tons de bâton distincts (favori / autre / coupe).
List<CalendarEntry> calendarDayToneMarks(
  Iterable<CalendarEntry> entries, {
  String? favoriteTeam,
  int max = 2,
}) {
  final matches = entries.where((e) => e.match != null).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  if (matches.isEmpty) {
    final only = entries.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return only.take(1).toList();
  }

  HomeWeekMarkerTone toneOf(CalendarEntry e) =>
      homeWeekMarkerTone(e.match!, favoriteTeam: favoriteTeam);

  final out = <CalendarEntry>[];
  final seen = <HomeWeekMarkerTone>{};
  // Priorité : un match favori s’il existe, puis les autres tons.
  for (final e in matches) {
    final t = toneOf(e);
    if (t == HomeWeekMarkerTone.favorite && seen.add(t)) {
      out.add(e);
      break;
    }
  }
  for (final e in matches) {
    if (out.length >= max) break;
    final t = toneOf(e);
    if (seen.add(t)) out.add(e);
  }
  if (out.isEmpty) out.add(matches.first);
  return out;
}

// ── Catégories ──────────────────────────────────────────────────────────────

/// Clés d’onglet. Les catégories d’événements gardent leur clé
/// `app_config/calendar_categories` (emission, dvcr_fc, coupe…).
abstract final class CalendarCat {
  static const tous = 'tous';

  /// Vue mois : tout le planning, sans puce de compétition.
  static const planning = 'planning';
  static const favoris = 'favoris';
  static const r1 = 'r1';
  static const r2 = 'r2';
  static const coupe = 'coupe';
  static const amical = 'amical';
  static const autre = 'autre';

  static const matchCategories = [r1, r2, coupe, amical, autre];
}

/// Catégorie d’un match. [fromR2] = document de `matches_r2`.
String calendarMatchCategory(MatchModel m, {bool fromR2 = false}) {
  if (fromR2 || MatchCompetition.isReserveOrR2(m.competition, matchId: m.id)) {
    return CalendarCat.r2;
  }
  if (MatchCompetition.isCup(m.competition)) return CalendarCat.coupe;
  if (MatchCompetition.isFriendly(m.competition)) return CalendarCat.amical;
  if (MatchCompetition.isRegularSeason(m.competition)) return CalendarCat.r1;
  return CalendarCat.autre;
}

/// Onglets : ★ Favoris, R1, R2, Coupes. Pas de « Tous », pas d’Émission
/// ni de DVCR FC. Le fil sans puce active ([CalendarCat.tous]) montre
/// tous les matchs et les événements.
List<String> calendarTabKeys({
  required List<CalendarCategory> eventCategories,
  Set<String> presentMatchCategories = const {},
}) {
  return const [
    CalendarCat.favoris,
    CalendarCat.r1,
    CalendarCat.r2,
    CalendarCat.coupe,
  ];
}

/// Classement FFF seulement pour une poule (R1 / R2). Pas en Coupes ni Favoris.
bool calendarTabShowsClassement(String tab) =>
    tab == CalendarCat.r1 || tab == CalendarCat.r2;

/// Effectif club seulement sur les onglets R1 / R2 (à côté de Récap).
bool calendarTabShowsEffectif(String tab) =>
    tab == CalendarCat.r1 || tab == CalendarCat.r2;

/// Périmètre Récap calé sur l’onglet catégorie (pas de 2ᵉ sélecteur R1/R2).
SeasonRecapScope calendarRecapScopeForTab(String tab) {
  if (tab == CalendarCat.r2) return SeasonRecapScope.r2;
  if (tab == CalendarCat.coupe) return SeasonRecapScope.cups;
  return SeasonRecapScope.r1;
}

/// Effectif R1 ou R2 selon l’onglet compétition calendrier.
SedanSquadTeam calendarEffectifTeamForTab(String tab) =>
    tab == CalendarCat.r2 ? SedanSquadTeam.r2 : SedanSquadTeam.r1;

bool calendarTabNeedsR1(String tab) =>
    tab == CalendarCat.tous ||
    tab == CalendarCat.planning ||
    tab == CalendarCat.favoris ||
    tab == CalendarCat.r1 ||
    tab == CalendarCat.coupe ||
    tab == CalendarCat.amical ||
    tab == CalendarCat.autre;

bool calendarTabNeedsR2(String tab) =>
    tab == CalendarCat.tous ||
    tab == CalendarCat.planning ||
    tab == CalendarCat.favoris ||
    tab == CalendarCat.r2;

// ── Entrées (match ou événement) ────────────────────────────────────────────

class CalendarEntry {
  final MatchModel? match;
  final CalendarEvent? event;
  final String category;

  const CalendarEntry.match(MatchModel this.match, {required this.category})
      : event = null;

  CalendarEntry.event(CalendarEvent e)
      : event = e,
        match = null,
        category = e.category;

  bool get isMatch => match != null;

  DateTime get start => match?.date ?? event!.startsAt;

  String get id => match != null ? 'm:${match!.id}' : 'e:${event!.id}';

  bool get involvesSedan =>
      match != null && MatchCalendarFilter.involvesSedan(match!);

  bool isLive(DateTime now, {LiveHubState hub = LiveHubState.empty}) {
    final m = match;
    if (m != null) return homeMatchBroadcastLive(m, hub);
    final e = event!;
    return e.hasLiveLink && e.isOnAirAt(now);
  }

  /// À venir : live ou pas encore sifflé (même règle que l’ancien onglet) ;
  /// événement tant que sa fenêtre de direct n’est pas finie.
  bool isUpcoming(DateTime now) {
    final m = match;
    if (m != null) return MatchCalendarFilter.belongsInUpcoming(m, now: now);
    return !now.isAfter(event!.liveUntil);
  }
}

/// Filtre actif : onglet + équipe favorite (feuille « Mon équipe favorite »).
class CalendarFilter {
  final String tab;
  final String? favoriteTeam;

  const CalendarFilter({required this.tab, this.favoriteTeam});

  bool get hasFavorite => favoriteTeam?.trim().isNotEmpty ?? false;

  CalendarFilter copyWith({String? tab, String? Function()? favoriteTeam}) =>
      CalendarFilter(
        tab: tab ?? this.tab,
        favoriteTeam: favoriteTeam != null ? favoriteTeam() : this.favoriteTeam,
      );
}

/// ★ Favoris : seulement les matchs de l’équipe favorite (rien sans choix).
bool calendarIsFavoriteMatch(MatchModel m, String? favoriteTeam) =>
    matchIncludesPreferredTeam(m, favoriteTeam);

/// Planning (vue mois) : tout, y compris la R2 hors Sedan et les événements.
/// Tous (liste sans puce) : toutes les équipes et les événements, mais la R2
/// seulement pour Sedan. Favoris : l’équipe favorite, sans les émissions.
bool calendarEntryPasses(CalendarEntry e, CalendarFilter f) {
  final m = e.match;
  switch (f.tab) {
    case CalendarCat.planning:
      return true;
    case CalendarCat.tous:
      return m == null ||
          e.category != CalendarCat.r2 ||
          MatchCalendarFilter.involvesSedan(m);
    case CalendarCat.favoris:
      return m != null && calendarIsFavoriteMatch(m, f.favoriteTeam);
    default:
      return e.category == f.tab;
  }
}

/// Matchs `matches` (R1, coupes, amicaux) : hors saisie admin, seulement les
/// compétitions connues — même règle que l’ancien onglet.
bool calendarKeepR1Doc(MatchModel m) =>
    m.manual || MatchCalendarFilter.isListedCompetition(m.competition);

List<CalendarEntry> calendarEntriesFrom({
  Iterable<MatchModel> r1 = const [],
  Iterable<MatchModel> r2 = const [],
  Iterable<CalendarEvent> events = const [],
  List<CalendarCategory> categories = kDefaultCalendarCategories,
}) {
  return [
    for (final m in r1)
      if (calendarKeepR1Doc(m))
        CalendarEntry.match(m, category: calendarMatchCategory(m)),
    for (final m in r2)
      CalendarEntry.match(m, category: calendarMatchCategory(m, fromR2: true)),
    for (final e in events)
      if (isCalendarEventVisible(e, categories)) CalendarEntry.event(e),
  ];
}

// ── Groupement ──────────────────────────────────────────────────────────────

class CalendarDayGroup {
  final DateTime day;
  final List<CalendarEntry> entries;

  const CalendarDayGroup(this.day, this.entries);
}

int _withinDay(CalendarEntry a, CalendarEntry b, bool descending) {
  final aRank = (a.involvesSedan || !a.isMatch) ? 0 : 1;
  final bRank = (b.involvesSedan || !b.isMatch) ? 0 : 1;
  if (aRank != bRank) return aRank - bRank;
  final byTime =
      descending ? b.start.compareTo(a.start) : a.start.compareTo(b.start);
  if (byTime != 0) return byTime;
  return a.id.compareTo(b.id);
}

/// Groupes par jour parisien. Dans un jour : CSSA / événements d’abord, puis
/// l’heure (croissante à venir, décroissante en passés).
List<CalendarDayGroup> groupCalendarEntriesByDay(
  Iterable<CalendarEntry> entries, {
  required bool descending,
}) {
  final byDay = <DateTime, List<CalendarEntry>>{};
  for (final e in entries) {
    byDay.putIfAbsent(parisDay(e.start), () => []).add(e);
  }
  final days = byDay.keys.toList()
    ..sort((a, b) => descending ? b.compareTo(a) : a.compareTo(b));
  return [
    for (final d in days)
      CalendarDayGroup(
        d,
        byDay[d]!..sort((a, b) => _withinDay(a, b, descending)),
      ),
  ];
}

/// À venir (croissant) / Passés (décroissant).
({List<CalendarEntry> upcoming, List<CalendarEntry> past}) splitCalendarEntries(
  Iterable<CalendarEntry> entries,
  DateTime now,
) {
  final upcoming = <CalendarEntry>[];
  final past = <CalendarEntry>[];
  for (final e in entries) {
    (e.isUpcoming(now) ? upcoming : past).add(e);
  }
  upcoming.sort((a, b) => a.start.compareTo(b.start));
  past.sort((a, b) => b.start.compareTo(a.start));
  return (upcoming: upcoming, past: past);
}

// ── Grille mensuelle ────────────────────────────────────────────────────────

class CalendarGridDay {
  final DateTime date;
  final bool inMonth;

  const CalendarGridDay(this.date, {required this.inMonth});
}

/// Semaines lundi → dimanche couvrant le mois, jours voisins inclus
/// (`inMonth == false`). Dates UTC : pas de doublon ni de trou au passage
/// heure d’été / heure d’hiver.
List<CalendarGridDay> calendarMonthGrid(int year, int month) {
  final first = DateTime.utc(year, month, 1);
  final daysInMonth = DateTime.utc(year, month + 1, 0).day;
  final lead = first.weekday - 1;
  final total = ((lead + daysInMonth + 6) ~/ 7) * 7;
  return [
    for (var i = 0; i < total; i++)
      CalendarGridDay(
        DateTime.utc(year, month, 1 - lead + i),
        inMonth: i >= lead && i < lead + daysInMonth,
      ),
  ];
}

int calendarMonthWeekCount(int year, int month) =>
    calendarMonthGrid(year, month).length ~/ 7;

/// Plage bornée de mois chargeables autour d’aujourd’hui (1er du mois, UTC).
List<DateTime> calendarMonthRange(
  DateTime today, {
  int before = 6,
  int after = 6,
}) {
  return [
    for (var i = -before; i <= after; i++)
      DateTime.utc(today.year, today.month + i, 1),
  ];
}

// ── Adversaire ──────────────────────────────────────────────────────────────

/// Adversaire vu du CSSA (ou de l’équipe favorite). `home == null` : match
/// sans équipe suivie → les deux noms.
({String name, String? logo, bool? home}) calendarOpponent(
  MatchModel m, {
  String? favoriteTeam,
}) {
  bool ours(String team) =>
      isSedanTeam(team) || teamMatchesPreference(team, favoriteTeam);
  if (ours(m.team1)) return (name: m.team2, logo: _clean(m.logo2), home: true);
  if (ours(m.team2)) return (name: m.team1, logo: _clean(m.logo1), home: false);
  return (name: '${m.team1} – ${m.team2}', logo: null, home: null);
}

String? _clean(String? url) {
  final t = url?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// Score affichable : seulement s’il existe en data (jamais inventé).
String? calendarScoreLabel(MatchModel m) {
  final s1 = m.score1;
  final s2 = m.score2;
  if (s1 == null || s2 == null) return null;
  return '$s1 – $s2';
}

/// Actions d’une carte match. Rappel : seulement les matchs CSSA à venir,
/// jamais une fois le direct lancé (statut `live` ou ce match sur
/// `live/current`). Prono score : R1 toute la poule + coupes Sedan (jamais
/// R2). Compo XI : Sedan seulement. « Faire mon prono » dans
/// `[kickoff − 7j, kickoff)` **et** hors direct. Un prono déjà posé reste
/// lisible (« Mon prono : X-Y »). Avant J-7 : CTA visible « Prono dans X ».
class CalendarMatchActions {
  final bool reminder;
  final bool pronoEligible;
  final bool pronoCanStart;

  /// Avant J-7 : afficher le countdown (pas masquer).
  final bool pronoSoon;

  /// Afficher le raccourci compo (ouvert **ou** bientôt).
  final bool compo;

  /// Fenêtre compo jouable `[kickoff − 7j, kickoff − 1j)`.
  final bool compoCanStart;

  /// Avant J-7 : « Compo dans X ».
  final bool compoSoon;

  const CalendarMatchActions({
    required this.reminder,
    required this.pronoEligible,
    required this.pronoCanStart,
    this.pronoSoon = false,
    this.compo = false,
    this.compoCanStart = false,
    this.compoSoon = false,
  });
}

CalendarMatchActions calendarMatchActions(
  MatchModel m, {
  required DateTime now,
  bool pronoOpen = true,
  LiveHubState hub = LiveHubState.empty,
}) {
  final beforeKickoff = !isMatchPronoLocked(m.date, now: now);
  final windowOpen = isMatchPronoWindowOpen(m.date, now: now);
  final tooEarly = isMatchPronoTooEarly(m.date, now: now);
  final broadcastLive = isMatchPronoClosedByLive(
    status: m.status.name,
    matchId: m.id,
    hubLive: hub.isMatchLive,
    hubMatchId: hub.liveMatchId,
  );
  final eligible = pronoOpen &&
      MatchCompetition.isPronoEligible(
        m.competition,
        matchId: m.id,
        team1: m.team1,
        team2: m.team2,
      );
  final compoOpen = LineupPredictionService.showsCompoShortcut(m, now: now);
  final compoSoon = LineupPredictionService.showsCompoComingSoon(m, now: now);
  return CalendarMatchActions(
    reminder: MatchCalendarFilter.involvesSedan(m) &&
        beforeKickoff &&
        m.status != MatchStatus.finished &&
        !homeMatchBroadcastLive(m, hub),
    pronoEligible: eligible,
    // Prono jouable seulement dans [kickoff − 7j, kickoff). Direct = fermé.
    pronoCanStart: eligible && windowOpen && !broadcastLive,
    pronoSoon: eligible && tooEarly,
    compo: compoOpen || compoSoon,
    compoCanStart: compoOpen,
    compoSoon: compoSoon,
  );
}

/// « Mon prono : 2-1 » — score déjà posé, sans les points (déjà sur l’écran Pronos).
String calendarPostedPronoLabel(int home, int away) => 'Mon prono : $home-$away';

/// Lien à partager pendant le direct : YouTube d’abord (hub `live/current`
/// s’il couvre ce match, sinon `youtubeUrl`), sinon l’autre flux DVCR.
/// `null` hors direct, ou s’il n’y a aucun lien http(s) — le bouton se cache.
String? calendarLiveShareUrl(
  MatchModel m, {
  LiveHubState hub = LiveHubState.empty,
}) {
  if (!homeMatchBroadcastLive(m, hub)) return null;
  final candidates = <String?>[
    if (hub.matchStreamBroadcast && homeHubCoversMatch(hub, m))
      hub.matchStreamUrl,
    m.youtubeUrl,
  ];
  String? youtube;
  String? other;
  for (final raw in candidates) {
    final url = _shareableHttpUrl(raw);
    if (url == null) continue;
    if (_isYoutubeUrl(url)) {
      youtube ??= url;
    } else {
      other ??= url;
    }
  }
  return youtube ?? other;
}

/// Message de la feuille de partage système (lien en dernier).
String calendarLiveShareText(MatchModel m, String url) {
  final comp = m.competition.trim();
  final line = comp.isEmpty
      ? '${m.team1} – ${m.team2}'
      : '${m.team1} – ${m.team2} · $comp';
  return 'En direct : $line\n$url';
}

bool calendarShareUrlIsYoutube(String url) => _isYoutubeUrl(url);

String? _shareableHttpUrl(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return null;
  final clean = YoutubeParser.canonicalUrl(t);
  if (clean == null || clean.isEmpty) return null;
  final uri = Uri.tryParse(clean);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  if (uri.host.isEmpty) return null;
  return clean;
}

bool _isYoutubeUrl(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return host.contains('youtube') || host == 'youtu.be';
}
// ── Équipe favorite ─────────────────────────────────────────────────────────

/// Nom enregistré quand on choisit le CSSA (toutes les équipes Sedan suivent).
const String kCalendarSedanTeam = 'CS Sedan Ardennes';

class CalendarTeamOption {
  final String name;
  final String? logo;

  const CalendarTeamOption(this.name, [this.logo]);
}

/// Ligne du classement live `ranking` (source FFF `classement_journees`).
class CalendarRankingRow {
  final String team;
  final String? season;
  final String? logo;

  const CalendarRankingRow(this.team, {this.season, this.logo});
}

/// Saison du tableau R1 à afficher : la saison calendaire si elle est dans
/// les lignes, sinon la plus récente étiquetée.
String calendarRankingSeason(
  Iterable<String?> seasons, {
  DateTime? now,
}) =>
    FffSeasonConfig.arrivalSeason(
      available: seasons.map((s) => s?.trim() ?? ''),
      now: now,
    );

/// Clubs du classement R1 de [season] uniquement (Sedan retiré : épinglé à part).
/// Une autre saison est ignorée. Les lignes sans saison ne servent que s’il
/// n’y a aucune ligne de [season] (tableau live pas encore étiqueté).
List<CalendarTeamOption> calendarCurrentR1Clubs(
  Iterable<CalendarRankingRow> rows, {
  required String season,
}) {
  final want = season.trim();
  bool labeled(CalendarRankingRow r) =>
      want.isNotEmpty && (r.season?.trim() ?? '') == want;
  final tagged = rows.where(labeled).toList();
  final source = tagged.isNotEmpty
      ? tagged
      : rows.where((r) => (r.season?.trim() ?? '').isEmpty);
  return _directoryFromNames([
    for (final r in source) (name: r.team, logo: r.logo),
  ]);
}

List<CalendarTeamOption> _directoryFromNames(
  Iterable<({String name, String? logo})> entries,
) {
  final byKey = <String, CalendarTeamOption>{};
  for (final e in entries) {
    final n = e.name.trim();
    if (n.isEmpty || isSedanTeam(n)) continue;
    final k = normalizeTeamLabel(n);
    final prev = byKey[k];
    final logo = _clean(e.logo);
    if (prev == null || (prev.logo == null && logo != null)) {
      byKey[k] = CalendarTeamOption(prev?.name ?? n, logo ?? prev?.logo);
    }
  }
  final out = byKey.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  return [for (final e in out) e.value];
}

/// Annuaire des clubs (hors Sedan, épinglé à part) : dédoublonné sur le nom
/// normalisé, premier écusson connu, tri alphabétique.
List<CalendarTeamOption> calendarTeamDirectory(
  Iterable<MatchModel> matches, {
  Iterable<String> extra = const [],
}) {
  return _directoryFromNames([
    for (final m in matches) ...[
      (name: m.team1, logo: m.logo1),
      (name: m.team2, logo: m.logo2),
    ],
    for (final n in extra) (name: n, logo: null),
  ]);
}

/// Recherche tolérante aux accents / casse.
List<CalendarTeamOption> calendarSearchTeams(
  List<CalendarTeamOption> teams,
  String query,
) {
  final q = normalizeTeamLabel(query);
  if (q.isEmpty) return teams;
  return [
    for (final t in teams)
      if (normalizeTeamLabel(t.name).contains(q)) t,
  ];
}

/// Écusson connu de l’équipe favorite (pour le bouton d’en-tête).
String? calendarFavoriteLogo(Iterable<MatchModel> matches, String? favorite) {
  if (favorite == null || favorite.trim().isEmpty) return null;
  for (final m in matches) {
    if (teamMatchesPreference(m.team1, favorite) && _clean(m.logo1) != null) {
      return _clean(m.logo1);
    }
    if (teamMatchesPreference(m.team2, favorite) && _clean(m.logo2) != null) {
      return _clean(m.logo2);
    }
  }
  return null;
}

/// Club de la liste = équipe favorite (nom exact normalisé ; Sedan ↔ Sedan).
bool calendarIsFavoriteTeamName(String team, String? favorite) {
  final f = favorite?.trim() ?? '';
  if (f.isEmpty) return false;
  if (isSedanTeam(team) && isSedanTeam(f)) return true;
  return normalizeTeamLabel(team) == normalizeTeamLabel(f);
}
