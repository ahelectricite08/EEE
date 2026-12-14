import '../../../utils/match_competition.dart';
import 'models/prono_match_list_item.dart';
import 'prono_lock.dart';

/// File Pronos (« À jouer », onglet Matchs) : équipe première uniquement.
///
/// Championnat R1 et coupes déjà éligibles, Sedan / CSSA. Jamais `matches_r2`,
/// jamais un autre club de la poule. Le score affiché ne sort que s’il existe.
bool isPronoQueueMatch(
  PronoMatchListItem item, {
  bool fromR2Collection = false,
}) {
  return MatchCompetition.isPronoEligible(
    item.competition,
    matchId: item.id,
    team1: item.team1,
    team2: item.team2,
    fromR2Collection: fromR2Collection,
  );
}

/// `null` si l’un des deux scores manque — on n’invente jamais un résultat.
String? pronoOfficialScoreLabel(int? home, int? away) {
  if (home == null || away == null) return null;
  return pronoScorePair(home, away);
}

/// Déduplique les affiches et ne garde que les matchs de l’équipe première.
List<PronoMatchListItem> filterPronoQueue(
  Iterable<PronoMatchListItem> items, {
  bool fromR2Collection = false,
}) {
  final winners = <String, PronoMatchListItem>{};
  for (final item in items) {
    if (!isPronoQueueMatch(item, fromR2Collection: fromR2Collection)) {
      continue;
    }
    final key = pronoFixtureDedupeKey(item);
    final existing = winners[key];
    if (existing == null || preferFffPronoMatch(item, existing)) {
      winners[key] = item;
    }
  }
  final out = winners.values.toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return out;
}
