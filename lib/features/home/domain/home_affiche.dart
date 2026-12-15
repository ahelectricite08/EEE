/// Accueil « À l’affiche » + « Cette semaine » — logique pure (sans Firebase).
library;

import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/match_stats_schema.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/services/live_banner_format.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/utils/match_competition.dart';
import 'package:dvcr/utils/youtube_parser.dart';

// ── Heure de Paris ──────────────────────────────────────────────────────────

/// Heure murale Europe/Paris (règle UE : heure d’été du dernier dimanche de mars
/// 01:00 UTC au dernier dimanche d’octobre 01:00 UTC). Évite de charger la base
/// `timezone` au démarrage. Le résultat est un [DateTime] UTC dont les champs
/// (jour / heure) sont ceux de Paris — à n’utiliser que pour l’affichage et le
/// regroupement par jour.
DateTime parisWallClock(DateTime instant) {
  final utc = instant.toUtc();
  final offset = isParisSummerTime(utc) ? 2 : 1;
  final w = utc.add(Duration(hours: offset));
  return DateTime.utc(w.year, w.month, w.day, w.hour, w.minute, w.second);
}

bool isParisSummerTime(DateTime instant) {
  final utc = instant.toUtc();
  final start = _lastSundayUtc(utc.year, 3).add(const Duration(hours: 1));
  final end = _lastSundayUtc(utc.year, 10).add(const Duration(hours: 1));
  return !utc.isBefore(start) && utc.isBefore(end);
}

DateTime _lastSundayUtc(int year, int month) {
  final last = DateTime.utc(year, month + 1, 0);
  return last.subtract(Duration(days: last.weekday % 7));
}

String homeKickoffHour(DateTime instant) {
  final p = parisWallClock(instant);
  return '${p.hour.toString().padLeft(2, '0')}:'
      '${p.minute.toString().padLeft(2, '0')}';
}

const _weekdayShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const _monthShort = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// `SAM 19 DÉC.` (carte) — heure de Paris.
String homeAfficheDateLabel(DateTime instant) {
  final p = parisWallClock(instant);
  return '${_weekdayShort[p.weekday - 1]} ${p.day} ${_monthShort[p.month - 1]}'
      .toUpperCase();
}

/// Sous l’heure de la carte : Aujourd’hui / Demain / Dans N jours (la date est déjà en haut).
String homeCountdownLabel(DateTime instant, {required DateTime now}) {
  final diff = _parisDay(instant).difference(_parisDay(now)).inDays;
  if (diff <= 0) return 'Aujourd’hui';
  if (diff == 1) return 'Demain';
  return 'Dans $diff jours';
}

DateTime _parisDay(DateTime instant) {
  final p = parisWallClock(instant);
  return DateTime.utc(p.year, p.month, p.day);
}

// ── Compétitions (3 teintes max) ────────────────────────────────────────────

enum HomeCompetitionTone { r1, r2, cup, other }

HomeCompetitionTone homeCompetitionTone(MatchModel m) {
  if (MatchCompetition.isReserveOrR2(m.competition, matchId: m.id)) {
    return HomeCompetitionTone.r2;
  }
  if (MatchCompetition.isCup(m.competition)) return HomeCompetitionTone.cup;
  if (MatchCompetition.isRegularSeason(m.competition)) {
    return HomeCompetitionTone.r1;
  }
  return HomeCompetitionTone.other;
}

String homeCompetitionShort(HomeCompetitionTone tone) {
  switch (tone) {
    case HomeCompetitionTone.r1:
      return 'R1';
    case HomeCompetitionTone.r2:
      return 'R2';
    case HomeCompetitionTone.cup:
      return 'Coupe';
    case HomeCompetitionTone.other:
      return 'Autre';
  }
}

/// Bâton du semainier : pertinence équipe favorite, pas la poule R1/R2.
/// Coupe → bleu foncé ; match de l’équipe suivie → vert ; sinon → rouge.
enum HomeWeekMarkerTone { favorite, other, cup }

/// `true` si le match implique l’équipe suivie (CSSA si aucune préférence).
bool homeWeekIsFavoriteMatch(MatchModel m, String? favoriteTeam) {
  final fav = favoriteTeam?.trim() ?? '';
  return fav.isEmpty
      ? isSedanMatch(m)
      : matchIncludesPreferredTeam(m, fav);
}

