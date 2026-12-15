/// Fiche match — onglets, score, raccourcis. Aucune donnée inventée.
library;

import '../../features/prono/domain/prono_lock.dart';
import '../../models/match_model.dart';
import '../../services/live_state_service.dart';
import '../../utils/match_competition.dart';
import '../calendar/v2/calendar_v2_logic.dart';
import 'matches_helpers.dart';

enum FichePhase { upcoming, live, done }

enum FicheTabId { resume, composition, stats, prochain }

/// Onglet STATS seulement si les stats sont publiées sur la fiche.
bool ficheHasStatsTab(MatchModel match) => match.showStatsOnCard;

List<FicheTabId> ficheTabsFor(MatchModel match) => [
      FicheTabId.resume,
      FicheTabId.composition,
      if (ficheHasStatsTab(match)) FicheTabId.stats,
      FicheTabId.prochain,
    ];

/// Ancien index fixe : 0 résumé, 1 composition, 2 prochain.
/// L’onglet STATS s’insère sans décaler ces trois entrées.
int ficheLegacyTabIndex(List<FicheTabId> tabs, int legacyInitial) {
  final id = switch (legacyInitial) {
    1 => FicheTabId.composition,
    2 => FicheTabId.prochain,
    _ => FicheTabId.resume,
  };
  final i = tabs.indexOf(id);
  return i < 0 ? 0 : i;
}

FichePhase fichePhase({
  required MatchStatus status,
  required DateTime kickoff,
  required DateTime now,
  bool liveLinked = false,
  bool liveEnded = false,
}) {
  if (liveLinked && liveEnded) return FichePhase.done;
  if (liveLinked || status == MatchStatus.live) return FichePhase.live;
  if (status == MatchStatus.finished) return FichePhase.done;
  return FichePhase.upcoming;
}

/// `17h30` — heure de Paris, comme le calendrier.
String ficheKickoffLabel(DateTime kickoff) {
  final p = parisWallClock(kickoff);
  return '${p.hour.toString().padLeft(2, '0')}h'
      '${p.minute.toString().padLeft(2, '0')}';
}

String ficheDateCaption(DateTime kickoff) =>
    longDateLabel(parisWallClock(kickoff));

/// Score affiché seulement s’il est dans les données. Jamais de 0–0 de repli.
/// Un match à venir ne montre pas un score, sauf publication anticipée ou direct lié.
String? ficheScoreLabel({
  required MatchStatus status,
  int? score1,
  int? score2,
  required bool earlyPublish,
  required DateTime kickoff,
  required DateTime now,
  bool liveLinked = false,
}) {
  if (score1 == null || score2 == null) return null;
  final upcoming = status == MatchStatus.upcoming && !liveLinked;
  if (upcoming && !earlyPublish && kickoff.isAfter(now)) return null;
  return '$score1 – $score2';
}

String? ficheScoreGapNote({required FichePhase phase, required String? score}) {
  if (phase == FichePhase.upcoming || score != null) return null;
  return 'Score non communiqué';
}

String ficheStatusChip({
  required FichePhase phase,
  required DateTime kickoff,
  required DateTime now,
  String minute = '',
  bool halftime = false,
}) {
  final clock = minute.trim();
  switch (phase) {
    case FichePhase.live:
      if (halftime) return clock.isEmpty ? 'MI-TEMPS' : clock;
      return clock.isEmpty ? 'EN DIRECT' : 'EN DIRECT · $clock';
    case FichePhase.done:
      return 'TERMINÉ';
    case FichePhase.upcoming:
      final diff = kickoff.difference(now);
      if (diff.inMinutes < 1) return 'COUP D’ENVOI';
      if (diff.inDays >= 1) return 'DANS ${diff.inDays}j';
      if (diff.inHours >= 1) return 'DANS ${diff.inHours}h';
      return 'DANS ${diff.inMinutes} min';
  }
}

String ficheStatusRow(FichePhase phase) => switch (phase) {
      FichePhase.live => 'EN DIRECT',
      FichePhase.done => 'TERMINÉ',
      FichePhase.upcoming => 'À VENIR',
    };

/// Raccourcis du résumé. Même éligibilité que les cartes calendrier :
/// prono hors R2, compo Sedan R1, rappel Sedan à venir.
/// Trop tôt (avant J-7) : le bloc reste visible avec countdown, non cliquable.
class FicheShortcuts {
  final bool rappel;
  final bool prono;
  final bool compo;

  /// `true` si on peut ouvrir le flux prono (jouer ou relire).
  final bool pronoEnabled;

  /// `true` si la fenêtre compo est ouverte (pas « bientôt »).
  final bool compoEnabled;

  /// « Faire mon prono » / « Voir mon prono » / « Prono dans X j ».
  final String pronoLabel;

  /// « Faire ma compo » / « Compo dans X j ».
  final String compoLabel;

  const FicheShortcuts({
    required this.rappel,
    required this.prono,
    required this.compo,
    required this.pronoEnabled,
    required this.compoEnabled,
    required this.pronoLabel,
    required this.compoLabel,
  });
}

FicheShortcuts ficheShortcuts(
  MatchModel match, {
  required DateTime now,
  bool pronoHubOpen = true,
  LiveHubState hub = LiveHubState.empty,
}) {
  final actions = calendarMatchActions(
    match,
    now: now,
    pronoOpen: pronoHubOpen,
    hub: hub,
  );
  final canStart = pronoHubOpen && actions.pronoCanStart;
  final tooEarly = pronoHubOpen &&
      actions.pronoEligible &&
      isMatchPronoTooEarly(match.date, now: now);
  final canReview = pronoHubOpen &&
      actions.pronoEligible &&
      !actions.pronoCanStart &&
      !tooEarly &&
      isMatchPronoViewable(match.date, now: now);
  final compoOpen = pronoHubOpen && actions.compoCanStart;
  final compoSoon = pronoHubOpen && actions.compoSoon;
  return FicheShortcuts(
    rappel: actions.reminder,
    prono: canStart || canReview || tooEarly,
    compo: compoOpen || compoSoon,
    pronoEnabled: canStart || canReview,
    compoEnabled: compoOpen,
    pronoLabel: canStart
        ? 'Faire mon prono'
        : tooEarly
            ? pronoOpensInLabel(match.date, now: now)
            : 'Voir mon prono',
    compoLabel: compoOpen
        ? 'Faire ma compo'
        : (compoSoon
            ? compoOpensInLabel(match.date, now: now)
            : 'Faire ma compo'),
  );
}

bool ficheHasWatchLink(MatchModel match) =>
    (match.youtubeUrl ?? '').trim().isNotEmpty;

String? ficheWatchUrl(MatchModel match) {
  final url = (match.youtubeUrl ?? '').trim();
  return url.isEmpty ? null : url;
}

bool ficheHasFaceAFace(MatchModel match) {
  bool filled(String? value) => (value ?? '').trim().isNotEmpty;
  if (!MatchCompetition.isRegularSeason(match.competition)) return false;
  return filled(match.form1) ||
      filled(match.form2) ||
      filled(match.rank1) ||
      filled(match.rank2) ||
      filled(match.wdl1) ||
      filled(match.wdl2);
}
