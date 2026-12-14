/// La Tribune (onglet Communauté) : ce que le hub affiche, en logique pure.
library;

import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/domain/home_week_sheet.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/user_role.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/services/emission_poll_service.dart';
import 'package:dvcr/services/live_banner_format.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/utils/chat_live_salon.dart';

// ── En direct dans la tribune ───────────────────────────────────────────────

enum TribuneLiveKind { match, emission }

/// Avant le coup d’envoi, la carte s’ouvre ce délai plus tôt (jour de match).
const tribunePreMatchWindow = Duration(hours: 3);

class TribuneLive {
  final TribuneLiveKind kind;

  /// Match : `MI-TEMPS`, `67'`, `COUP D’ENVOI 15:00`… Émission : `EN DIRECT`.
  final String statusLabel;

  /// Match commencé ou émission à l’antenne (sinon : avant-match).
  final bool onAir;

  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;

  /// Score uniquement s’il vient des données (live ou fiche match).
  final int? scoreHome;
  final int? scoreAway;
  final String competition;
  final HomeCompetitionTone tone;

  /// Dernier fait de jeu (`⚽ Diallo 58'`), vide sinon.
  final String lastEvent;

  /// Émission.
  final String title;

  /// Spectateurs du direct émission (`live/emission.viewers`), 0 si absent.
  final int viewers;

  const TribuneLive({
    required this.kind,
    required this.statusLabel,
    required this.onAir,
    this.team1 = '',
    this.team2 = '',
    this.logo1,
    this.logo2,
    this.scoreHome,
    this.scoreAway,
    this.competition = '',
    this.tone = HomeCompetitionTone.other,
    this.lastEvent = '',
    this.title = '',
    this.viewers = 0,
  });

  bool get hasScore => scoreHome != null && scoreAway != null;
}

bool _isSedanMatch(MatchModel m) => isSedanTeam(m.team1) || isSedanTeam(m.team2);

String? _nonEmpty(String? s) {
  final t = s?.trim() ?? '';
  return t.isEmpty ? null : t;
}

/// Carte « En direct dans la tribune » : match CSSA en direct ou imminent,
/// émission à l’antenne (doc `live/emission` ou créneau `calendar_events`).
/// `null` = pas de carte.
TribuneLive? tribuneLiveFor({
  required LiveHubState live,
  required Iterable<MatchModel> matches,
  required Iterable<CalendarEvent> events,
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  required DateTime now,
}) {
  if (live.isMatchLive) {
    MatchModel? model;
    for (final m in matches) {
      if (m.id == live.liveMatchId) {
        model = m;
        break;
      }
    }
    return TribuneLive(
      kind: TribuneLiveKind.match,
      statusLabel: LiveBannerFormat.minuteLabel(live),
      onAir: true,
      team1: _nonEmpty(live.matchTeam1) ?? model?.team1 ?? '',
      team2: _nonEmpty(live.matchTeam2) ?? model?.team2 ?? '',
      logo1: _nonEmpty(live.matchLogo1) ?? model?.logo1,
      logo2: _nonEmpty(live.matchLogo2) ?? model?.logo2,
      scoreHome: live.scoreHome,
      scoreAway: live.scoreAway,
      competition: model?.competition ?? '',
      tone: model == null
          ? HomeCompetitionTone.other
          : homeCompetitionTone(model),
      lastEvent: LiveBannerFormat.lastEventLine(live),
    );
  }

  if (live.isEmissionLive) {
    return TribuneLive(
      kind: TribuneLiveKind.emission,
      statusLabel: 'EN DIRECT',
      onAir: true,
      title: live.emissionTitle.trim().isEmpty
          ? 'ÉMISSION DVCR'
          : live.emissionTitle.trim(),
      viewers: live.emissionViewers,
    );
  }

  final match = _matchDayMatch(matches, now);
  if (match != null) {
    final started = homeMatchPhase(match, now: now) == HomeMatchPhase.live ||
        !now.isBefore(match.date);
    final withScore = match.status == MatchStatus.live &&
        match.score1 != null &&
        match.score2 != null;
    return TribuneLive(
      kind: TribuneLiveKind.match,
      statusLabel: started
          ? 'EN DIRECT'
          : 'COUP D’ENVOI ${homeKickoffHour(match.date)}',
      onAir: started,
      team1: match.team1,
      team2: match.team2,
      logo1: match.logo1,
      logo2: match.logo2,
      scoreHome: withScore ? match.score1 : null,
      scoreAway: withScore ? match.score2 : null,
      competition: match.competition,
      tone: homeCompetitionTone(match),
    );
  }

  final emission = liveCalendarEvent(
    events.where((e) => e.category == 'emission'),
    now,
    categories: categories,
  );
  if (emission != null) {
    return TribuneLive(
      kind: TribuneLiveKind.emission,
      statusLabel: 'EN DIRECT',
      onAir: true,
      title: emission.title.trim().isEmpty
          ? 'ÉMISSION DVCR'
          : emission.title.trim(),
    );
  }
  return null;
}