HomeWeekMarkerTone homeWeekMarkerTone(
  MatchModel m, {
  String? favoriteTeam,
}) {
  if (MatchCompetition.isCup(m.competition)) return HomeWeekMarkerTone.cup;
  return homeWeekIsFavoriteMatch(m, favoriteTeam)
      ? HomeWeekMarkerTone.favorite
      : HomeWeekMarkerTone.other;
}

/// Libellé légende du bâton vert : nom d’équipe suivie (CSSA par défaut).
String homeWeekFavoriteLegendLabel(String? favoriteTeam) {
  final fav = favoriteTeam?.trim() ?? '';
  if (fav.isEmpty || isSedanTeam(fav)) return 'CSSA';
  return fav;
}

/// Légende semainier : équipe suivie / Régional 1 / Coupe.
String homeWeekMarkerShort(
  HomeWeekMarkerTone tone, {
  String? favoriteTeam,
}) {
  switch (tone) {
    case HomeWeekMarkerTone.favorite:
      return homeWeekFavoriteLegendLabel(favoriteTeam);
    case HomeWeekMarkerTone.other:
      return 'Régional 1';
    case HomeWeekMarkerTone.cup:
      return 'Coupe';
  }
}

/// Tons de bâton présents sur les matchs du jour (ordre favori → autre → coupe).
List<HomeWeekMarkerTone> homeWeekDayMatchTones(
  Iterable<MatchModel> matches, {
  String? favoriteTeam,
}) {
  final seen = <HomeWeekMarkerTone>{};
  for (final m in matches) {
    seen.add(homeWeekMarkerTone(m, favoriteTeam: favoriteTeam));
  }
  return [
    for (final t in HomeWeekMarkerTone.values)
      if (seen.contains(t)) t,
  ];
}

/// Colonne jour : match à écussons + un 2ᵉ match au ton différent si possible
/// (double bâton vert+rouge / bleu+autre). Le reste → « +N », tap = liste.
List<Object> homeWeekVisibleDayEntries(
  List<Object> entries, {
  required MatchModel? crest,
  String? favoriteTeam,
  int maxVisible = 2,
}) {
  if (entries.isEmpty) return const [];
  if (crest == null || entries.length == 1) {
    return entries.take(maxVisible).toList();
  }

  final crestTone = homeWeekMarkerTone(crest, favoriteTeam: favoriteTeam);
  Object? secondary;
  for (final e in entries) {
    if (identical(e, crest)) continue;
    if (e is MatchModel) {
      final tone = homeWeekMarkerTone(e, favoriteTeam: favoriteTeam);
      if (tone != crestTone) {
        secondary = e;
        break;
      }
    }
  }
  secondary ??= entries.firstWhere(
    (e) => !identical(e, crest),
    orElse: () => crest,
  );
  if (identical(secondary, crest)) return [crest];
  return [crest, secondary];
}

DateTime _homeWeekEntryStart(Object e) =>
    e is MatchModel ? e.date : (e as CalendarEvent).startsAt;

/// Premier rendez-vous du jour (ordre chronologique).
Object? homeWeekDayLeadEntry(Iterable<Object> entries) {
  Object? lead;
  DateTime? best;
  for (final e in entries) {
    final at = _homeWeekEntryStart(e);
    if (best == null || at.isBefore(best)) {
      best = at;
      lead = e;
    }
  }
  return lead;
}

/// Alias de [homeWeekDayLeadEntry].
Object? homeWeekDayChronoFirst(Iterable<Object> entries) =>
    homeWeekDayLeadEntry(entries);

/// Libellé d’état d’une entrée (DIRECT / score / heure).
String homeWeekEntryTimeLabel(
  Object entry, {
  LiveHubState hub = LiveHubState.empty,
}) {
  if (entry is MatchModel) {
    if (homeMatchBroadcastLive(entry, hub)) return 'DIRECT';
    if (entry.status == MatchStatus.finished &&
        entry.score1 != null &&
        entry.score2 != null) {
      return '${entry.score1}-${entry.score2}';
    }
    return homeKickoffHour(entry.date);
  }
  return homeKickoffHour((entry as CalendarEvent).startsAt);
}

/// Une seule heure par colonne : 1er match chrono. `+N` seulement s’il n’y a
/// **pas** deux bâtons de ton (évite le chevauchement graphique).
String homeWeekDayTimeSummary(
  List<Object> entries, {
  required int distinctMarkerTones,
  LiveHubState hub = LiveHubState.empty,
}) {
  final lead = homeWeekDayLeadEntry(entries);
  if (lead == null) return '';
  final base = homeWeekEntryTimeLabel(lead, hub: hub);
  if (distinctMarkerTones >= 2) return base;
  final extra = entries.length - 1;
  return extra > 0 ? '$base +$extra' : base;
}

