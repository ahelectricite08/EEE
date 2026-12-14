import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/match_model.dart';
import '../../../../navigation/prono_championship_rollout.dart';
import '../../../../services/app_settings_service.dart';
import '../../../../services/live_state_service.dart';
import '../../../../services/prono_social_service.dart';
import '../../../../utils/match_competition.dart';
import '../../../../services/xp_service.dart';
import '../../../../utils/open_prono_for_match.dart';
import '../../../../widgets/donation_banner.dart';
import '../../data/firestore_prono_repository.dart';
import '../../domain/models/prono_match_list_item.dart';
import '../../domain/my_prono.dart';
import '../../domain/prono_queue.dart';
import 'prono_home_xi_panel.dart';
import '../theme/prono_theme.dart';
import '../theme/prono_tokens.dart';
import '../theme/prono_type.dart';
import '../widgets/prono_date_header.dart';
import '../shell/prono_v2_chrome.dart';
import '../widgets/prono_ui.dart';
import 'best_scorer_challenge_welcome.dart';

/// Accueil Pronos — saison, un prochain match, XI et buteur s’ils sont ouverts.
class PronoHomePage extends StatelessWidget {
  final String uid;
  final FirestorePronoRepository repo;
  final ValueListenable<GlobalLeaderboardView?> board;
  final VoidCallback onOpenMatches;

  const PronoHomePage({
    super.key,
    required this.uid,
    required this.repo,
    required this.board,
    required this.onOpenMatches,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = PronoTokens.bottomContentInset(context);

    return CustomScrollView(
      clipBehavior: Clip.hardEdge,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            PronoArenaTheme.gutter,
            8,
            PronoArenaTheme.gutter,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: ValueListenableBuilder<GlobalLeaderboardView?>(
              valueListenable: board,
              builder: (context, view, _) {
                return _SeasonBand(uid: uid, board: view);
              },
            ),
          ),
        ),
        // Slot admin `prono` — entre Ta saison et Prochain match.
        // Marge seulement si un encart est actif (sinon hauteur 0).
        const SliverToBoxAdapter(
          child: DonationBanner(
            slot: SoutenezDvcrBannerSlot.prono,
            margin: EdgeInsets.only(top: 16),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            PronoArenaTheme.gutter,
            0,
            PronoArenaTheme.gutter,
            bottomInset,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const SizedBox(height: 28),
              const PronoV2SectionTitle(title: 'Prochain match'),
              const SizedBox(height: 12),
              _NextScoreToPlay(
                uid: uid,
                repo: repo,
                onOpenMatches: onOpenMatches,
              ),
              const SizedBox(height: 8),
              PronoHomeXiPanel(uid: uid),
              const SizedBox(height: 8),
              BestScorerChallengeHomeChip(uid: uid),
            ]),
          ),
        ),
      ],
    );
  }
}

// ── Bandeau joueur ──────────────────────────────────────────────────────────

/// « Ta saison » — place + points + XP, en papier sous la photo.
class _SeasonBand extends StatelessWidget {
  final String uid;
  final GlobalLeaderboardView? board;

  const _SeasonBand({required this.uid, this.board});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: XpService.levelsDocStream(),
        builder: (context, cfgSnap) {
          final config = cfgSnap.data?.data();
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: PronoSocialService.userDocStream(uid),
            builder: (context, userSnap) {
              final xp = XpService.displayXp(userSnap.data?.data());
              final level = PronoSocialService.levelFromXp(xp, config: config);
              final levelLabel = PronoSocialService.levelLabelFromXp(
                xp,
                config: config,
              );
              final palierName = levelLabel.trim().isEmpty
                  ? 'Niveau $level'
                  : levelLabel.trim();
              final prog = PronoSocialService.progressInLevel(
                xp,
                config: config,
              );
              final toNext = PronoSocialService.xpToNextLevel(
                xp,
                config: config,
              );
              final xpLabel = toNext == null
                  ? 'Palier max · $palierName'
                  : 'Niv. $level · ${toNext.round()} XP vers le suivant';

              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: PronoSocialService.leaderboardEntryStream(uid),
                builder: (context, entrySnap) {
                  final me = board?.me;
                  final rank = board?.myRank;
                  final total = board?.totalCount ?? 0;
                  final d = entrySnap.data?.data() ?? const <String, dynamic>{};
                  final streakVal = (d['pronoStreak'] as num?)?.toInt() ?? 0;
                  final ptsVal =
                      me?.points ?? (d['points'] as num?)?.toInt() ?? 0;

                  final streakLabel = streakVal <= 0
                      ? 'Série à lancer'
                      : streakVal == 1
                          ? '1 match de série'
                          : '$streakVal matchs de série';
                  return PronoV2SeasonCard(
                    rankLabel: rank == null ? '—' : frenchRankLabel(rank),
                    rankCaption: rank == null
                        ? 'Pas encore classé'
                        : (total > 0 ? 'sur $total' : 'au classement'),
                    pointsLabel: '$ptsVal',
                    streakLabel: streakLabel,
                    xpLabel: '$palierName · $xpLabel',
                    xpProgress: prog,
                  );
                },
              );
            },
          );
        },
    );
  }
}

