import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../features/home/presentation/screens/home_videos_page.dart';
import '../../../models/match_model.dart';
import '../../../navigation/prono_championship_rollout.dart';
import '../../../services/favorites_service.dart';
import '../../../services/fff_sync_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/user_service.dart';
import '../../../utils/match_calendar_filter.dart';
import '../../../utils/match_competition.dart';
import '../../../services/lineup_prediction_service.dart';
import '../../../utils/open_compo_for_match.dart';
import '../../../utils/open_prono_for_match.dart';
import '../../../utils/youtube_parser.dart';
import '../../../widgets/dvcr_network_image.dart';
import '../../../widgets/dvcr_toast.dart';
import '../../in_app_web_screen.dart';
import '../../match_detail_screen.dart';
import '../../matches/matches_division_bar.dart';
import '../../matches/matches_effectif_tab.dart';
import '../../matches/matches_ranking_tab.dart';
import '../../matches/matches_recap_tab.dart';
import '../theme/calendar_theme.dart';
import '../theme/calendar_type.dart';
import 'calendar_v2_cards.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_logic.dart';

/// Branchements prod : fiche match, YouTube, rappels (favori + notif locale),
/// pronos, classement FFF et récap existants.
CalendarV2Hooks firebaseCalendarV2Hooks() {
  unawaited(_StaffFlag.load());
  return CalendarV2Hooks(
    openMatch: (context, m) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MatchDetailScreen(match: m)),
    ),
    openReplay: _openReplay,
    openUrl: (context, url) => unawaited(_openCalendarLink(context, url)),
    crest: _networkCrest,
    reminder: (context, m) => CalendarReminderAction(match: m),
    prono: (context, m, canStart) =>
        CalendarPronoAction(match: m, canStart: canStart),
    compo: (context, m) {
      if (!PronoChampionshipRollout.isHubVisible) return null;
      final now = DateTime.now();
      final canStart =
          LineupPredictionService.showsCompoShortcut(m, now: now);
      final soon =
          LineupPredictionService.showsCompoComingSoon(m, now: now);
      if (!canStart && !soon) return null;
      return CalendarCardAction(
        icon: Icons.groups_rounded,
        label: canStart
            ? 'Faire ma compo'
            : compoOpensInLabel(m.date, now: now),
        color: canStart ? CalendarTheme.ink : CalendarTheme.textMuted,
        // Toujours passer par openCompoForMatch (toast si trop tôt).
        onTap: () => openCompoForMatch(context, m, now: now),
      );
    },
    adminReplay: (context, m) => _StaffFlag.isStaff.value &&
            MatchCalendarFilter.involvesSedan(m) &&
            !MatchCompetition.isReserveOrR2(m.competition, matchId: m.id)
        ? CalendarCardAction(
            icon: Icons.add_rounded,
            label: 'Ajouter replay',
            color: CalendarTheme.textMuted,
            onTap: () => _editReplay(context, m),
          )
        : null,
    classement: (context, r2) => MatchesRankingTab(
      initialDivision: r2 ? MatchesFffDivision.r2 : MatchesFffDivision.r1,
      showDivisionSwitcher: false,
    ),
    recap: (context, tab) => MatchesRecapTab(
      initialScope: calendarRecapScopeForTab(tab),
      lockScope: true,
    ),
    effectif: (context, tab) => MatchesEffectifTab(
      team: calendarEffectifTeamForTab(tab),
    ),
    onRefresh: () =>
        FffSyncService.instance.refreshOnCalendarOpen(forceMatches: true),
    teamDirectory: _currentR1Clubs,
  );
}

/// Uniquement le classement R1 live (`ranking`, source FFF classement_journees)
/// de la saison en cours. Pas la R2, pas les archives.
Future<List<CalendarTeamOption>> _currentR1Clubs() async {
  try {
    final snap = await FirebaseFirestore.instance.collection('ranking').get();
    final rows = [
      for (final doc in snap.docs)
        CalendarRankingRow(
          (doc.data()['team'] as String?) ?? '',
          season: doc.data()['season'] as String?,
          logo: doc.data()['logo'] as String?,
        ),
    ];
    final season = calendarRankingSeason(rows.map((r) => r.season));
    return calendarCurrentR1Clubs(rows, season: season);
  } catch (_) {
    return const [];
  }
}

abstract final class _StaffFlag {
  static final ValueNotifier<bool> isStaff = ValueNotifier(false);
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      isStaff.value = await UserService.canModerate();
    } catch (_) {
      _loaded = false;
    }
  }
}

Widget _networkCrest(
  BuildContext context,
  String? url,
  String team,
  double size,
) {
  final u = url?.trim();
  if (u == null || u.isEmpty) {
    return CalendarCrestFallback(team: team, size: size);
  }
  return SizedBox(
    width: size,
    height: size,
    child: DvcrNetworkImage(
      u,
      fit: BoxFit.contain,
      width: size,
      height: size,
      cacheWidth: dvcrCrestCacheWidth(context, size),
      errorBuilder: (_, __, ___) => CalendarCrestFallback(
        team: team,
        size: size,
      ),
    ),
  );
}

Future<void> _launchExternal(String url) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Effectifs / pages club → WebView in-app (comme billetterie).
Future<void> _openCalendarLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return;
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();
  final inAppClub = host.contains('cs-sedan.fr') &&
      (path.contains('effectifs') || path.contains('billetterie'));
  if (inAppClub && context.mounted) {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => InAppWebScreen(
          title: path.contains('billetterie') ? 'Billetterie' : 'Effectif',
          uri: uri,
        ),
      ),
    );
    return;
  }
  await _launchExternal(url);
}