// ── À l’affiche ─────────────────────────────────────────────────────────────

enum HomeAfficheKind { live, next, none }

/// Fait de jeu affiché sur la carte live (but, carton, remplacement).
class HomeLiveEvent {
  final String type;
  final int minute;
  final String label;
  final bool homeSide;

  const HomeLiveEvent({
    required this.type,
    required this.minute,
    required this.label,
    required this.homeSide,
  });
}

/// Tout ce que le direct `live/current` apporte en plus du score / de la minute.
class HomeLiveDetails {
  /// 2 max par équipe, les plus récents d’abord.
  final List<HomeLiveEvent> events;
  final int yellowHome;
  final int yellowAway;
  final int redHome;
  final int redAway;
  final bool statsAvailable;
  final bool lineupAvailable;
  final bool radioLive;

  /// Match suivi en direct sans flux vidéo.
  final bool noVideo;

  const HomeLiveDetails({
    this.events = const [],
    this.yellowHome = 0,
    this.yellowAway = 0,
    this.redHome = 0,
    this.redAway = 0,
    this.statsAvailable = false,
    this.lineupAvailable = false,
    this.radioLive = false,
    this.noVideo = false,
  });

  bool get hasCards => yellowHome + yellowAway + redHome + redAway > 0;
}

bool _teamsMatchName(String a, String b) {
  final x = a.trim().toUpperCase();
  final y = b.trim().toUpperCase();
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;
  const minPrefix = 6;
  if (x.length >= minPrefix &&
      y.length >= minPrefix &&
      x.substring(0, minPrefix) == y.substring(0, minPrefix)) {
    return true;
  }
  return x.startsWith(y) || y.startsWith(x);
}

bool _isHomeSideEvent(Map<String, dynamic> event, LiveHubState hub) {
  final direct = event['isHome'];
  if (direct is bool) return direct;
  final side = (event['side'] ?? event['teamSide'] ?? event['teamSlot'])
      .toString()
      .trim()
      .toLowerCase();
  if (side == 'home' || side == 'left' || side == 'dom') return true;
  if (side == 'away' || side == 'right' || side == 'ext') return false;
  final teamIndex = event['teamIndex'];
  if (teamIndex is num) return teamIndex.toInt() == 0;
  final rawTeam = (event['team'] ?? event['teamName'] ?? '').toString();
  if (rawTeam.isNotEmpty) {
    if (_teamsMatchName(rawTeam, hub.matchTeam1)) return true;
    if (_teamsMatchName(rawTeam, hub.matchTeam2)) return false;
  }
  return true;
}

HomeLiveDetails homeLiveDetailsFromHub(LiveHubState hub) {
  const kept = {'goal', 'yellow', 'red', 'substitution'};
  final all = <HomeLiveEvent>[];
  for (final e in hub.timelineEvents) {
    final type = (e['type'] as String? ?? '').trim().toLowerCase();
    if (!kept.contains(type)) continue;
    final raw = e['minute'];
    final minute =
        raw is num ? raw.toInt() : int.tryParse('${raw ?? 0}') ?? 0;
    final String label;
    if (type == 'substitution') {
      final line = MatchStatsSchema.eventPlayerLine(e);
      label = line.isEmpty ? 'Rempl.' : line;
    } else {
      final p = (e['player'] as String? ?? '').trim();
      label = p.isEmpty ? '?' : p;
    }
    all.add(HomeLiveEvent(
      type: type,
      minute: minute,
      label: label,
      homeSide: _isHomeSideEvent(e, hub),
    ));
  }
  all.sort((a, b) => b.minute.compareTo(a.minute));
  return HomeLiveDetails(
    events: [
      ...all.where((e) => e.homeSide).take(2),
      ...all.where((e) => !e.homeSide).take(2),
    ],
    yellowHome: hub.yellowHome,
    yellowAway: hub.yellowAway,
    redHome: hub.redHome,
    redAway: hub.redAway,
    statsAvailable: hub.liveStatsToggleOn,
    lineupAvailable: hub.liveLineupOnCard,
    radioLive: hub.radioLive,
    noVideo: !hub.matchStreamBroadcast,
  );
}

