import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/utils/match_competition.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart'
    show DvcrClubCrest, dvcrWeekMarkerColor;
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'home_palette.dart';
import 'home_theme.dart';
import 'home_type.dart';

export 'home_match_sheet_widgets.dart';

/// Teinte par compétition — 3 max (R1 vert, R2 or, Coupe bleu).
Color homeCompetitionColor(HomeCompetitionTone tone) {
  switch (tone) {
    case HomeCompetitionTone.r1:
      return HomeTheme.green;
    case HomeCompetitionTone.r2:
      return homeGold;
    case HomeCompetitionTone.cup:
      return homeCupBlue;
    case HomeCompetitionTone.other:
      return HomeTheme.textMuted;
  }
}

/// Bâton semainier : favori vert, autres rouge, coupe bleu foncé.
Color homeWeekMarkerColor(HomeWeekMarkerTone tone) =>
    dvcrWeekMarkerColor(tone);

TextStyle _barlow(double size, {Color color = HomeTheme.ink, double h = 1}) =>
    GoogleFonts.barlowCondensed(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: h,
      letterSpacing: -0.4,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

// ── À l’affiche ─────────────────────────────────────────────────────────────

/// Carte unique en tête d’Accueil : DIRECT ou heure du coup d’envoi.
class HomeAfficheCard extends StatelessWidget {
  final HomeAfficheState state;
  final VoidCallback? onTap;

  /// Variante feuille « En direct » : sans tampon « À l’affiche ».
  final bool inSheet;
  final DateTime? now;

  /// Raccourcis du direct (stats, compo, audio) — voir [HomeLiveChip].
  final List<Widget> liveActions;

  /// Ligne « L’avant-match DVCR » (match à venir seulement — [homeAvantMatchFor]).
  final VoidCallback? onAvantMatchTap;

  /// Moitié droite de cette ligne : billetterie Sedan domicile R1 (discret).
  final VoidCallback? onBilletterieTap;

  /// Admin / CM : crayon discret (date / heure décalée, etc.).
  final VoidCallback? onEdit;

  const HomeAfficheCard({
    super.key,
    required this.state,
    this.onTap,
    this.inSheet = false,
    this.now,
    this.liveActions = const [],
    this.onAvantMatchTap,
    this.onBilletterieTap,
    this.onEdit,
  });

  Widget _tappable(Widget card) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: card,
        ),
      );

  Widget _eventCard(CalendarEvent event, CalendarCategory category) {
    final color = _categoryColor(category);
    final hours = _eventHours(event);
    return _tappable(
      Ink(
        decoration: HomeTheme.paper(
          radius: 18,
          edge: HomeTheme.red.withValues(alpha: 0.32),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (!inSheet) ...[
                    const _AfficheStamp(),
                    const SizedBox(width: 10),
                  ],
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      category.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.kicker.copyWith(
                        color: HomeTheme.ink,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    homeAfficheDateLabel(event.startsAt),
                    style: HomeType.kicker.copyWith(letterSpacing: 1.1),
                  ),
                  if (onEdit != null && !inSheet) _AfficheEditButton(onEdit: onEdit!),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'EN CE MOMENT',
                style: HomeType.kicker.copyWith(
                  color: HomeTheme.ink,
                  fontSize: 9.5,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  const _LiveDot(),
                  const SizedBox(width: 8),
                  Text(
                    'DIRECT',
                    style: _barlow(48, color: HomeTheme.red, h: 0.95),
                  ),
                  const Spacer(),
                  Text(hours, style: _barlow(22, color: HomeTheme.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                event.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: HomeTheme.text,
                  height: 1.25,
                ),
              ),
              if (state.canWatch) ...[
                const SizedBox(height: 12),
                const _BroadcasterLine(),
              ],
              const SizedBox(height: 12),
              Container(
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = state.event;
    if (event != null) {
      return _eventCard(
        event,
        state.eventCategory ?? CalendarCategory.fallback(event.category),
      );
    }
    final match = state.match;
    if (match == null) return const SizedBox.shrink();
    final live = state.isLive;
    final tone = homeCompetitionTone(match);
    final unknownCompetition = live && match.competition.trim().isEmpty;
    final toneColor = unknownCompetition
        ? HomeTheme.red
        : homeCompetitionColor(tone);
    final clock = now ?? DateTime.now();
    final details = live ? state.liveDetails : null;
    final noVideoLine = details != null &&
        details.noVideo &&
        !state.canWatch &&
        !details.radioLive;
    final avantMatch = onAvantMatchTap == null
        ? null
        : homeAvantMatchFor(state, now: clock);

    final card = Ink(
      decoration: HomeTheme.paper(
        radius: 18,
        edge: live
            ? HomeTheme.red.withValues(alpha: 0.32)
            : HomeTheme.green.withValues(alpha: 0.22),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (!inSheet) ...[
                  const _AfficheStamp(),
                  const SizedBox(width: 10),
                ],
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: toneColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    unknownCompetition
                        ? 'MATCH EN DIRECT'
                        : MatchCompetition.displayLabel(match.competition)
                            .toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.kicker.copyWith(
                      color: HomeTheme.ink,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  homeAfficheDateLabel(live ? clock : match.date),
                  style: HomeType.kicker.copyWith(letterSpacing: 1.1),
                ),
                if (onEdit != null && !inSheet) _AfficheEditButton(onEdit: onEdit!),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        live ? 'EN CE MOMENT' : 'COUP D’ENVOI',
                        style: HomeType.kicker.copyWith(
                          color: HomeTheme.ink,
                          fontSize: 9.5,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (live)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _LiveDot(),
                            const SizedBox(width: 8),
                            Text(
                              'DIRECT',
                              style: _barlow(48, color: HomeTheme.red, h: 0.95),
                            ),
                          ],
                        )
                      else
                        Text(
                          homeKickoffHour(match.date),
                          style: _barlow(50, h: 0.95),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        live
                            ? (state.minuteLabel?.trim().isNotEmpty == true
                                ? state.minuteLabel!
                                : 'Match en cours')
                            : homeCountdownLabel(match.date, now: clock),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: live ? HomeTheme.red : HomeTheme.green,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                _CrestDuel(state: state),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${match.team1}  –  ${match.team2}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: HomeTheme.text,
                height: 1.25,
              ),
            ),
            if (details != null &&
                (details.events.isNotEmpty || details.hasCards)) ...[
              const SizedBox(height: 10),
              _LiveFacts(details: details),
            ],
            if (live && liveActions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: liveActions,
              ),
            ],
            if (state.canWatch) ...[
              const SizedBox(height: 12),
              const _BroadcasterLine(),
            ] else if (noVideoLine) ...[
              const SizedBox(height: 10),
              Text(
                'Match suivi en direct · pas de vidéo',
                textAlign: TextAlign.center,
                style: HomeType.meta,
              ),
            ] else if (!live && _venue(match) != null) ...[
              const SizedBox(height: 10),
              Text(
                _venue(match)!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HomeType.meta,
              ),
            ],
            if (avantMatch != null) ...[
              const SizedBox(height: 10),
              _AvantMatchLine(
                avantMatch: avantMatch,
                onTap: onAvantMatchTap!,
                onBilletterieTap: onBilletterieTap,
              ),
            ],
            const SizedBox(height: 12),
            Container(
              height: 3,
              decoration: BoxDecoration(
                color: toneColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    );

    return _tappable(card);
  }

  static String? _venue(MatchModel m) {
    final parts = [m.lieu, m.ville ?? m.city]
        .map((s) => s?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class _AfficheStamp extends StatelessWidget {
  const _AfficheStamp();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: HomeTheme.green,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        'À L’AFFICHE',
        style: GoogleFonts.inter(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: HomeTheme.scaffold,
        ),
      ),
    );
  }
}

/// Crayon admin / CM — même densité que « Cette semaine ».
class _AfficheEditButton extends StatelessWidget {
  final VoidCallback onEdit;

  const _AfficheEditButton({required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Éditer',
      onPressed: onEdit,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        Icons.edit_rounded,
        size: 18,
        color: HomeTheme.ink.withValues(alpha: 0.72),
      ),
    );
  }
}

class _AvantMatchLine extends StatelessWidget {
  final HomeAvantMatch avantMatch;
  final VoidCallback onTap;
  final VoidCallback? onBilletterieTap;

  const _AvantMatchLine({
    required this.avantMatch,
    required this.onTap,
    this.onBilletterieTap,
  });

  @override
  Widget build(BuildContext context) {
    final onAir = avantMatch.onAir;
    final split = onBilletterieTap != null;
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: HomeTheme.hairline)),
      ),
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: _AvantMatchAction(
              onAir: onAir,
              subtitle: avantMatch.subtitle,
              onTap: onTap,
              compact: split,
            ),
          ),
          if (split) ...[
            Container(
              width: 1,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: HomeTheme.hairline,
            ),
            Expanded(
              child: _BilletterieAction(onTap: onBilletterieTap!),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvantMatchAction extends StatelessWidget {
  final bool onAir;
  final String subtitle;
  final VoidCallback onTap;
  final bool compact;

  const _AvantMatchAction({
    required this.onAir,
    required this.subtitle,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: compact ? 28 : 30,
                height: compact ? 28 : 30,
                decoration: BoxDecoration(
                  color: onAir ? HomeTheme.red : HomeTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.mic_none_rounded,
                  size: compact ? 16 : 17,
                  color: onAir ? Colors.white : HomeTheme.green,
                ),
              ),
              SizedBox(width: compact ? 8 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      compact ? 'Avant-match DVCR' : 'L’avant-match DVCR',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w700,
                        color: HomeTheme.text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: onAir
                          ? HomeType.meta.copyWith(
                              color: HomeTheme.red,
                              fontWeight: FontWeight.w700,
                              fontSize: compact ? 10.5 : null,
                            )
                          : HomeType.meta.copyWith(
                              fontSize: compact ? 10.5 : null,
                            ),
                    ),
                  ],
                ),
              ),
              if (!compact)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: HomeTheme.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BilletterieAction extends StatelessWidget {
  final VoidCallback onTap;

  const _BilletterieAction({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: HomeTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.confirmation_number_outlined,
                  size: 15,
                  color: HomeTheme.green.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Billetterie',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: HomeTheme.text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'cs-sedan.fr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.meta.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: HomeTheme.red,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: HomeTheme.red.withValues(alpha: 0.45),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class _CrestDuel extends StatelessWidget {
  final HomeAfficheState state;

  const _CrestDuel({required this.state});

  @override
  Widget build(BuildContext context) {
    final m = state.match!;
    final middle = state.isLive && state.hasScore
        ? Text(
            '${state.scoreHome}–${state.scoreAway}',
            style: _barlow(30),
          )
        : Text(
            'VS',
            style: HomeType.kicker.copyWith(
              color: HomeTheme.ink,
              fontSize: 11,
            ),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HomeTeamCrest(
          url: m.logo1,
          teamName: m.team1,
          size: 44,
          highlight: isSedanTeam(m.team1),
        ),
        SizedBox(
          width: 56,
          child: Center(child: middle),
        ),
        HomeTeamCrest(
          url: m.logo2,
          teamName: m.team2,
          size: 44,
          highlight: isSedanTeam(m.team2),
        ),
      ],
    );
  }
}

/// Buteurs / cartons / remplacements, domicile à gauche, extérieur à droite.
class _LiveFacts extends StatelessWidget {
  final HomeLiveDetails details;

  const _LiveFacts({required this.details});

  static const _yellow = Color(0xFFE0B520);

  @override
  Widget build(BuildContext context) {
    Widget side(bool home) {
      final events = details.events.where((e) => e.homeSide == home).toList();
      final yellow = home ? details.yellowHome : details.yellowAway;
      final red = home ? details.redHome : details.redAway;
      final align = home ? CrossAxisAlignment.start : CrossAxisAlignment.end;
      return Column(
        crossAxisAlignment: align,
        children: [
          for (final e in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _LiveEventLine(event: e),
            ),
          if (yellow > 0 || red > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (yellow > 0) _CardTally(color: _yellow, count: yellow),
                if (yellow > 0 && red > 0) const SizedBox(width: 6),
                if (red > 0) _CardTally(color: HomeTheme.red, count: red),
              ],
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: HomeTheme.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: side(true)),
          const SizedBox(width: 12),
          Expanded(child: side(false)),
        ],
      ),
    );
  }
}

class _LiveEventLine extends StatelessWidget {
  final HomeLiveEvent event;

  const _LiveEventLine({required this.event});

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    switch (event.type) {
      case 'yellow':
        icon = Icons.square_rounded;
        color = _LiveFacts._yellow;
      case 'red':
        icon = Icons.square_rounded;
        color = HomeTheme.red;
      case 'substitution':
        icon = Icons.swap_horiz_rounded;
        color = HomeTheme.textMuted;
      default:
        icon = Icons.sports_soccer_rounded;
        color = HomeTheme.green;
    }
    final minute = event.minute > 0 ? " ${event.minute}'" : '';
    final text = Flexible(
      child: Text(
        '${event.label}$minute',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: event.homeSide ? TextAlign.left : TextAlign.right,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: event.type == 'goal' ? FontWeight.w800 : FontWeight.w600,
          color: HomeTheme.text,
          height: 1.2,
        ),
      ),
    );
    final glyph = Icon(icon, size: 13, color: color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: event.homeSide
          ? [glyph, const SizedBox(width: 5), text]
          : [text, const SizedBox(width: 5), glyph],
    );
  }
}

class _CardTally extends StatelessWidget {
  final Color color;
  final int count;

  const _CardTally({required this.color, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1.5),
          ),
        ),
        const SizedBox(width: 3),
        Text(
          '$count',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: HomeTheme.text,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

/// Raccourci du direct sur la carte (STATS, COMPO, ÉCOUTER EN AUDIO).
class HomeLiveChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  const HomeLiveChip({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? HomeTheme.scaffold : HomeTheme.green;
    return Material(
      color: active ? HomeTheme.green : HomeTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: HomeTheme.green.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: fg,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BroadcasterLine extends StatelessWidget {
  const _BroadcasterLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 22,
          height: 16,
          decoration: BoxDecoration(
            color: HomeTheme.red,
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'YOUTUBE DVCR',
          style: GoogleFonts.barlowCondensed(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: HomeTheme.ink,
            height: 1,
          ),
        ),
      ],
    );
  }
}

/// Écusson rond (URL) — monogramme si pas de logo (jamais d’icône générique muette).
class HomeTeamCrest extends StatelessWidget {
  final String? url;
  final String teamName;
  final double size;
  final bool highlight;

  const HomeTeamCrest({
    super.key,
    required this.url,
    required this.teamName,
    this.size = 44,
    this.highlight = false,
  });

  static String monogram(String team) {
    if (isSedanTeam(team)) return 'CSSA';
    const skip = {'FC', 'AS', 'US', 'SC', 'CS', 'ES', 'AC', 'RC', 'SA', 'JS'};
    final words = team
        .toUpperCase()
        .split(RegExp(r'[^A-ZÀ-Ü0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final main = words.firstWhere(
      (w) => !skip.contains(w) && w.length > 2,
      orElse: () => words.isEmpty ? '?' : words.first,
    );
    return main.length <= 3 ? main : main.substring(0, 3);
  }

  @override
  Widget build(BuildContext context) {
    final u = url?.trim() ?? '';
    final fallback = Center(
      child: Text(
        monogram(teamName),
        style: GoogleFonts.barlowCondensed(
          fontSize: size * 0.3,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.2,
          color: highlight ? HomeTheme.green : HomeTheme.ink,
          height: 1,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: highlight ? HomeTheme.green : HomeTheme.border,
          width: highlight ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(size * 0.12),
      child: u.isEmpty
          ? fallback
          : DvcrNetworkImage(
              u,
              fit: BoxFit.contain,
              cacheWidth: dvcrCrestCacheWidth(context, size),
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

// ── Cette semaine ───────────────────────────────────────────────────────────

Color _categoryColor(CalendarCategory c) => Color(c.argb);

/// Bandeau lun → dim, balayable semaine par semaine (gauche = suivante).
class HomeWeekStrip extends StatelessWidget {
  /// Semaine affichée (0 = semaine en cours).
  final int weekOffset;
  final DateTime monday;
  final PageController controller;
  final ValueChanged<int>? onPageChanged;

  /// Jours d’une semaine donnée (offset) — construits à la demande par page.
  final List<HomeWeekDay> Function(int offset) weekAt;
  final List<CalendarCategory> categories;
  final HomeWeekFilter filter;
  final ValueChanged<HomeWeekFilter> onFilterChanged;
  final ValueChanged<HomeWeekDay>? onDayTap;

  /// Non nul hors semaine en cours : affiche la puce « Aujourd’hui ».
  final VoidCallback? onBackToToday;

  /// Libellé de l’état vide en mode Favoris (ex. « du CSSA »).
  final String favoriteLabel;

  /// Change quand les matchs / le filtre changent : force le rebuild des pages
  /// déjà créées par le [PageView] (sinon une page peinte vide peut rester).
  final int dataRevision;

  /// `live/current` : pastille DIRECT sur le match lancé, même si la fiche
  /// est encore `upcoming`.
  final LiveHubState liveHub;

  /// Libellé de semaine vide, calculé par page (ex. prochain coup d’envoi).
  final String Function(List<HomeWeekDay> days)? emptyLabelFor;

  /// Admin / CM : crayon pour éditer les événements hors match.
  final VoidCallback? onManageEvents;

  /// Équipe suivie (profil) — bâtons / priorité des blasons.
  final String? favoriteTeam;

  const HomeWeekStrip({
    super.key,
    required this.weekOffset,
    required this.monday,
    required this.controller,
    required this.weekAt,
    required this.filter,
    required this.onFilterChanged,
    this.categories = kDefaultCalendarCategories,
    this.onPageChanged,
    this.onDayTap,
    this.onBackToToday,
    this.favoriteLabel = 'du CSSA',
    this.dataRevision = 0,
    this.liveHub = LiveHubState.empty,
    this.emptyLabelFor,
    this.onManageEvents,
    this.favoriteTeam,
  });

  static const int maxVisiblePerDay = 2;
  /// Légende + petit gap jours→légende (ex: +10+22 — resserré pour remonter la légende).
  static const double _legendBand = 18;
  static const double _daysToLegendGap = 4;
  static const double _pageHeight =
      _WeekDayColumn.height + _daysToLegendGap + _legendBand;

  void _step(int delta) {
    controller.animateToPage(
      homeWeekPageForOffset(weekOffset + delta),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = weekOffset == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
          child: Row(
            children: [
              Container(width: 3, height: 18, color: HomeTheme.accent),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    homeWeekTitle(weekOffset, monday),
                    maxLines: 1,
                    style: HomeType.section,
                  ),
                ),
              ),
              if (onManageEvents != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Éditer le calendrier',
                  onPressed: onManageEvents,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: Icon(
                    Icons.edit_calendar_rounded,
                    size: 20,
                    color: HomeTheme.ink.withValues(alpha: 0.72),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              _WeekFilterToggle(value: filter, onChanged: onFilterChanged),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: current
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    HomeTheme.gutter + 13,
                    6,
                    HomeTheme.gutter,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          homeWeekRangeLabel(monday),
                          style: HomeType.meta,
                        ),
                      ),
                      if (onBackToToday != null)
                        _TodayChip(onTap: onBackToToday!),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _pageHeight,
          child: Stack(
            children: [
              ScrollConfiguration(
                // Glisser à la souris aussi (admin web / PC).
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                  },
                ),
                child: PageView.builder(
                  controller: controller,
                  itemCount: homeWeekPageCount,
                  onPageChanged: onPageChanged,
                  itemBuilder: (context, page) {
                    final days = weekAt(homeWeekOffsetForPage(page));
                    final fallback = filter == HomeWeekFilter.favoris
                        ? 'Rien $favoriteLabel cette semaine.'
                        : 'Rien au programme cette semaine.';
                    return KeyedSubtree(
                      key: ValueKey('week-page-$page-$dataRevision'),
                      child: _WeekPage(
                        days: days,
                        categories: categories,
                        emptyLabel: emptyLabelFor?.call(days) ?? fallback,
                        onDayTap: onDayTap,
                        liveHub: liveHub,
                        favoriteTeam: favoriteTeam,
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                left: 8,
                bottom: 0,
                child: _WeekArrow(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Semaine précédente',
                  onTap: weekOffset > homeWeekMinOffset ? () => _step(-1) : null,
                ),
              ),
              Positioned(
                right: 8,
                bottom: 0,
                child: _WeekArrow(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Semaine suivante',
                  onTap: weekOffset < homeWeekMaxOffset ? () => _step(1) : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeekPage extends StatelessWidget {
  final List<HomeWeekDay> days;
  final List<CalendarCategory> categories;
  final String emptyLabel;
  final ValueChanged<HomeWeekDay>? onDayTap;
  final LiveHubState liveHub;
  final String? favoriteTeam;

  const _WeekPage({
    required this.days,
    required this.categories,
    required this.emptyLabel,
    this.onDayTap,
    this.liveHub = LiveHubState.empty,
    this.favoriteTeam,
  });

  @override
  Widget build(BuildContext context) {
    final markers = <HomeWeekMarkerTone>{
      for (final d in days)
        for (final m in d.matches)
          homeWeekMarkerTone(m, favoriteTeam: favoriteTeam),
    };
    final eventCats = homeWeekEventCategories(days, categories);
    final empty = days.every((d) => d.isEmpty);

    Widget legend(Color color, String label) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(label, style: HomeType.meta.copyWith(fontSize: 10.5)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in days)
                Expanded(
                  child: _WeekDayColumn(
                    day: d,
                    categories: categories,
                    liveHub: liveHub,
                    favoriteTeam: favoriteTeam,
                    onTap: d.isEmpty || onDayTap == null
                        ? null
                        : () => onDayTap!(d),
                  ),
                ),
            ],
          ),
        ),
        // Gap jours → légende (ex-10, resserré pour remonter la légende).
        const SizedBox(height: HomeWeekStrip._daysToLegendGap),
        SizedBox(
          height: HomeWeekStrip._legendBand,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 44),
            child: Center(
              child: empty
                  ? Text(
                      emptyLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.caption,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final t in HomeWeekMarkerTone.values)
                            if (markers.contains(t))
                              legend(
                                homeWeekMarkerColor(t),
                                homeWeekMarkerShort(
                                  t,
                                  favoriteTeam: favoriteTeam,
                                ),
                              ),
                          for (final c in eventCats)
                            legend(_categoryColor(c), c.label),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekArrow extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _WeekArrow({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 18,
        child: SizedBox(
          width: 28,
          height: 22,
          child: Icon(
            icon,
            size: 20,
            color: onTap == null
                ? HomeTheme.border
                : HomeTheme.textMuted,
          ),
        ),
      ),
    );
  }
}

class _TodayChip extends StatelessWidget {
  final VoidCallback onTap;
  const _TodayChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HomeTheme.green.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.today_rounded,
                size: 13,
                color: HomeTheme.green,
              ),
              const SizedBox(width: 5),
              Text(
                'Aujourd’hui',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: HomeTheme.green,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekFilterToggle extends StatelessWidget {
  final HomeWeekFilter value;
  final ValueChanged<HomeWeekFilter> onChanged;

  const _WeekFilterToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget seg(HomeWeekFilter f, String label) {
      final sel = value == f;
      return GestureDetector(
        onTap: () => onChanged(f),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? HomeTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: sel
                ? const [
                    BoxShadow(
                      color: Color(0x1A0A1C18),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
              color: sel ? HomeTheme.green : HomeTheme.textMuted,
              height: 1.1,
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: 'Filtre de la semaine',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: HomeTheme.surfaceMuted,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            seg(HomeWeekFilter.favoris, 'Favoris'),
            seg(HomeWeekFilter.tous, 'Tous'),
          ],
        ),
      ),
    );
  }
}

/// Ordre dans une colonne : matchs favoris, événements, autres matchs.
List<Object> _dayColumnEntries(HomeWeekDay day, {String? favoriteTeam}) {
  bool preferred(MatchModel m) => homeWeekIsFavoriteMatch(m, favoriteTeam);
  return [
    ...day.matches.where(preferred),
    ...day.events,
    ...day.matches.where((m) => !preferred(m)),
  ];
}

/// Match illustré par ses deux écussons dans une colonne de la semaine.
///
/// Un seul match : ses blasons. Un match favori parmi d’autres rendez-vous :
/// ses blasons quand même (le premier de la colonne, déjà trié). Plusieurs
/// matchs sans favori, ou seulement des événements : aucun.
MatchModel? homeWeekCrestMatch(
  Iterable<Object> entries, {
  String? favoriteTeam,
}) {
  MatchModel? only;
  MatchModel? preferred;
  var n = 0;
  for (final e in entries) {
    n++;
    if (e is! MatchModel) continue;
    only ??= e;
    if (preferred == null && homeWeekIsFavoriteMatch(e, favoriteTeam)) {
      preferred = e;
    }
  }
  if (n == 1) return only;
  return preferred;
}

class _WeekDayColumn extends StatelessWidget {
  final HomeWeekDay day;
  final List<CalendarCategory> categories;
  final VoidCallback? onTap;
  final LiveHubState liveHub;
  final String? favoriteTeam;

  const _WeekDayColumn({
    required this.day,
    required this.categories,
    this.onTap,
    this.liveHub = LiveHubState.empty,
    this.favoriteTeam,
  });

  static const _letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  /// Contenu jour (blasons ~36 empilés + heure + 2 bâtons) — packé en haut,
  /// sans Spacer : la légende remonte via hauteur + gap, pas en descendant les bâtons.
  static const double height = 180;

  @override
  Widget build(BuildContext context) {
    final today = day.isToday;
    final entries = _dayColumnEntries(day, favoriteTeam: favoriteTeam);
    final crest = homeWeekCrestMatch(entries, favoriteTeam: favoriteTeam);
    // 2ᵉ match au ton distinct (vert+rouge / bleu+autre) quand possible.
    final visible = homeWeekVisibleDayEntries(
      entries,
      crest: crest,
      favoriteTeam: favoriteTeam,
      maxVisible: HomeWeekStrip.maxVisiblePerDay,
    );
    final tones = homeWeekDayMatchTones(
      day.matches,
      favoriteTeam: favoriteTeam,
    );
    final lead = homeWeekDayLeadEntry(entries);
    final labelColor = today ? HomeTheme.green : HomeTheme.textMuted;
    final compactCrests = crest != null && entries.length > 1;

    // Une seule heure (1er chrono). `+N` seulement si un seul ton de bâton.
    final sharedTime = entries.isEmpty
        ? null
        : homeWeekDayTimeSummary(
            entries,
            distinctMarkerTones: tones.length,
            hub: liveHub,
          );
    final sharedLive =
        lead is MatchModel && homeMatchBroadcastLive(lead, liveHub);
    final sharedFilled = sharedLive ||
        (lead is MatchModel && homeWeekIsFavoriteMatch(lead, favoriteTeam));

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: day.isPast ? 0.5 : 1,
        child: Container(
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
          decoration: today
              ? BoxDecoration(
                  color: HomeTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: HomeTheme.green.withValues(alpha: 0.55),
                    width: 1.2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F0A1C18),
                      blurRadius: 12,
                      offset: Offset(0, 5),
                    ),
                  ],
                )
              : null,
          child: Column(
            children: [
              Text(
                _letters[day.day.weekday - 1],
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: labelColor,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${day.day.day}',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: today ? HomeTheme.green : HomeTheme.text,
                    height: 1.05,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Blasons du match illustré (une fois).
              if (crest != null) ...[
                _WeekEntry(
                  match: crest,
                  showCrests: true,
                  compactCrests: compactCrests,
                  showTime: false,
                  showMarker: false,
                  liveHub: liveHub,
                  favoriteTeam: favoriteTeam,
                ),
                const SizedBox(height: 5),
              ],
              // Une seule heure / DIRECT / score — jamais répétée.
              if (sharedTime != null) ...[
                _WeekTimeLabel(
                  label: sharedTime,
                  filled: sharedFilled,
                  live: sharedLive,
                ),
                const SizedBox(height: 4),
              ],
              // Bâtons juste sous logos/heure (pas collés en bas de colonne).
              for (var i = 0; i < visible.length; i++) ...[
                if (visible[i] is MatchModel)
                  _WeekEntry(
                    match: visible[i] as MatchModel,
                    showCrests: false,
                    showTime: false,
                    showMarker: true,
                    liveHub: liveHub,
                    favoriteTeam: favoriteTeam,
                  )
                else if (visible[i] is CalendarEvent)
                  _WeekEventEntry(
                    event: visible[i] as CalendarEvent,
                    category: calendarCategoryFor(
                      (visible[i] as CalendarEvent).category,
                      categories,
                    ),
                    showTime: false,
                  ),
                if (i < visible.length - 1) const SizedBox(height: 5),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekTimeLabel extends StatelessWidget {
  final String label;
  final bool filled;
  final bool live;

  const _WeekTimeLabel({
    required this.label,
    this.filled = false,
    this.live = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: filled ? HomeTheme.scaffold : HomeTheme.text,
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    if (!filled) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: text,
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: live ? HomeTheme.red : HomeTheme.green,
        borderRadius: BorderRadius.circular(6),
      ),
      child: text,
    );
  }
}

class _WeekEntry extends StatelessWidget {
  final MatchModel match;

  /// Écussons domicile (haut) / extérieur (bas).
  final bool showCrests;

  /// Journée chargée : blasons un peu plus petits.
  final bool compactCrests;

  /// Heure / DIRECT / score (désactivé si l’heure est partagée au niveau jour).
  final bool showTime;

  /// Bâton de ton (favori / autre / coupe).
  final bool showMarker;

  final LiveHubState liveHub;
  final String? favoriteTeam;

  const _WeekEntry({
    required this.match,
    this.showCrests = false,
    this.compactCrests = false,
    this.showTime = true,
    this.showMarker = true,
    this.liveHub = LiveHubState.empty,
    this.favoriteTeam,
  });

  /// Blasons lisibles dans une colonne jour (~42 dp sur 320).
  static const double _maxCrest = 36;
  static const double _compactCrest = 30;

  @override
  Widget build(BuildContext context) {
    final favorite = homeWeekIsFavoriteMatch(match, favoriteTeam);
    final live = homeMatchBroadcastLive(match, liveHub);
    final finished = match.status == MatchStatus.finished &&
        match.score1 != null &&
        match.score2 != null;
    final label = live
        ? 'DIRECT'
        : finished
            ? '${match.score1}-${match.score2}'
            : homeKickoffHour(match.date);
    final filled = favorite || live;
    final marker = homeWeekMarkerTone(match, favoriteTeam: favoriteTeam);
    final crestSize = compactCrests ? _compactCrest : _maxCrest;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCrests) ...[
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DvcrClubCrest(
                url: match.logo1,
                teamName: match.team1,
                size: crestSize,
              ),
              SizedBox(height: compactCrests ? 5 : 6),
              DvcrClubCrest(
                url: match.logo2,
                teamName: match.team2,
                size: crestSize,
              ),
            ],
          ),
        ],
        if (showTime) ...[
          if (showCrests) SizedBox(height: compactCrests ? 5 : 6),
          _WeekTimeLabel(label: label, filled: filled, live: live),
          if (showMarker) const SizedBox(height: 4),
        ],
        if (showMarker)
          Container(
            width: 24,
            height: 3,
            decoration: BoxDecoration(
              color: homeWeekMarkerColor(marker),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

/// Événement : libellé catégorie (+ heure optionnelle).
class _WeekEventEntry extends StatelessWidget {
  final CalendarEvent event;
  final CalendarCategory category;
  final bool showTime;

  const _WeekEventEntry({
    required this.event,
    required this.category,
    this.showTime = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(category);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showTime) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: color, width: 1.2),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                homeKickoffHour(event.startsAt),
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: HomeTheme.text,
                  height: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
        ],
        Text(
          category.label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.clip,
          softWrap: false,
          style: GoogleFonts.inter(
            fontSize: 8,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 0.2,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 24,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

String _eventHours(CalendarEvent e) {
  final end = e.endsAt;
  final start = homeKickoffHour(e.startsAt);
  return end != null && end.isAfter(e.startsAt)
      ? '$start – ${homeKickoffHour(end)}'
      : start;
}

// ── Les dernières actus (rail) ──────────────────────────────────────────────

class HomeNewsRailCard extends StatelessWidget {
  final Widget image;
  final String kicker;
  final String title;
  final String dateLabel;
  final VoidCallback? onTap;

  static const double width = 272;
  static const double height = 104;

  const HomeNewsRailCard({
    super.key,
    required this.image,
    required this.kicker,
    required this.title,
    required this.dateLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HomeTheme.paperRadius),
          child: Ink(
            decoration: HomeTheme.paper(),
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(width: 88, height: 88, child: image),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        kicker.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HomeType.kicker.copyWith(
                          color: HomeTheme.greenBright,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HomeType.title.copyWith(fontSize: 17),
                      ),
                      const Spacer(),
                      Text(dateLabel, style: HomeType.meta),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
