import 'package:flutter/material.dart';

import '../../../../services/fff_sync_service.dart';
import '../../../../services/live_state_service.dart';
import '../../data/firestore_prono_repository.dart';
import '../../domain/prono_lock.dart';
import '../theme/prono_theme.dart';
import '../theme/prono_tokens.dart';
import '../../domain/models/prono_match_list_item.dart';
import '../shell/prono_v2_chrome.dart';
import '../widgets/prono_date_header.dart';
import '../widgets/prono_ui.dart';
import 'prono_match_list_tile.dart';

/// Calendrier des pronos — langage RÉGLURE : aucune carte, des filets.
class PronoMatchesFeedPage extends StatelessWidget {
  static const _pageAccent = PronoPageAccent.matchs;

  final String uid;
  final FirestorePronoRepository repo;

  const PronoMatchesFeedPage({
    super.key,
    required this.uid,
    required this.repo,
  });

  static const _physics = AlwaysScrollableScrollPhysics(
    parent: BouncingScrollPhysics(),
  );

  @override
  Widget build(BuildContext context) {
    final bottomInset = PronoTokens.bottomContentInset(context);

    // RefreshIndicator toujours là : waiting → data ne doit pas remplacer
    // un CustomScrollView nu par un autre parent (ça détruisait le hero).
    return StreamBuilder<LiveHubState>(
      stream: LiveStateService.watch(),
      initialData: LiveStateService.latest,
      builder: (context, hubSnap) {
        final hub = hubSnap.data ?? LiveHubState.empty;
        return RefreshIndicator(
          color: _pageAccent.color,
          displacement: 72,
          onRefresh: () => FffSyncService.instance.refreshOnCalendarOpen(
            forceMatches: true,
          ),
          child: StreamBuilder<List<PronoMatchListItem>>(
            stream: repo.watchUpcomingMatches(),
            builder: (context, snap) {
              return CustomScrollView(
                key: const PageStorageKey<String>('prono-matches-feed'),
                physics: _physics,
                clipBehavior: Clip.hardEdge,
                slivers: _bodySlivers(snap, bottomInset, hub),
              );
            },
          ),
        );
      },
    );
  }

  List<Widget> _bodySlivers(
    AsyncSnapshot<List<PronoMatchListItem>> snap,
    double bottomInset,
    LiveHubState hub,
  ) {
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(0, 14, 0, bottomInset),
          sliver: const SliverToBoxAdapter(
            child: PronoLoadingTape(rows: 6),
          ),
        ),
      ];
    }
    if (snap.hasError) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: PronoErrorState(
            title: 'Calendrier indisponible',
            body:
                'Impossible de charger les matchs. Réessaie dans un instant.',
            pageAccent: _pageAccent,
          ),
        ),
      ];
    }
    final rows = snap.data ?? const <PronoMatchListItem>[];
    if (rows.isEmpty) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: PronoEmptyState(
            icon: Icons.event_busy_rounded,
            title: 'Aucun match à venir',
            body: 'Dès qu’un match est au calendrier, tu le verras ici.',
            pageAccent: _pageAccent,
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(0, 0, 0, bottomInset),
        sliver: SliverList(
          delegate: SliverChildListDelegate(
            _groupedMatchChildren(rows, uid, hub),
          ),
        ),
      ),
    ];
  }

  static List<Widget> _groupedMatchChildren(
    List<PronoMatchListItem> rows,
    String uid,
    LiveHubState hub,
  ) {
    final play = <PronoMatchListItem>[];
    final done = <PronoMatchListItem>[];
    for (final m in rows) {
      if (isMatchPronoSettled(
        status: m.status,
        score1: m.score1,
        score2: m.score2,
      )) {
        done.add(m);
      } else {
        play.add(m);
      }
    }
    done.sort((a, b) => b.date.compareTo(a.date));
    final out = <Widget>[
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: PronoV2SectionTitle(title: 'À jouer'),
      ),
    ];
    if (play.isEmpty) {
      out.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Text(
            'Rien à pronostiquer pour l’instant.',
            style: PronoV2Type.meta,
          ),
        ),
      );
    } else {
      out.addAll(_byDay(play, uid, hub));
    }
    if (done.isNotEmpty) {
      out.add(
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: PronoV2SectionTitle(title: 'Joués'),
        ),
      );
      out.addAll(_byDay(done, uid, hub));
    }
    return out;
  }

  static List<Widget> _byDay(
    List<PronoMatchListItem> rows,
    String uid,
    LiveHubState hub,
  ) {
    final groups = <String, List<PronoMatchListItem>>{};
    final order = <String>[];
    for (final m in rows) {
      final key =
          '${m.date.year}-${m.date.month.toString().padLeft(2, '0')}-${m.date.day.toString().padLeft(2, '0')}';
      if (!groups.containsKey(key)) {
        order.add(key);
        groups[key] = <PronoMatchListItem>[];
      }
      groups[key]!.add(m);
    }
    final out = <Widget>[];
    for (final key in order) {
      final list = groups[key]!;
      out.add(PronoDateHeader(date: list.first.date));
      for (final m in list) {
        out.add(PronoMatchListTile(
          match: m,
          uid: uid,
          liveClosed: isMatchPronoClosedByLive(
            status: m.status,
            matchId: m.id,
            hubLive: hub.isMatchLive,
            hubMatchId: hub.liveMatchId,
          ),
        ));
      }
    }
    return out;
  }
}