class HomeAfficheState {
  final HomeAfficheKind kind;
  final MatchModel? match;

  /// Score live : uniquement depuis `live/current` (ou le doc match) — jamais inventé.
  final int? scoreHome;
  final int? scoreAway;

  /// Chip minute / phase (`67'`, `MT`…) quand le direct est en cours.
  final String? minuteLabel;

  /// Lien YouTube du direct (hub live, sinon `youtubeUrl` du match).
  final String? watchUrl;

  /// Faits de jeu, cartons, stats / compo / radio — direct `live/current` uniquement.
  final HomeLiveDetails? liveDetails;

  /// Émission / événement du calendrier en direct (aucun match Sedan en cours).
  final CalendarEvent? event;
  final CalendarCategory? eventCategory;

  const HomeAfficheState._none()
      : kind = HomeAfficheKind.none,
        match = null,
        scoreHome = null,
        scoreAway = null,
        minuteLabel = null,
        watchUrl = null,
        liveDetails = null,
        event = null,
        eventCategory = null;

  static const none = HomeAfficheState._none();

  const HomeAfficheState.live({
    required MatchModel this.match,
    this.scoreHome,
    this.scoreAway,
    this.minuteLabel,
    this.watchUrl,
    this.liveDetails,
  })  : kind = HomeAfficheKind.live,
        event = null,
        eventCategory = null;

  const HomeAfficheState.next({
    required MatchModel this.match,
    this.watchUrl,
  })  : kind = HomeAfficheKind.next,
        scoreHome = null,
        scoreAway = null,
        minuteLabel = null,
        liveDetails = null,
        event = null,
        eventCategory = null;

  const HomeAfficheState.event({
    required CalendarEvent this.event,
    required CalendarCategory this.eventCategory,
    this.watchUrl,
  })  : kind = HomeAfficheKind.live,
        match = null,
        scoreHome = null,
        scoreAway = null,
        minuteLabel = null,
        liveDetails = null;

  bool get isEvent => event != null;

  bool get isLive => kind == HomeAfficheKind.live;
  bool get canWatch => watchUrl != null;
  bool get hasScore => scoreHome != null && scoreAway != null;
}

// ── L’avant-match DVCR ──────────────────────────────────────────────────────

/// Émission YouTube lancée 30 min avant le coup d’envoi.
const homeAvantMatchLead = Duration(minutes: 30);

/// Avant-match du prochain match, affiché sur la carte tant que le match n’a
/// pas commencé.
class HomeAvantMatch {
  final DateTime startsAt;

  /// Fenêtre ouverte : entre H-30 et le coup d’envoi.
  final bool onAir;

  const HomeAvantMatch({required this.startsAt, required this.onAir});

  /// `Dès 14:30 · YouTube` / `En ce moment · YouTube` (heure de Paris).
  String get subtitle => onAir
      ? 'En ce moment · YouTube'
      : 'Dès ${homeKickoffHour(startsAt)} · YouTube';
}

/// Null pendant un direct, un événement, ou une fois le coup d’envoi passé.
HomeAvantMatch? homeAvantMatchFor(
  HomeAfficheState state, {
  required DateTime now,
}) {
  final m = state.match;
  if (state.kind != HomeAfficheKind.next || state.isEvent || m == null) {
    return null;
  }
  if (m.status != MatchStatus.upcoming || !now.isBefore(m.date)) return null;
  final startsAt = m.date.subtract(homeAvantMatchLead);
  return HomeAvantMatch(startsAt: startsAt, onAir: !now.isBefore(startsAt));
}

String? _cleanWatchUrl(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return null;
  return YoutubeParser.canonicalUrl(t);
}

bool _looseTeam(String a, String b) {
  final at = a.trim().toUpperCase();
  final bt = b.trim().toUpperCase();
  if (at.isEmpty || bt.isEmpty) return false;
  final aw = at.split(RegExp(r'\s+')).first;
  final bw = bt.split(RegExp(r'\s+')).first;
  return at.contains(bw) || bt.contains(aw);
}

/// Le `live/current` vise-t-il ce match ? (ID d’abord, sinon noms d’équipes.)
bool homeHubCoversMatch(LiveHubState hub, MatchModel m) {
  final id = hub.liveMatchId.trim();
  if (id.isNotEmpty) return id == m.id;
  final t1 = hub.matchTeam1;
  final t2 = hub.matchTeam2;
  if (t1.trim().isEmpty && t2.trim().isEmpty) return false;
  return (_looseTeam(t1, m.team1) && _looseTeam(t2, m.team2)) ||
      (_looseTeam(t1, m.team2) && _looseTeam(t2, m.team1));
}