/// Match CSSA en cours ou dont le coup d’envoi est dans moins de
/// [tribunePreMatchWindow] ; jamais un match terminé.
MatchModel? _matchDayMatch(Iterable<MatchModel> matches, DateTime now) {
  MatchModel? best;
  for (final m in matches) {
    if (!_isSedanMatch(m) || m.status == MatchStatus.finished) continue;
    final live = m.status == MatchStatus.live;
    final opens = m.date.subtract(tribunePreMatchWindow);
    final closes = m.date.add(homeMatchAssumedLength);
    final inWindow = !now.isBefore(opens) && now.isBefore(closes);
    if (!live && !inWindow) continue;
    if (best == null || m.date.isBefore(best.date)) best = m;
  }
  return best;
}

// ── Bandeau score dans le salon ─────────────────────────────────────────────

enum TribuneChatStripPhase { upcoming, live, finished, emission }

/// Bandeau compact sous le header d’un salon. `null` = masqué.
class TribuneChatStrip {
  final TribuneChatStripPhase phase;
  final String statusLabel;
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final int? scoreHome;
  final int? scoreAway;
  final String title;

  /// Fiche `matches/{id}` à écouter (un seul doc) et à ouvrir au tap.
  final String? matchId;

  /// Lien direct (match ou émission) si pas de fiche, ou « Regarder ».
  final String? watchUrl;

  const TribuneChatStrip({
    required this.phase,
    required this.statusLabel,
    this.team1 = '',
    this.team2 = '',
    this.logo1,
    this.logo2,
    this.scoreHome,
    this.scoreAway,
    this.title = '',
    this.matchId,
    this.watchUrl,
  });

  bool get hasScore => scoreHome != null && scoreAway != null;
}

/// Salon où l’on parle du direct : Tribune / Général, le salon du match
/// (R1, réserve, coupe), ou le salon émission. Pas Mercato ni un salon à côté.
bool tribuneSalonCarriesLive({
  required String salonName,
  required TribuneLiveKind kind,
  String competition = '',
  String team1 = '',
  String team2 = '',
}) {
  final n = salonName.trim().toLowerCase();
  if (n.isEmpty) return false;
  final main = n.contains('tribune') ||
      n.contains('général') ||
      n.contains('general');
  if (kind == TribuneLiveKind.emission) {
    return main ||
        n.contains('émission') ||
        n.contains('emission') ||
        n.contains('podcast');
  }
  if (main) return true;
  final matchKind = ChatLiveSalon.kindFor(
    competition: competition,
    team1: team1,
    team2: team2,
  );
  return ChatLiveSalon.pickSalonId(
        kind: matchKind,
        salons: [(id: 'room', name: salonName)],
      ) ==
      'room';
}

/// Après le coup de sifflet, le bandeau reste le temps d’en parler.
const tribunePostMatchWindow = Duration(hours: 3);

MatchModel? _chatWindowMatch(Iterable<MatchModel> matches, DateTime now) {
  MatchModel? best;
  for (final m in matches) {
    if (!_isSedanMatch(m)) continue;
    final opens = m.date.subtract(tribunePreMatchWindow);
    final closes = m.date.add(homeMatchAssumedLength + tribunePostMatchWindow);
    final on = m.status == MatchStatus.live ||
        (!now.isBefore(opens) && now.isBefore(closes));
    if (!on) continue;
    if (best == null || m.date.isBefore(best.date)) best = m;
  }
  return best;
}

MatchModel? _matchById(Iterable<MatchModel> matches, String id) {
  if (id.isEmpty) return null;
  for (final m in matches) {
    if (m.id == id) return m;
  }
  return null;
}

bool _syntheticLiveId(String id) => RegExp(r'^live_\d+$').hasMatch(id);

