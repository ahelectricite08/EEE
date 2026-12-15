import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/match_model.dart';
import '../../../../utils/match_competition.dart';
import '../../../../utils/open_prono_for_match.dart';
import '../../domain/models/prono_match_list_item.dart';
import '../../domain/prono_queue.dart';
import '../shell/prono_v2_chrome.dart';

/// Ligne de calendrier — réglure de journal : gouttière heure, affiche, prono.
class PronoMatchListTile extends StatelessWidget {
  final PronoMatchListItem match;
  final String uid;

  /// Direct déjà lancé (statut ou `live/current`) : plus de « Faire mon prono ».
  final bool liveClosed;

  const PronoMatchListTile({
    super.key,
    required this.match,
    required this.uid,
    this.liveClosed = false,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final locked = isMatchPronoLocked(match.date, now: now);
    final tooEarly = !isMatchPronoViewable(match.date, now: now);
    final canProno =
        isMatchPronoWindowOpen(match.date, now: now) && !liveClosed;
    final inPlay = isMatchPronoInPlay(
      match.date,
      status: match.status,
      score1: match.score1,
      score2: match.score2,
      now: now,
    );

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('predictions')
          .doc('${match.id}_$uid')
          .snapshots(),
      builder: (context, predSnap) {
        final hasPred = predSnap.hasData && predSnap.data!.exists;
        final data = predSnap.data?.data();
        final s1 = MatchModel.parseScoreField(data?['score1Pred']);
        final s2 = MatchModel.parseScoreField(data?['score2Pred']);
        final pts = (data?['points'] as num?)?.toInt();
        final playLabel = pronoCtaLabel(
          matchDate: match.date,
          hasPred: hasPred,
          status: match.status,
          score1: match.score1,
          score2: match.score2,
          now: now,
          compact: true,
        );

        final official = pronoOfficialScoreLabel(match.score1, match.score2);
        final phase = (liveClosed || inPlay)
            ? 'EN COURS'
            : (locked
                ? 'TERMINÉ'
                : (tooEarly
                    ? pronoOpensInLabel(match.date, now: now).toUpperCase()
                    : 'À JOUER'));
        final cta = canProno
            ? (hasPred ? 'Mon prono' : 'Faire mon prono')
            : (hasPred
                ? 'Mon prono'
                : (liveClosed ? 'Prono verrouillé' : playLabel));
        // Trop tôt : tap → toast « Prono dans X » (pas d’ouverture).
        final canOpen = !tooEarly && (canProno || hasPred);
        final canTap = canOpen || tooEarly;
        final posted = hasPred && s1 != null && s2 != null;
        final pronoLine = posted
            ? 'Ton prono ${pronoScorePair(s1, s2)}${pts == null ? '' : (pts > 0 ? ' · +$pts' : ' · 0 pt')}'
            : null;

        return PronoV2FixtureCard(
          competition: MatchCompetition.displayLabel(match.competition),
          dateLabel: DateFormat('EEE d MMM · HH:mm', 'fr_FR').format(match.date),
          team1: match.team1,
          team2: match.team2,
          logo1: match.logo1,
          logo2: match.logo2,
          phaseLabel: phase,
          scoreLabel: official,
          pronoLine: pronoLine,
          cta: cta,
          ctaEnabled: canTap,
          onTap: canTap
              ? () => openPronoForMatch(
                    context,
                    matchId: match.id,
                    competition: match.competition,
                    team1: match.team1,
                    team2: match.team2,
                    matchDate: match.date,
                    now: now,
                  )
              : null,
        );
      },
    );
  }
}
