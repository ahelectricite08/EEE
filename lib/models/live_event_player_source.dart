import '../utils/match_competition.dart';
import 'match_lineup.dart';
import 'match_stats_schema.dart';
import 'sedan_squad.dart';

/// Source des noms pour la saisie live (but / carton / remplacement).
///
/// Si une compo existe pour le côté choisi, on n’utilise **pas** l’effectif
/// complet Sedan — même pour un but de l’adversaire.
/// L’entraîneur nommé ([coachName]) reste sélectionnable (events + MOTM).
class LiveEventPlayerSource {
  final List<String> starters;
  final List<String> substitutes;

  /// Coach / entraîneur du côté (champ compo), sélectionnable.
  final String coachName;

  /// Compo officielle / probable déjà saisie pour ce côté.
  final bool fromLineup;

  /// Sedan sans XI : repli sur l’effectif club (R1 ou R2).
  final bool useSedanSquadFallback;

  /// Effectif club à ouvrir quand [useSedanSquadFallback] (R2 si match réserve).
  final SedanSquadTeam sedanTeam;

  /// Adversaire sans XI : saisie libre, pas l’effectif DVCR.
  final bool opponentWithoutLineup;

  const LiveEventPlayerSource({
    this.starters = const [],
    this.substitutes = const [],
    this.coachName = '',
    this.fromLineup = false,
    this.useSedanSquadFallback = false,
    this.sedanTeam = SedanSquadTeam.r1,
    this.opponentWithoutLineup = false,
  });

  /// Adversaire sans XI : champ texte, pas un produit « But adverse ».
  static const quietOpponentHint = 'Pas de compo — saisie libre';

  List<String> get names {
    final seen = <String>{};
    final out = <String>[];
    for (final n in [...starters, ...substitutes]) {
      final t = n.trim();
      if (t.isEmpty || !seen.add(t)) continue;
      out.add(t);
    }
    final c = coachName.trim();
    if (c.isNotEmpty && seen.add(c)) out.add(c);
    return out;
  }

  bool get hasCoach => coachName.trim().isNotEmpty;

  bool get hasLineupPlayers =>
      fromLineup && (starters.isNotEmpty || substitutes.isNotEmpty || hasCoach);

  static LiveEventPlayerSource fromLive({
    required Map<String, dynamic> live,
    required String selectedTeam,
  }) {
    final team1 = (live['team1'] ?? 'DOM').toString();
    final lineups = MatchLineups.fromDoc(live);
    final isHome = selectedTeam == team1;
    final side = isHome ? lineups.home : lineups.away;
    final starters = _playersOnPitch(side.starters, side.coach);
    final subs = _playersOnPitch(side.substitutes, side.coach);
    final coach = side.coach.trim();
    if (starters.isNotEmpty || subs.isNotEmpty || coach.isNotEmpty) {
      return LiveEventPlayerSource(
        starters: starters,
        substitutes: subs,
        coachName: coach,
        fromLineup: true,
      );
    }
    if (MatchStatsSchema.isSedanTeamLabel(selectedTeam)) {
      final matchId = (live['matchId'] ?? '').toString();
      final competition = (live['competition'] ?? '').toString();
      final r2 = MatchCompetition.isReserveOrR2(
        competition,
        matchId: matchId,
      );
      return LiveEventPlayerSource(
        useSedanSquadFallback: true,
        sedanTeam: r2 ? SedanSquadTeam.r2 : SedanSquadTeam.r1,
      );
    }
    return const LiveEventPlayerSource(opponentWithoutLineup: true);
  }

  static List<String> _playersOnPitch(List<String> raw, String coach) {
    final seen = <String>{};
    final out = <String>[];
    final coachName = coach.trim();
    for (final r in raw) {
      final n = r.trim();
      if (n.isEmpty || !seen.add(n)) continue;
      // Coach nommé : section dédiée, pas dans titulaires / banc.
      if (coachName.isNotEmpty && n.toLowerCase() == coachName.toLowerCase()) {
        continue;
      }
      if (MatchLineupSide.isStaffOrCoachLabel(n, coachName: coachName)) {
        continue;
      }
      out.add(n);
    }
    return out;
  }
}