String? _watchable(String? url) {
  final t = url?.trim() ?? '';
  return t.isEmpty ? null : t;
}

/// Score + statut dans le salon ouvert. Masqué hors fenêtre, ou si le salon
/// n’est pas celui du match / de l’émission / de la Tribune.
TribuneChatStrip? tribuneChatStrip({
  required String salonName,
  required LiveHubState live,
  required Iterable<MatchModel> matches,
  required Iterable<CalendarEvent> events,
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  required DateTime now,
}) {
  if (live.isMatchLive) {
    final model = _matchById(matches, live.liveMatchId);
    final team1 = _nonEmpty(live.matchTeam1) ?? model?.team1 ?? '';
    final team2 = _nonEmpty(live.matchTeam2) ?? model?.team2 ?? '';
    if (!tribuneSalonCarriesLive(
      salonName: salonName,
      kind: TribuneLiveKind.match,
      competition: model?.competition ?? '',
      team1: team1,
      team2: team2,
    )) {
      return null;
    }
    final id = _syntheticLiveId(live.liveMatchId) ? null : _nonEmpty(live.liveMatchId);
    return TribuneChatStrip(
      phase: TribuneChatStripPhase.live,
      statusLabel: LiveBannerFormat.minuteLabel(live),
      team1: team1,
      team2: team2,
      logo1: _nonEmpty(live.matchLogo1) ?? model?.logo1,
      logo2: _nonEmpty(live.matchLogo2) ?? model?.logo2,
      scoreHome: live.scoreHome,
      scoreAway: live.scoreAway,
      matchId: id ?? model?.id,
      watchUrl: _watchable(model?.youtubeUrl) ?? _watchable(live.matchStreamUrl),
    );
  }

  if (live.isEmissionLive) {
    if (!tribuneSalonCarriesLive(
      salonName: salonName,
      kind: TribuneLiveKind.emission,
    )) {
      return null;
    }
    final title = live.emissionTitle.trim().isEmpty
        ? 'ÉMISSION DVCR'
        : live.emissionTitle.trim();
    return TribuneChatStrip(
      phase: TribuneChatStripPhase.emission,
      statusLabel: 'EN DIRECT',
      title: title,
      watchUrl: _watchable(live.emissionStreamUrl),
    );
  }

  final match = _chatWindowMatch(matches, now);
  if (match != null &&
      tribuneSalonCarriesLive(
        salonName: salonName,
        kind: TribuneLiveKind.match,
        competition: match.competition,
        team1: match.team1,
        team2: match.team2,
      )) {
    final finished = match.status == MatchStatus.finished ||
        (match.status != MatchStatus.live &&
            !now.isBefore(match.date.add(homeMatchAssumedLength)));
    final started = match.status == MatchStatus.live || !now.isBefore(match.date);
    final scored = match.score1 != null && match.score2 != null;
    if (finished) {
      final bit = scored ? ' ${match.score1}-${match.score2}' : '';
      return TribuneChatStrip(
        phase: TribuneChatStripPhase.finished,
        statusLabel: 'TERMINÉ$bit',
        team1: match.team1,
        team2: match.team2,
        logo1: match.logo1,
        logo2: match.logo2,
        scoreHome: scored ? match.score1 : null,
        scoreAway: scored ? match.score2 : null,
        matchId: match.id,
        watchUrl: _watchable(match.youtubeUrl),
      );
    }
    if (!started) {
      return TribuneChatStrip(
        phase: TribuneChatStripPhase.upcoming,
        statusLabel: '${homeKickoffHour(match.date)} · À VENIR',
        team1: match.team1,
        team2: match.team2,
        logo1: match.logo1,
        logo2: match.logo2,
        matchId: match.id,
        watchUrl: _watchable(match.youtubeUrl),
      );
    }
    return TribuneChatStrip(
      phase: TribuneChatStripPhase.live,
      statusLabel: 'EN DIRECT',
      team1: match.team1,
      team2: match.team2,
      logo1: match.logo1,
      logo2: match.logo2,
      scoreHome: scored ? match.score1 : null,
      scoreAway: scored ? match.score2 : null,
      matchId: match.id,
      watchUrl: _watchable(match.youtubeUrl),
    );
  }

  final emission = liveCalendarEvent(
    events.where((e) => e.category == 'emission'),
    now,
    categories: categories,
  );
  if (emission != null &&
      tribuneSalonCarriesLive(
        salonName: salonName,
        kind: TribuneLiveKind.emission,
      )) {
    final title = emission.title.trim().isEmpty
        ? 'ÉMISSION DVCR'
        : emission.title.trim();
    return TribuneChatStrip(
      phase: TribuneChatStripPhase.emission,
      statusLabel: 'EN DIRECT',
      title: title,
      watchUrl: _watchable(emission.youtubeUrl),
    );
  }
  return null;
}

