import 'package:flutter/material.dart';

import '../../../features/home/domain/home_affiche.dart';
import '../../../features/home/domain/home_calendar_event.dart';
import '../../../models/match_model.dart';
import '../../../services/dvcr_share_service.dart';
import '../../../services/live_state_service.dart';
import '../../../utils/match_calendar_filter.dart';
import '../../../utils/match_competition.dart';
import '../../../widgets/dvcr_match_card.dart' show dvcrWeekMarkerColor;
import '../../../widgets/youtube_logo.dart';
import '../calendar_helpers.dart' show matchVenueLine, sedanFanResultStamp;
import '../theme/calendar_theme.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_logic.dart';
import 'calendar_v2_style.dart';

/// Carte de la liste (match à venir, résultat ou événement).
class CalendarV2EntryCard extends StatelessWidget {
  final CalendarEntry entry;
  final DateTime now;
  final List<CalendarCategory> categories;
  final CalendarV2Hooks hooks;
  final String? favoriteTeam;

  /// Direct lancé (`live/current`) : DIRECT à la place de l’heure.
  final LiveHubState liveHub;

  const CalendarV2EntryCard({
    super.key,
    required this.entry,
    required this.now,
    required this.categories,
    required this.hooks,
    this.favoriteTeam,
    this.liveHub = LiveHubState.empty,
  });

  @override
  Widget build(BuildContext context) {
    final m = entry.match;
    if (m == null) {
      return _EventCard(
        event: entry.event!,
        now: now,
        categories: categories,
        hooks: hooks,
      );
    }
    return _MatchCard(
      match: m,
      category: entry.category,
      now: now,
      categories: categories,
      hooks: hooks,
      favoriteTeam: favoriteTeam,
      upcoming: entry.isUpcoming(now),
      liveHub: liveHub,
    );
  }
}

class _CardShell extends StatelessWidget {
  /// Bande basse (+ filet gauche) : ton semainier (vert / rouge / bleu coupe).
  final Color accent;
  final bool live;
  /// Match de l’équipe suivie : papier légèrement teinté + filet coloré.
  final bool emphasized;
  final VoidCallback? onTap;
  final Widget child;