void _openReplay(BuildContext context, MatchModel m) {
  var id = (m.replayVideoId ?? '').trim();
  if (id.isEmpty) {
    id = YoutubeParser.extractId(m.youtubeUrl ?? '')?.trim() ?? '';
  }
  if (id.isNotEmpty) {
    unawaited(openHomeVideosPage(context, videoId: id));
    return;
  }
  final link = (m.youtubeUrl ?? '').trim();
  if (link.isNotEmpty) unawaited(_launchExternal(link));
}

void _editReplay(BuildContext context, MatchModel match) {
  final controller = TextEditingController(text: match.replayVideoId ?? '');
  showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: CalendarTheme.surface,
        title: Text('Lien replay', style: CalendarType.title),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'URL ou ID YouTube'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Annuler', style: CalendarType.meta),
          ),
          TextButton(
            onPressed: () async {
              final id = YoutubeParser.extractId(controller.text.trim());
              if (id == null) {
                Navigator.pop(context);
                return;
              }
              await FirebaseFirestore.instance
                  .collection('matches')
                  .doc(match.id)
                  .update({'replayVideoId': id});
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Replay enregistré')),
                );
              }
            },
            child: Text(
              'Enregistrer',
              style: CalendarType.label.copyWith(color: CalendarTheme.accent),
            ),
          ),
        ],
      );
    },
  );
}

/// Cloche « Rappel » : même mécanique que l’Accueil (favori match +
/// notification locale avant le coup d’envoi). Écoute seulement tant que la
/// carte est à l’écran.
class CalendarReminderAction extends StatelessWidget {
  final MatchModel match;

  const CalendarReminderAction({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    if (!MatchCalendarFilter.involvesSedan(match) ||
        FirebaseAuth.instance.currentUser == null) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<bool>(
      stream: FavoritesService.watchIsFavorite(FavoriteType.match, match.id),
      builder: (context, snap) {
        final on = snap.data ?? false;
        return CalendarCardAction(
          icon: on
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          label: on ? 'Rappel activé' : 'Rappel',
          color: on ? CalendarTheme.ink : CalendarTheme.textMuted,
          onTap: () => _toggle(context, on),
        );
      },
    );
  }

  Future<void> _toggle(BuildContext context, bool on) async {
    final m = match;
    if (on) {
      await FavoritesService.toggle(
        type: FavoriteType.match,
        itemId: m.id,
        title: '${m.team1} vs ${m.team2}',
        subtitle: m.competition,
        routeHint: 'match',
      );
      await NotificationService.cancelMatchReminder(m.id);
      if (context.mounted) {
        showDvcrInfoToast(context, 'Rappel retiré.');
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final mode = MatchReminderMode.fromKey(
      prefs.getString('notif_match_remind_mode'),
    );
    await FavoritesService.toggle(
      type: FavoriteType.match,
      itemId: m.id,
      title: '${m.team1} vs ${m.team2}',
      subtitle: m.competition,
      routeHint: 'match',
      extra: {
        'team1': m.team1,
        'team2': m.team2,
        'date': m.date.toIso8601String(),
        'reminderMode': mode.key,
      },
    );
    await NotificationService.scheduleMatchReminder(
      matchId: m.id,
      team1: m.team1,
      team2: m.team2,
      matchDate: m.date,
      mode: mode,
    );
    if (context.mounted) {
      showDvcrSuccessToast(
        context,
        'Rappel programmé ${mode.label.toLowerCase()}.',
      );
    }
  }
}

/// « Mon prono : 2-1 » si déposé ; sinon « Faire mon prono » tant que le
/// coup d’envoi n’a pas verrouillé ([canStart]). Avant J-7 : « Prono dans X »
/// → toast papier au tap. Jamais en R2.
class CalendarPronoAction extends StatelessWidget {
  final MatchModel match;
  final bool canStart;

  const CalendarPronoAction({
    super.key,
    required this.match,
    required this.canStart,
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    if (!PronoChampionshipRollout.isHubVisible ||
        !MatchCompetition.isPronoEligible(
          m.competition,
          matchId: m.id,
          team1: m.team1,
          team2: m.team2,
        )) {
      return const SizedBox.shrink();
    }
    void open() => openPronoForMatch(
          context,
          matchId: m.id,
          competition: m.competition,
          team1: m.team1,
          team2: m.team2,
          matchDate: m.date,
        );
    final now = DateTime.now();
    final soon = isMatchPronoTooEarly(m.date, now: now);
    Widget soonOrEmpty() {
      if (!soon) return const SizedBox.shrink();
      return CalendarCardAction(
        icon: Icons.sports_soccer_rounded,
        label: pronoOpensInLabel(m.date, now: now),
        color: CalendarTheme.textMuted,
        onTap: open,
      );
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (canStart) {
        return CalendarCardAction(
          icon: Icons.sports_soccer_rounded,
          label: 'Faire mon prono',
          color: CalendarTheme.goldDeep,
          onTap: open,
        );
      }
      return soonOrEmpty();
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('predictions')
          .doc('${m.id}_$uid')
          .snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data();
        final p1 = MatchModel.parseScoreField(data?['score1Pred']);
        final p2 = MatchModel.parseScoreField(data?['score2Pred']);
        if (snap.data?.exists == true && p1 != null && p2 != null) {
          return CalendarCardAction(
            icon: Icons.sports_soccer_rounded,
            label: calendarPostedPronoLabel(p1, p2),
            color: CalendarTheme.goldDeep,
            onTap: open,
          );
        }
        if (canStart) {
          return CalendarCardAction(
            icon: Icons.sports_soccer_rounded,
            label: 'Faire mon prono',
            color: CalendarTheme.goldDeep,
            onTap: open,
          );
        }
        return soonOrEmpty();
      },
    );
  }
}