// ── Salons ──────────────────────────────────────────────────────────────────

class TribuneSalon {
  final String id;
  final String name;
  final int order;
  final bool isLive;

  /// Champ optionnel `adherentsOnly` sur `chat_salons/{id}` (absent = ouvert).
  final bool adherentsOnly;
  final bool archived;

  const TribuneSalon({
    required this.id,
    required this.name,
    this.order = 0,
    this.isLive = false,
    this.adherentsOnly = false,
    this.archived = false,
  });

  factory TribuneSalon.fromMap(String id, Map<String, dynamic>? data) {
    final name = (data?['name'] as String? ?? '').trim();
    return TribuneSalon(
      id: id,
      name: name.isEmpty ? (id == 'general' ? 'Général' : id) : name,
      order: (data?['order'] as num?)?.toInt() ?? 0,
      isLive: data?['isLive'] == true,
      adherentsOnly: data?['adherentsOnly'] == true,
      archived: data?['archived'] == true,
    );
  }
}

/// Salons permanents non archivés, triés ; « Général » toujours présent.
List<TribuneSalon> visibleTribuneSalons(Iterable<TribuneSalon> all) {
  final list = all
      .where((s) => !ChatLiveSalon.isTemporaryId(s.id) && !s.archived)
      .toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  if (!list.any((s) => s.id == ChatLiveSalon.fallbackSalonId)) {
    list.insert(
      0,
      const TribuneSalon(id: ChatLiveSalon.fallbackSalonId, name: 'Général'),
    );
  }
  return list;
}

/// Salon ouvert par « Rejoindre » : celui que la Cloud Function a marqué
/// `isLive`, sinon le meilleur par type de match / nom d’émission.
String tribuneLiveSalonId(TribuneLive live, List<TribuneSalon> salons) {
  for (final s in salons) {
    if (s.isLive) return s.id;
  }
  if (live.kind == TribuneLiveKind.match) {
    return ChatLiveSalon.pickSalonId(
      kind: ChatLiveSalon.kindFor(
        competition: live.competition,
        team1: live.team1,
        team2: live.team2,
      ),
      salons: [for (final s in salons) (id: s.id, name: s.name)],
    );
  }
  for (final s in salons) {
    final n = s.name.toLowerCase();
    if (n.contains('émission') ||
        n.contains('emission') ||
        n.contains('podcast')) {
      return s.id;
    }
  }
  return ChatLiveSalon.fallbackSalonId;
}

enum TribuneSalonAccess { open, adherentsOnly }

/// Le staff (admin, CM, Team DVCR) garde l’accès pour modérer.
TribuneSalonAccess tribuneSalonAccess(
  TribuneSalon salon, {
  required bool isAdherent,
  required bool isStaff,
}) {
  if (!salon.adherentsOnly || isAdherent || isStaff) {
    return TribuneSalonAccess.open;
  }
  return TribuneSalonAccess.adherentsOnly;
}

/// Dernier message d’un salon, tel qu’affiché sur sa carte.
class TribuneSalonSummary {
  final TribuneSalon salon;
  final String? lastAuthor;
  final String? lastText;
  final String? lastUid;
  final DateTime? lastAt;

  const TribuneSalonSummary({
    required this.salon,
    this.lastAuthor,
    this.lastText,
    this.lastUid,
    this.lastAt,
  });
}

/// Pastille « nouveau » : un message d’un autre membre après ma dernière
/// visite ; jamais vu → seulement si le message a moins de 48 h.
bool tribuneHasUnread(
  TribuneSalonSummary s, {
  required String myUid,
  DateTime? seenAt,
  required DateTime now,
}) {
  final at = s.lastAt;
  if (at == null || s.lastUid == myUid) return false;
  if (seenAt == null) return now.difference(at) < const Duration(hours: 48);
  return at.isAfter(seenAt);
}

// ── Messages ────────────────────────────────────────────────────────────────