  const _CardShell({
    required this.accent,
    required this.child,
    this.live = false,
    this.emphasized = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color edge = live
        ? CalendarV2Palette.live.withValues(alpha: 0.45)
        : emphasized
            ? accent.withValues(alpha: 0.28)
            : CalendarTheme.hairline;
    final Color rail = live ? CalendarV2Palette.live : accent;
    final Color band = live ? CalendarV2Palette.live : accent;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CalendarTheme.gutter,
        0,
        CalendarTheme.gutter,
        12,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(CalendarTheme.paperRadius),
          splashColor: accent.withValues(alpha: 0.06),
          highlightColor: accent.withValues(alpha: 0.04),
          child: Ink(
            decoration: CalendarTheme.fixturePaper(
              edge: edge,
              sedan: emphasized,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CalendarTheme.paperRadius),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (emphasized)
                      Container(width: 3.5, color: rail),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              emphasized ? 13 : 16,
                              14,
                              16,
                              12,
                            ),
                            child: child,
                          ),
                          Container(
                            height: 4,
                            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                            decoration: BoxDecoration(
                              color: band,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardKicker extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final String trailing;
  /// Pastille CSSA (uniquement match Sedan / équipe suivie CSSA).
  final bool emphasized;

  const _CardKicker({
    required this.icon,
    required this.label,
    required this.color,
    required this.trailing,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (emphasized) ...[
          const _CssaChip(),
          const SizedBox(width: 8),
        ] else ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CalendarV2Type.kicker.copyWith(
              color: CalendarTheme.ink,
              letterSpacing: 1.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(trailing, style: CalendarV2Type.kicker),
      ],
    );
  }
}

/// Pastille CSSA discrète — même grammaire que le calendrier V1.
class _CssaChip extends StatelessWidget {
  const _CssaChip();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CalendarTheme.clubRule(width: 12, height: 2),
        const SizedBox(width: 6),
        Text(
          'CSSA',
          style: CalendarV2Type.kicker.copyWith(
            color: CalendarTheme.green,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Heure (ou DIRECT) + petit libellé du jour au-dessus.
class _TimeBlock extends StatelessWidget {
  final String kicker;
  final String value;
  final bool live;

  const _TimeBlock({
    required this.kicker,
    required this.value,
    this.live = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kicker,
          style: CalendarV2Type.kicker.copyWith(
            color: live ? CalendarV2Palette.live : CalendarTheme.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          style: CalendarV2Type.bigClock.copyWith(
            color: live ? CalendarV2Palette.live : CalendarTheme.ink,
          ),
        ),
      ],
    );
  }
}

class _MatchCard extends StatelessWidget {
  final MatchModel match;
  final String category;
  final DateTime now;
  final List<CalendarCategory> categories;
  final CalendarV2Hooks hooks;
  final String? favoriteTeam;
  final bool upcoming;
  final LiveHubState liveHub;

  const _MatchCard({
    required this.match,
    required this.category,
    required this.now,
    required this.categories,
    required this.hooks,
    required this.favoriteTeam,
    required this.upcoming,
    required this.liveHub,
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    final live = homeMatchBroadcastLive(m, liveHub);
    final today = parisDay(now);
    final day = parisDay(m.date);
    final marker = homeWeekMarkerTone(m, favoriteTeam: favoriteTeam);
    final accent = dvcrWeekMarkerColor(marker);
    final opp = calendarOpponent(m, favoriteTeam: favoriteTeam);
    final venue = matchVenueLine(m);

    final Widget left;
    if (upcoming) {
      left = _TimeBlock(
        kicker: live ? 'EN CE MOMENT' : calendarCardDayKicker(day, today),
        value: live ? 'DIRECT' : calendarClock(m.date),
        live: live,
      );
    } else {
      left = _ResultBlock(match: m);
    }

    final emphasized = marker == HomeWeekMarkerTone.favorite;
    // Pastille « CSSA » seulement si c’est bien Sedan (pas une autre favori).
    final cssaChip =
        emphasized && MatchCalendarFilter.involvesSedan(m);
    final rules = calendarMatchActions(m, now: now, hub: liveHub);
    final shareUrl = calendarLiveShareUrl(m, hub: liveHub);
    final actions = <Widget>[
      if (rules.reminder)
        if (hooks.reminder?.call(context, m) case final w?) w,
      if (shareUrl != null)
        CalendarCardAction(
          icon: Icons.ios_share_rounded,
          label: 'Partager',
          onTap: () => DvcrShare.share(
            calendarLiveShareText(m, shareUrl),
            context: context,
          ),
        ),
      if (rules.pronoEligible)
        if (hooks.prono?.call(context, m, rules.pronoCanStart) case final w?) w,
      if (rules.compo)
        if (hooks.compo?.call(context, m) case final w?) w,
      if (!upcoming && !_hasReplay(m))
        if (hooks.adminReplay?.call(context, m) case final w?) w,
    ];
    final watch = _watchAction(context, m, live: live);

    return _CardShell(
      accent: accent,
      live: live,
      emphasized: emphasized,
      onTap: () => hooks.openMatch(context, m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardKicker(
            icon: calendarCategoryIcon(category),
            label: MatchCompetition.displayLabel(m.competition).toUpperCase(),
            color: accent,
            trailing: calendarShortDate(day, today: today),
            emphasized: cssaChip,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              left,
              const SizedBox(width: 12),
              Expanded(child: _OpponentBlock(opp: opp, match: m, hooks: hooks)),
            ],
          ),
          if (venue != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 13,
                  color: CalendarTheme.textSoft,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    venue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CalendarV2Type.kicker.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (actions.isNotEmpty || watch != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ),
                if (watch != null) watch,
              ],
            ),
          ],
        ],
      ),
    );
  }

  static bool _hasReplay(MatchModel m) =>
      (m.replayVideoId ?? '').trim().isNotEmpty;

  Widget? _watchAction(BuildContext context, MatchModel m,
      {required bool live}) {
    final link = (m.youtubeUrl ?? '').trim();
    if (upcoming) {
      if (link.isEmpty) return null;
      return CalendarYoutubeAction(
        label: live ? 'REGARDER' : 'LIEN DU DIRECT',
        onTap: () => hooks.openUrl(context, link),
      );
    }
    if (_hasReplay(m) || link.isNotEmpty) {
      return CalendarYoutubeAction(
        label: 'REPLAY',
        onTap: () => hooks.openReplay(context, m),
      );
    }
    return null;
  }
}

class _ResultBlock extends StatelessWidget {
  final MatchModel match;

  const _ResultBlock({required this.match});

  @override
  Widget build(BuildContext context) {
    final score = calendarScoreLabel(match);
    final stamp = sedanFanResultStamp(match);
    final stampColor = switch (stamp) {
      'Victoire' => CalendarTheme.accent,
      'Défaite' => CalendarV2Palette.live,
      _ => CalendarTheme.textMuted,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('RÉSULTAT', style: CalendarV2Type.kicker),
        const SizedBox(height: 4),
        Text(
          score ?? 'Score à venir',
          maxLines: 1,
          style: score == null
              ? CalendarV2Type.action.copyWith(
                  fontSize: 18,
                  color: CalendarTheme.textMuted,
                )
              : CalendarV2Type.bigClock,
        ),
        if (stamp != null) ...[
          const SizedBox(height: 4),
          Text(
            stamp.toUpperCase(),
            style: CalendarV2Type.kicker.copyWith(color: stampColor),
          ),
        ],
      ],
    );
  }
}

class _OpponentBlock extends StatelessWidget {
  final ({String name, String? logo, bool? home}) opp;
  final MatchModel match;
  final CalendarV2Hooks hooks;