/// Staff a lancé ce match.
///
/// `SeedService.startLive` ne touche pas `matches/{id}.status` : le direct
/// existe dès que `live/current` est là et vise la fiche (`matchId`, sinon
/// les noms). Une fiche déjà `status: live` compte aussi.
bool homeMatchBroadcastLive(MatchModel m, LiveHubState hub) {
  if (m.status == MatchStatus.live) return true;
  return hub.isMatchLive && homeHubCoversMatch(hub, m);
}

/// ID d’un direct sans `matchId` (pas de fiche ouvrable).
const homeLiveHubSyntheticId = 'live_hub';

/// 1) Direct (hub live) · 2) match Sedan marqué live · 3) événement du calendrier
/// en direct avec lien YouTube · 4) prochain Sedan · sinon rien.
HomeAfficheState resolveHomeAffiche({
  required List<MatchModel> upcoming,
  required List<MatchModel> results,
  required LiveHubState hub,
  required DateTime now,
  List<CalendarEvent> events = const [],
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  /// Admin sandbox : affiche le hub `isTest` (invisible pour les lambda).
  bool includeTestLive = false,
}) {
  final catalog = [...upcoming, ...results];

  // Mode test : hub sandbox masqué sauf si [includeTestLive] (compte admin).
  final hubVisible =
      hub.isMatchLive && (!hub.isTestLive || includeTestLive);
  if (hubVisible) {
    MatchModel? found;
    final id = hub.liveMatchId.trim();
    for (final m in catalog) {
      if (id.isNotEmpty ? m.id == id : homeHubCoversMatch(hub, m)) {
        found = m;
        break;
      }
    }
    // Match absent du cache local (R2, fiche manuelle…) : reconstitué depuis le
    // direct lui-même — jamais rattaché à un autre match du calendrier.
    if (found == null &&
        (hub.matchTeam1.trim().isNotEmpty || hub.matchTeam2.trim().isNotEmpty)) {
      found = MatchModel(
        id: id.isNotEmpty ? id : homeLiveHubSyntheticId,
        team1: hub.matchTeam1,
        team2: hub.matchTeam2,
        logo1: hub.matchLogo1,
        logo2: hub.matchLogo2,
        date: now,
        competition: '',
        status: MatchStatus.live,
      );
    }
    if (found != null) {
      final streamUrl = hub.matchStreamBroadcast
          ? _cleanWatchUrl(hub.matchStreamUrl)
          : null;
      return HomeAfficheState.live(
        match: _withHubIdentity(found, hub),
        scoreHome: hub.scoreHome,
        scoreAway: hub.scoreAway,
        minuteLabel: LiveBannerFormat.minuteLabel(hub),
        watchUrl: streamUrl ?? _cleanWatchUrl(found.youtubeUrl),
        liveDetails: homeLiveDetailsFromHub(hub),
      );
    }
  }

  for (final m in upcoming) {
    if (m.status == MatchStatus.live && isSedanMatch(m)) {
      return HomeAfficheState.live(
        match: m,
        scoreHome: m.score1,
        scoreAway: m.score2,
        watchUrl: _cleanWatchUrl(m.youtubeUrl),
      );
    }
  }

  final onAir = liveCalendarEvent(events, now, categories: categories);
  if (onAir != null) {
    return HomeAfficheState.event(
      event: onAir,
      eventCategory: calendarCategoryFor(onAir.category, categories),
      watchUrl: _cleanWatchUrl(onAir.youtubeUrl),
    );
  }

  final next = upcoming
      .where(isSedanMatch)
      .where((m) => m.status == MatchStatus.upcoming && m.date.isAfter(now))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  if (next.isNotEmpty) {
    final m = next.first;
    return HomeAfficheState.next(
      match: m,
      watchUrl: _cleanWatchUrl(m.youtubeUrl),
    );
  }
  return HomeAfficheState.none;
}