/// `Prénom N.` comme dans le salon.
String tribuneAuthorName(Map<String, dynamic> msg) {
  final first = (msg['firstName'] ?? '').toString().trim();
  final last = (msg['lastName'] ?? '').toString().trim();
  if (first.isNotEmpty) {
    return last.isEmpty ? first : '$first ${last[0].toUpperCase()}.';
  }
  final display = (msg['displayName'] ?? '').toString().trim();
  return display.isEmpty ? 'Membre' : display;
}

/// Messages lisibles (ni supprimés, ni vides).
bool tribuneIsVisibleMessage(Map<String, dynamic> msg) =>
    msg['isDeleted'] != true &&
    (msg['text'] ?? '').toString().trim().isNotEmpty;

class TribuneTickerMessage {
  final String author;
  final String text;
  final DateTime? at;
  final bool moderation;

  const TribuneTickerMessage({
    required this.author,
    required this.text,
    this.at,
    this.moderation = false,
  });
}

// ── Sondage du moment (sondage émission existant) ──────────────────────────

class TribunePollOption {
  final String id;
  final String label;
  final int votes;

  const TribunePollOption({
    required this.id,
    required this.label,
    required this.votes,
  });
}

class TribunePoll {
  final String title;
  final String subtitle;
  final List<TribunePollOption> options;
  final int total;
  final bool active;
  final bool revealResults;
  final String winnerLabel;
  final String sessionId;

  const TribunePoll({
    required this.title,
    required this.options,
    required this.total,
    required this.active,
    this.subtitle = '',
    this.revealResults = true,
    this.winnerLabel = '',
    this.sessionId = '',
  });

  /// Règle éditoriale existante : votes masqués tant que le sondage est
  /// ouvert, pourcentages à la clôture si l’admin a laissé « révéler ».
  bool get showsPercent => !active && revealResults && total > 0;

  int percentOf(TribunePollOption o) =>
      total <= 0 ? 0 : (o.votes * 100 / total).round();
}

/// La Tribune montre les % dès qu’il y a des votes, sauf si l’admin a coupé
/// le dépouillement. L’accueil, lui, attend la clôture du sondage.
bool tribunePollShowsPercent(TribunePoll poll) =>
    poll.revealResults && poll.total > 0;

/// `null` si aucun sondage émission visible (pas de doc, pas d’options, ou
/// clos sans résultats publiables).
TribunePoll? tribunePollFrom(Map<String, dynamic>? emission) {
  if (emission == null || !EmissionPollService.hasVisiblePoll(emission)) {
    return null;
  }
  final active = EmissionPollService.isPollActive(emission);
  final reveal = EmissionPollService.shouldRevealResults(emission);
  if (!active && !reveal) return null;
  final counts = EmissionPollService.optionCounts(emission);
  final options = <TribunePollOption>[];
  for (final o in EmissionPollService.optionMaps(emission)) {
    final id = (o['id'] as String? ?? '').trim();
    if (id.isEmpty) continue;
    final label = (o['label'] as String? ?? '').trim();
    options.add(TribunePollOption(
      id: id,
      label: label.isEmpty ? 'Option ${options.length + 1}' : label,
      votes: counts[id] ?? 0,
    ));
  }
  if (options.isEmpty) return null;
  final title = (emission['pollTitle'] as String? ?? '').trim();
  return TribunePoll(
    title: title.isEmpty ? 'Sondage en cours' : title,
    subtitle: (emission['pollSubtitle'] as String? ?? '').trim(),
    options: options,
    total: EmissionPollService.totalVotes(emission),
    active: active,
    revealResults: reveal,
    winnerLabel: (emission['pollWinnerLabel'] as String? ?? '').trim(),
    sessionId: (emission['pollSessionId'] as String? ?? '').trim(),
  );
}

// ── Top supporters ──────────────────────────────────────────────────────────

class TribuneSupporter {
  final String uid;
  final String name;
  final int xp;
  final bool isAdherent;

  const TribuneSupporter({
    required this.uid,
    required this.name,
    required this.xp,
    this.isAdherent = false,
  });
}

/// Staff / rédaction : hors classement. L’adhérent reste un supporter.
bool tribuneIsStaffRole(UserRole role) {
  switch (role) {
    case UserRole.admin:
    case UserRole.teamDvcr:
    case UserRole.editor:
    case UserRole.communityManager:
    case UserRole.commentateur:
    case UserRole.statisticien:
      return true;
    case UserRole.supporter:
    case UserRole.donateur:
    case UserRole.partenaire:
      return false;
  }
}