  const _OpponentBlock({
    required this.opp,
    required this.match,
    required this.hooks,
  });

  @override
  Widget build(BuildContext context) {
    final home = opp.home;
    if (home == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Text(
              opp.name.toUpperCase(),
              maxLines: 2,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: CalendarV2Type.opponent.copyWith(fontSize: 17),
            ),
          ),
          const SizedBox(width: 10),
          hooks.crest(context, match.logo1, match.team1, 26),
          const SizedBox(width: 4),
          hooks.crest(context, match.logo2, match.team2, 26),
        ],
      );
    }
    // Domicile / extérieur : les deux écussons (Sedan + adversaire), pas
    // seulement le blason adverse.
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                home ? 'VS · DOMICILE' : 'À · EXTÉRIEUR',
                style: CalendarV2Type.kicker.copyWith(fontSize: 9),
              ),
              const SizedBox(height: 3),
              Text(
                opp.name.toUpperCase(),
                maxLines: 2,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: CalendarV2Type.opponent,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        hooks.crest(context, match.logo1, match.team1, 34),
        const SizedBox(width: 4),
        hooks.crest(context, match.logo2, match.team2, 34),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  final CalendarEvent event;
  final DateTime now;
  final List<CalendarCategory> categories;
  final CalendarV2Hooks hooks;

  const _EventCard({
    required this.event,
    required this.now,
    required this.categories,
    required this.hooks,
  });

  @override
  Widget build(BuildContext context) {
    final e = event;
    final live = e.hasLiveLink && e.isOnAirAt(now);
    final past = now.isAfter(e.liveUntil);
    final today = parisDay(now);
    final day = parisDay(e.startsAt);
    final accent = calendarCategoryColor(e.category, categories);
    final yt = (e.youtubeUrl ?? '').trim();
    final external = (e.linkUrl ?? '').trim();
    final link = yt.isNotEmpty ? yt : external;
    final description = (e.description ?? '').trim();

    return _CardShell(
      accent: accent,
      live: live,
      onTap: link.isEmpty ? null : () => hooks.openUrl(context, link),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardKicker(
            icon: calendarCategoryIcon(e.category),
            label: calendarCategoryLabel(e.category, categories),
            color: accent,
            trailing: calendarShortDate(day, today: today),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _TimeBlock(
                kicker:
                    live ? 'EN CE MOMENT' : calendarCardDayKicker(day, today),
                value: live ? 'DIRECT' : calendarClock(e.startsAt),
                live: live,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  e.title.isEmpty ? 'Événement DVCR' : e.title.toUpperCase(),
                  maxLines: 3,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: CalendarV2Type.opponent.copyWith(fontSize: 20),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CalendarV2Type.kicker.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
                height: 1.35,
              ),
            ),
          ],
          if (link.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: CalendarYoutubeAction(
                label: live
                    ? 'REGARDER EN DIRECT'
                    : past
                        ? 'REVOIR'
                        : 'LIEN DU DIRECT',
                onTap: () => hooks.openUrl(context, link),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// « ▶ REPLAY » / « REGARDER » : logo YouTube + libellé condensé.
class CalendarYoutubeAction extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const CalendarYoutubeAction({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const YoutubeLogo(height: 14),
              const SizedBox(width: 7),
              Text(label, style: CalendarV2Type.action),
            ],
          ),
        ),
      ),
    );
  }
}

/// Petite action texte + icône (rappel, prono, staff).
class CalendarCardAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;

  const CalendarCardAction({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.color = CalendarTheme.ink,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: CalendarV2Type.action.copyWith(
                  fontSize: 14,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En-tête de groupe : AUJOURD'HUI, LUN 14 DÉC…
class CalendarV2DayHeader extends StatelessWidget {
  final String label;

  const CalendarV2DayHeader({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CalendarTheme.gutter + 2,
        16,
        CalendarTheme.gutter,
        10,
      ),
      child: Text(label, style: CalendarV2Type.dayHeader),
    );
  }
}