MatchModel _withHubIdentity(MatchModel m, LiveHubState hub) {
  String pick(String hubValue, String? fallback) =>
      hubValue.trim().isNotEmpty ? hubValue : (fallback ?? '');
  return MatchModel(
    id: m.id,
    team1: pick(hub.matchTeam1, m.team1),
    team2: pick(hub.matchTeam2, m.team2),
    logo1: pick(hub.matchLogo1, m.logo1),
    logo2: pick(hub.matchLogo2, m.logo2),
    score1: m.score1,
    score2: m.score2,
    date: m.date,
    competition: m.competition,
    status: MatchStatus.live,
    replayVideoId: m.replayVideoId,
    youtubeUrl: m.youtubeUrl,
    stats: m.stats,
    rank1: m.rank1,
    rank2: m.rank2,
    form1: m.form1,
    form2: m.form2,
    wdl1: m.wdl1,
    wdl2: m.wdl2,
    stadiumImageUrl: m.stadiumImageUrl,
    lieu: m.lieu,
    ville: m.ville,
    city: m.city,
    adresse: m.adresse,
    earlyPublish: m.earlyPublish,
    statsState: m.statsState,
    showStats: m.showStats,
    fffSeason: m.fffSeason,
    manual: m.manual,
    streamBroadcast: m.streamBroadcast,
  );
}

// ── Cette semaine ───────────────────────────────────────────────────────────

enum HomeWeekFilter { favoris, tous }

class HomeWeekDay {
  /// Jour civil de Paris (DateTime UTC à minuit, champs = Paris).
  final DateTime day;
  final bool isToday;
  final bool isPast;
  final List<MatchModel> matches;

  /// Émissions / événements du calendrier (triés par heure).
  final List<CalendarEvent> events;

  const HomeWeekDay({
    required this.day,
    required this.isToday,
    required this.isPast,
    required this.matches,
    this.events = const [],
  });

  bool get isEmpty => matches.isEmpty && events.isEmpty;
  int get entryCount => matches.length + events.length;
}

/// Lundi (jour civil Paris) de la semaine de [now].
DateTime homeWeekMonday(DateTime now) {
  final today = _parisDay(now);
  return today.subtract(Duration(days: today.weekday - 1));
}

/// Pages du bandeau semaine : 8 semaines en arrière, 12 en avant.
const homeWeekMinOffset = -8;
const homeWeekMaxOffset = 12;
const homeWeekPageCount = homeWeekMaxOffset - homeWeekMinOffset + 1;

int homeWeekPageForOffset(int offset) => offset - homeWeekMinOffset;
int homeWeekOffsetForPage(int page) => page + homeWeekMinOffset;

/// Lundi (jour civil Paris) de la semaine [offset] par rapport à celle de [now].
/// Calcul sur des dates UTC « murales » : pas de saut d’heure d’été.
DateTime homeWeekMondayAt(DateTime now, int offset) =>
    homeWeekMonday(now).add(Duration(days: 7 * offset));

/// Clé de cache stable (`2026-12-14`).
String homeWeekKey(DateTime monday) =>
    '${monday.year}-${monday.month.toString().padLeft(2, '0')}-'
    '${monday.day.toString().padLeft(2, '0')}';

/// Bornes de lecture Firestore (instants) couvrant lun 00:00 → lun suivant 00:00
/// à Paris, avec 5 h avant / 1 h après ; le découpage exact se fait ensuite
/// en heure de Paris.
({DateTime start, DateTime end}) homeWeekFetchRange(DateTime monday) {
  final start = DateTime.utc(monday.year, monday.month, monday.day)
      .subtract(const Duration(hours: 5));
  final end = DateTime.utc(monday.year, monday.month, monday.day + 7)
      .add(const Duration(hours: 1));
  return (start: start, end: end);
}

/// Une seule lecture pour tout le bandeau balayable (−8 … +12 semaines).
({DateTime start, DateTime end}) homeWeekStripFetchRange(DateTime now) {
  final from = homeWeekFetchRange(homeWeekMondayAt(now, homeWeekMinOffset));
  final to = homeWeekFetchRange(homeWeekMondayAt(now, homeWeekMaxOffset));
  return (start: from.start, end: to.end);
}

/// Semaine sans entrée : le prochain coup d’envoi déjà connu, sinon [fallback].
/// [weekSunday] est le dimanche civil (UTC « mural » Paris) de la semaine affichée.
String homeWeekEmptyLabel({
  required DateTime weekSunday,
  required Iterable<MatchModel> matches,
  required String fallback,
}) {
  MatchModel? next;
  for (final m in matches) {
    final day = _parisDay(m.date);
    if (!day.isAfter(weekSunday)) continue;
    if (next == null || m.date.isBefore(next.date)) next = m;
  }
  if (next == null) return fallback;
  final p = parisWallClock(next.date);
  return 'Prochain : ${_weekdayShort[p.weekday - 1]} ${p.day} '
      '${_monthShort[p.month - 1]}';
}

