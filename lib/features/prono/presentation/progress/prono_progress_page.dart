import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../services/prono_social_service.dart';
import '../../data/firestore_prono_repository.dart';
import '../shell/prono_v2_chrome.dart';
import '../theme/prono_theme.dart';
import '../theme/prono_tokens.dart';
import '../widgets/prono_ui.dart';

/// Progression — la série, puis le classement. Rien d’autre en double.
class PronoProgressPage extends StatelessWidget {
  static const _pageAccent = PronoPageAccent.progression;

  final String uid;
  final FirestorePronoRepository repo;
  final ValueListenable<GlobalLeaderboardView?> board;
  final VoidCallback onOpenGlobalRanking;

  const PronoProgressPage({
    super.key,
    required this.uid,
    required this.repo,
    required this.board,
    required this.onOpenGlobalRanking,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = PronoTokens.bottomContentInset(context);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: repo.watchLeaderboardEntry(uid),
      builder: (context, lbSnap) {
        final hasError = lbSnap.hasError;
        final loading = !hasError &&
            lbSnap.connectionState == ConnectionState.waiting &&
            !lbSnap.hasData;
        final data = lbSnap.data?.data();
        final streak = (data?['pronoStreak'] as num?)?.toInt() ?? 0;
        final lineupPoints = (data?['lineupPoints'] as num?)?.toInt() ?? 0;
        final perfectXi = (data?['perfectXiCount'] as num?)?.toInt() ?? 0;

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.hardEdge,
          slivers: [
            if (hasError)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(0, 10, 0, bottomInset),
                sliver: const SliverToBoxAdapter(
                  child: PronoErrorState(
                    title: 'Saison indisponible',
                    body:
                        'Impossible de charger ta progression pour le moment. Réessaie dans un instant.',
                    pageAccent: _pageAccent,
                  ),
                ),
              )
            else if (loading)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset),
                sliver: const SliverToBoxAdapter(
                  child: PronoLoadingBlock(),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    PronoV2StreakCard(streak: streak),
                    const SizedBox(height: 12),
                    PronoV2CompoCard(
                      lineupPoints: lineupPoints,
                      perfectXi: perfectXi,
                    ),
                    const SizedBox(height: 28),
                    PronoV2SectionTitle(
                      title: 'Classement',
                      action: 'Tout voir',
                      onAction: onOpenGlobalRanking,
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<GlobalLeaderboardView?>(
                      valueListenable: board,
                      builder: (context, view, _) {
                        final rows = view?.rows ?? const [];
                        if (view == null) {
                          return Text(
                            'Le classement s’affiche dès le premier prono scoré.',
                            style: PronoV2Type.meta,
                          );
                        }
                        final preview = rows.take(5).toList();
                        final me = view.me;
                        final shown = preview.any((r) => r.uid == uid);
                        return PronoV2Standings(
                          rows: [
                            for (final r in preview)
                              PronoV2Standing(
                                rank: r.rank,
                                name: r.displayName,
                                points: '${r.points}',
                                me: r.uid == uid,
                              ),
                            if (!shown)
                              PronoV2Standing(
                                rank: me?.rank ?? 0,
                                name: (me?.displayName ?? '').trim().isEmpty
                                    ? 'Toi'
                                    : me!.displayName,
                                points: me == null
                                    ? 'Hors classement'
                                    : '${me.points}',
                                me: true,
                                unranked: me == null,
                              ),
                          ],
                        );
                      },
                    ),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }
}