const _tribuneExtraStaffTokens = {
  'cm',
  'editeur',
  'moderateur',
  'moderator',
  'modo',
};

String _tribuneRoleToken(String raw) => raw
    .toLowerCase()
    .trim()
    .replaceAll('é', 'e')
    .replaceAll('è', 'e')
    .replaceAll('ê', 'e');

/// Rôle porté par le message (`role` / `roles`), pas une lecture du profil.
bool tribuneMessageIsStaff(Map<String, dynamic> msg) {
  if (parseUserRolesFromDoc(msg).any(tribuneIsStaffRole)) return true;
  final tokens = <String>[
    if (msg['role'] != null) msg['role'].toString(),
    if (msg['roles'] is List)
      for (final r in msg['roles'] as List) r.toString(),
  ];
  for (final raw in tokens) {
    if (_tribuneExtraStaffTokens.contains(_tribuneRoleToken(raw))) return true;
  }
  return false;
}

/// Classement XP des membres vus dans les derniers messages : chaque message
/// porte l’XP de son auteur à l’envoi, on garde la plus haute par membre.
/// Staff (admin, bénévole, éditeur, CM, commentateur, statisticien) exclu.
/// Les profils `users` ne sont pas lisibles par les supporters.
List<TribuneSupporter> tribuneTopSupporters(
  Iterable<Map<String, dynamic>> messages, {
  int max = 5,
}) {
  final listIn = messages.toList();
  final staffUids = <String>{
    for (final m in listIn)
      if (tribuneMessageIsStaff(m)) (m['uid'] ?? '').toString(),
  }..remove('');
  final best = <String, TribuneSupporter>{};
  for (final m in listIn) {
    if (m['isModerationNotice'] == true || m['isDeleted'] == true) continue;
    final uid = (m['uid'] ?? '').toString();
    final xp = (m['xp'] as num?)?.toInt() ?? 0;
    if (uid.isEmpty || xp <= 0 || staffUids.contains(uid)) continue;
    final prev = best[uid];
    if (prev != null && prev.xp >= xp) continue;
    best[uid] = TribuneSupporter(
      uid: uid,
      name: tribuneAuthorName(m),
      xp: xp,
      isAdherent: m['isAdherentActive'] == true,
    );
  }
  final list = best.values.toList()
    ..sort((a, b) {
      final byXp = b.xp.compareTo(a.xp);
      return byXp != 0 ? byXp : a.name.compareTo(b.name);
    });
  return list.take(max).toList();
}

// ── Libellés ────────────────────────────────────────────────────────────────

const _weekdayShort = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

/// `14:32` aujourd’hui, `Hier`, `sam.` dans la semaine, sinon `03/12`.
String tribuneTimeLabel(DateTime at, DateTime now) {
  final a = parisWallClock(at);
  final n = parisWallClock(now);
  final day = DateTime(a.year, a.month, a.day);
  final today = DateTime(n.year, n.month, n.day);
  final days = today.difference(day).inDays;
  String two(int v) => v.toString().padLeft(2, '0');
  if (days <= 0) return '${two(a.hour)}:${two(a.minute)}';
  if (days == 1) return 'Hier';
  if (days < 7) return _weekdayShort[a.weekday - 1];
  return '${two(a.day)}/${two(a.month)}';
}

/// Présence réelle uniquement (spectateurs du direct émission).
/// Sinon l’activité du fil : heure du dernier message, ou nombre.
String tribuneActivityLabel({
  required int viewers,
  DateTime? lastMessageAt,
  int messageCount = 0,
  required DateTime now,
}) {
  if (viewers > 0) {
    return viewers == 1 ? '1 connecté' : '$viewers connectés';
  }
  if (lastMessageAt != null) return tribuneAgoLabel(lastMessageAt, now);
  if (messageCount > 0) {
    return messageCount == 1 ? '1 message' : '$messageCount messages';
  }
  return 'Aucun message récent';
}

/// `à l’instant`, `il y a 4 min`, `il y a 2 h`.
String tribuneAgoLabel(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'à l’instant';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  if (d.inHours < 24) return 'il y a ${d.inHours} h';
  return tribuneTimeLabel(at, now);
}