String homeWeekTitle(int offset, DateTime monday) {
  if (offset == 0) return 'CETTE SEMAINE';
  if (offset == 1) return 'SEMAINE PROCHAINE';
  if (offset == -1) return 'SEMAINE DERNIÈRE';
  final month = _monthShort[monday.month - 1].replaceAll('.', '');
  return 'SEMAINE DU ${monday.day} $month'.toUpperCase();
}

/// `14 – 20 déc.` / `28 déc. – 3 janv. 2027` (année si elle change).
String homeWeekRangeLabel(DateTime monday) {
  final sunday = monday.add(const Duration(days: 6));
  final m1 = _monthShort[monday.month - 1];
  final m2 = _monthShort[sunday.month - 1];
  if (monday.month == sunday.month) return '${monday.day} – ${sunday.day} $m2';
  final year = monday.year != sunday.year ? ' ${sunday.year}' : '';
  return '${monday.day} $m1 – ${sunday.day} $m2$year';
}

/// Catégories d’événements présentes dans la semaine, dans l’ordre de la config.
List<CalendarCategory> homeWeekEventCategories(
  List<HomeWeekDay> days,
  List<CalendarCategory> categories,
) {
  final keys = <String>{
    for (final d in days)
      for (final e in d.events) e.category,
  };
  final out = <CalendarCategory>[
    for (final c in categories)
      if (keys.remove(c.key)) c,
  ];
  for (final k in keys) {
    out.add(CalendarCategory.fallback(k));
  }
  return out;
}

/// Favoris : équipe favorite du profil (CSSA par défaut).
/// Tous : tous les matchs R1 (et autres compétitions `matches`) + la R2 de Sedan uniquement.
List<MatchModel> filterHomeWeekMatches(
  Iterable<MatchModel> matches,
  HomeWeekFilter filter, {
  String? favoriteTeam,
}) {
  final fav = favoriteTeam?.trim() ?? '';
  return matches.where((m) {
    final r2 = homeCompetitionTone(m) == HomeCompetitionTone.r2;
    switch (filter) {
      case HomeWeekFilter.favoris:
        return fav.isEmpty ? isSedanMatch(m) : matchIncludesPreferredTeam(m, fav);
      case HomeWeekFilter.tous:
        return !r2 || isSedanMatch(m);
    }
  }).toList();
}

/// 7 jours lundi → dimanche (heure de Paris) de la semaine [weekOffset],
/// matchs dédoublonnés et triés (Sedan d’abord, puis heure) + événements
/// visibles (publiés, catégorie active).
List<HomeWeekDay> buildHomeWeek({
  required DateTime now,
  required Iterable<MatchModel> matches,
  int weekOffset = 0,
  Iterable<CalendarEvent> events = const [],
  List<CalendarCategory> categories = kDefaultCalendarCategories,
}) {
  final monday = homeWeekMondayAt(now, weekOffset);
  final today = _parisDay(now);
  final buckets = List.generate(7, (_) => <MatchModel>[]);
  final eventBuckets = List.generate(7, (_) => <CalendarEvent>[]);
  final seen = <String>{};
  for (final m in matches) {
    if (!seen.add(m.id)) continue;
    final idx = _parisDay(m.date).difference(monday).inDays;
    if (idx < 0 || idx > 6) continue;
    buckets[idx].add(m);
  }
  final seenEvents = <String>{};
  for (final e in events) {
    if (!seenEvents.add(e.id) || !isCalendarEventVisible(e, categories)) {
      continue;
    }
    final idx = _parisDay(e.startsAt).difference(monday).inDays;
    if (idx < 0 || idx > 6) continue;
    eventBuckets[idx].add(e);
  }
  return List.generate(7, (i) {
    final day = monday.add(Duration(days: i));
    final list = buckets[i]
      ..sort((a, b) => compareMatchesWithinDay(a, b, descending: false));
    final ev = eventBuckets[i]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return HomeWeekDay(
      day: day,
      isToday: day == today,
      isPast: day.isBefore(today),
      matches: List.unmodifiable(list),
      events: List.unmodifiable(ev),
    );
  });
}