// ── Prochain score à poser ──────────────────────────────────────────────────

class _NextScoreToPlay extends StatelessWidget {
  final String uid;
  final FirestorePronoRepository repo;
  final VoidCallback onOpenMatches;

  const _NextScoreToPlay({
    required this.uid,
    required this.repo,
    required this.onOpenMatches,
  });

  @override
  Widget build(BuildContext context) {
    if (!PronoChampionshipRollout.isHubVisible) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<LiveHubState>(
      stream: LiveStateService.watch(),
      initialData: LiveStateService.latest,
      builder: (context, hubSnap) {
        final hub = hubSnap.data ?? LiveHubState.empty;
        bool closed(PronoMatchListItem m) => isMatchPronoClosedByLive(
              status: m.status,
              matchId: m.id,
              hubLive: hub.isMatchLive,
              hubMatchId: hub.liveMatchId,
            );
        return StreamBuilder<List<PronoMatchListItem>>(
      stream: repo.watchUpcomingMatches(),
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        if (!snap.hasData) {
          return const PronoLoadingTape(rows: 1, horizontalPadding: 0);
        }
        final rows = snap.data ?? const <PronoMatchListItem>[];
        PronoMatchListItem? playable;
        PronoMatchListItem? inPlay;
        PronoMatchListItem? upcoming;
        for (final m in rows) {
          if (closed(m)) {
            inPlay ??= m;
          } else if (isMatchPronoWindowOpen(m.date)) {
            playable ??= m;
          } else if (isMatchPronoInPlay(
            m.date,
            status: m.status,
            score1: m.score1,
            score2: m.score2,
          )) {
            inPlay ??= m;
          } else if (!isMatchPronoLocked(m.date)) {
            upcoming ??= m;
          }
        }
        final match = playable ?? inPlay ?? upcoming;
        if (match == null) {
          return Text(
            'Pas de match à pronostiquer pour l’instant.',
            style: PronoType.caption,
          );
        }
        final liveNow = closed(match);
        final open = isMatchPronoWindowOpen(match.date) && !liveNow;
        final live = liveNow ||
            isMatchPronoInPlay(
              match.date,
              status: match.status,
              score1: match.score1,
              score2: match.score2,
            );
        final when =
            '${PronoDateHeader.labelFor(match.date)} · '
            '${DateFormat('HH:mm', 'fr_FR').format(match.date)}';
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('predictions')
              .doc('${match.id}_$uid')
              .snapshots(),
          builder: (context, predSnap) {
            final data = predSnap.data?.data();
            final hasPred = predSnap.data?.exists == true;
            final p1 = MatchModel.parseScoreField(data?['score1Pred']);
            final p2 = MatchModel.parseScoreField(data?['score2Pred']);
            final shownPred = hasPred && p1 != null && p2 != null;
            final caption = open
                ? (shownPred
                    ? 'Tu peux encore modifier ton prono.'
                    : 'Pronostique le score de ce match.')
                : live
                    ? (shownPred
                        ? 'Match en cours — prono verrouillé.'
                        : 'Match en cours — tu n’as pas posé de score.')
                    : 'Les scores s’ouvrent 7 jours avant le coup d’envoi.';
            final cta = open
                ? (shownPred ? 'Modifier le score' : 'Pronostiquer le score')
                : live
                    ? 'Voir le match'
                    : 'Voir les matchs';
            final kicker = shownPred
                ? 'TON PRONO'
                : (live ? 'EN COURS' : 'À JOUER');
            final official = pronoOfficialScoreLabel(match.score1, match.score2);
            final ctaLabel = open
                ? (shownPred ? 'Mon prono' : 'Faire mon prono')
                : (shownPred ? 'Mon prono' : cta);
            return PronoV2FixtureCard(
              flush: true,
              competition: MatchCompetition.displayLabel(match.competition),
              dateLabel: when,
              team1: match.team1,
              team2: match.team2,
              logo1: match.logo1,
              logo2: match.logo2,
              phaseLabel: kicker,
              scoreLabel: official,
              pronoLine: shownPred
                  ? 'Ton prono ${pronoScorePair(p1, p2)}'
                  : caption,
              cta: ctaLabel,
              onTap: open || live
                  ? () => openPronoForMatch(
                        context,
                        matchId: match.id,
                        competition: match.competition,
                        team1: match.team1,
                        team2: match.team2,
                      )
                  : onOpenMatches,
            );
          },
        );
      },
    );
      },
    );
  }
}
