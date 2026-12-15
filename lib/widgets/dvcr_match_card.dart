import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/domain/home_week_sheet.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/utils/match_competition.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Teinte d’une compétition (R1 vert, R2 or, Coupe bleu foncé).
Color dvcrCompetitionColor(HomeCompetitionTone tone) {
  switch (tone) {
    case HomeCompetitionTone.r1:
      return homeGreen;
    case HomeCompetitionTone.r2:
      return homeGold;
    case HomeCompetitionTone.cup:
      return homeCupBlue;
    case HomeCompetitionTone.other:
      return homeMutedText;
  }
}

/// Bande / pastille alignée sur les bâtons du semainier.
Color dvcrWeekMarkerColor(HomeWeekMarkerTone tone) {
  switch (tone) {
    case HomeWeekMarkerTone.favorite:
      return homeGreen;
    case HomeWeekMarkerTone.other:
      return homeRed;
    case HomeWeekMarkerTone.cup:
      return homeCupBlue;
  }
}

IconData _competitionIcon(HomeCompetitionTone tone) =>
    tone == HomeCompetitionTone.cup
        ? Icons.emoji_events_rounded
        : Icons.shield_rounded;

IconData _eventIcon(String category) {
  switch (category) {
    case 'emission':
      return Icons.mic_rounded;
    case 'dvcr_fc':
      return Icons.sports_soccer_rounded;
    case 'coupe':
      return Icons.emoji_events_rounded;
    default:
      return Icons.event_rounded;
  }
}

/// Contenu d’une [DvcrMatchCard] — match (deux clubs) ou événement (titre).
class DvcrMatchCardData {
  final String categoryLabel;
  final Color categoryColor;
  final IconData categoryIcon;

  /// En haut à droite (`SAM 16 JANV.`).
  final String dateLabel;

  /// Au-dessus du grand chiffre (`SAMEDI`, `EN CE MOMENT`, `TERMINÉ`).
  final String kicker;
  final HomeMatchPhase phase;

  /// `18:30` ou `20:00 – 21:30`.
  final String hour;

  /// Sous le grand chiffre (`Demain`, `67’`…).
  final String? subline;

  /// Score — uniquement s’il existe dans les données.
  final int? scoreHome;
  final int? scoreAway;

  final String? team1;
  final String? team2;
  final String? logo1;
  final String? logo2;

  /// Événement : titre à la place des clubs.
  final String? title;
  final String? venue;

  const DvcrMatchCardData({
    required this.categoryLabel,
    required this.categoryColor,
    required this.categoryIcon,
    required this.dateLabel,
    required this.kicker,
    required this.phase,
    required this.hour,
    this.subline,
    this.scoreHome,
    this.scoreAway,
    this.team1,
    this.team2,
    this.logo1,
    this.logo2,
    this.title,
    this.venue,
  });

  bool get hasScore => scoreHome != null && scoreAway != null;
  bool get isEvent => title != null;

  /// [scoreHome] / [scoreAway] / [minuteLabel] : direct `live/current` s’il couvre
  /// le match ; sinon le score du document match. [hub] : même critère que la
  /// pastille semaine (`homeMatchBroadcastLive`) — sans score si l’appelant
  /// n’en passe pas.
  factory DvcrMatchCardData.fromMatch(
    MatchModel m, {
    required DateTime now,
    HomeMatchPhase? phase,
    LiveHubState? hub,
    int? scoreHome,
    int? scoreAway,
    String? minuteLabel,
    /// Équipe suivie : bande verte / rouge R1 / bleu coupe (semainier).
    String? favoriteTeam,
  }) {
    final p = phase ?? homeMatchPhase(m, now: now, hub: hub);
    final tone = homeCompetitionTone(m);
    final marker = homeWeekMarkerTone(m, favoriteTeam: favoriteTeam);
    final competition = m.competition.trim();
    final s1 = scoreHome ?? m.score1;
    final s2 = scoreAway ?? m.score2;
    final withScore = p != HomeMatchPhase.upcoming && s1 != null && s2 != null;
    return DvcrMatchCardData(
      categoryLabel: competition.isEmpty
          ? (p == HomeMatchPhase.live ? 'Match en direct' : 'Match')
          : MatchCompetition.displayLabel(competition),
      categoryColor: competition.isEmpty && p == HomeMatchPhase.live
          ? homeRed
          : dvcrWeekMarkerColor(marker),
      categoryIcon: _competitionIcon(tone),
      dateLabel: homeAfficheDateLabel(p == HomeMatchPhase.live ? now : m.date),
      kicker: switch (p) {
        HomeMatchPhase.upcoming => homeWeekdayLong(m.date),
        HomeMatchPhase.live => 'EN CE MOMENT',
        HomeMatchPhase.result => 'TERMINÉ',
      },
      phase: p,
      hour: homeKickoffHour(m.date),
      subline: switch (p) {
        HomeMatchPhase.upcoming => homeCountdownLabel(m.date, now: now),
        HomeMatchPhase.live =>
          minuteLabel?.trim().isNotEmpty == true ? minuteLabel : 'Match en cours',
        HomeMatchPhase.result =>
          withScore ? null : 'Score non communiqué',
      },
      scoreHome: withScore ? s1 : null,
      scoreAway: withScore ? s2 : null,
      team1: m.team1,
      team2: m.team2,
      logo1: m.logo1,
      logo2: m.logo2,
      venue: _venue(m),
    );
  }

  factory DvcrMatchCardData.fromEvent(
    CalendarEvent e,
    CalendarCategory category, {
    required DateTime now,
  }) {
    final onAir = e.isOnAirAt(now);
    final ended = now.isAfter(e.liveUntil);
    final end = e.endsAt;
    final start = homeKickoffHour(e.startsAt);
    return DvcrMatchCardData(
      categoryLabel: category.label,
      categoryColor: Color(category.argb),
      categoryIcon: _eventIcon(category.key),
      dateLabel: homeAfficheDateLabel(e.startsAt),
      kicker: onAir ? 'EN CE MOMENT' : homeWeekdayLong(e.startsAt),
      phase: onAir
          ? HomeMatchPhase.live
          : ended
              ? HomeMatchPhase.result
              : HomeMatchPhase.upcoming,
      hour: end != null && end.isAfter(e.startsAt)
          ? '$start – ${homeKickoffHour(end)}'
          : start,
      subline: onAir
          ? null
          : ended
              ? 'Terminé'
              : homeCountdownLabel(e.startsAt, now: now),
      title: e.title,
    );
  }

  static String? _venue(MatchModel m) {
    final parts = [m.lieu, m.ville ?? m.city]
        .map((s) => s?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

TextStyle _condensed(double size, {Color color = homeInk, double h = 1}) =>
    GoogleFonts.barlowCondensed(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: h,
      letterSpacing: -0.3,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

TextStyle _kicker({Color color = homeMutedText}) => GoogleFonts.inter(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.2,
      color: color,
      height: 1.1,
    );

/// Carte match / événement façon « fiche de programme » : compétition + date,
/// jour et grande heure (ou DIRECT / score), clubs, stade, liseré couleur
/// compétition en pied. Partagée Accueil (feuilles semaine) et Calendrier.
class DvcrMatchCard extends StatelessWidget {
  final DvcrMatchCardData data;
  final VoidCallback? onTap;

  /// Chevron à droite de l’en-tête (carte qui ouvre un détail).
  final bool showChevron;

  /// Pile de plusieurs cartes : heure et écussons réduits, sans stade.
  final bool compact;

  const DvcrMatchCard({
    super.key,
    required this.data,
    this.onTap,
    this.showChevron = false,
    this.compact = false,
  });

  static const double radius = 18;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final live = d.phase == HomeMatchPhase.live;
    final sedan = !d.isEvent &&
        (isSedanTeam(d.team1 ?? '') || isSedanTeam(d.team2 ?? ''));
    final edge = live
        ? homeRed.withValues(alpha: 0.35)
        : sedan
            ? homeGreen.withValues(alpha: 0.25)
            : homeHairline;

    final header = Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: d.categoryColor,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(d.categoryIcon, size: 13, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            d.categoryLabel.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _kicker(color: homeInk).copyWith(fontSize: 11),
          ),
        ),
        const SizedBox(width: 8),
        Text(d.dateLabel, style: _kicker().copyWith(fontSize: 10.5)),
        if (showChevron) ...[
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: homeMutedText,
          ),
        ],
      ],
    );

    final card = Ink(
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: edge),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120A1C18),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, compact ? 12 : 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            SizedBox(height: compact ? 10 : 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: _TimeBlock(data: d, compact: compact)),
                const SizedBox(width: 10),
                if (d.isEvent)
                  _EventBadge(data: d, size: compact ? 40 : 52)
                else
                  _CrestDuel(data: d, crest: compact ? 36 : 44),
              ],
            ),
            SizedBox(height: compact ? 8 : 12),
            Text(
              d.isEvent
                  ? d.title!.toUpperCase()
                  : '${d.team1}  –  ${d.team2}'.toUpperCase(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _condensed(
                compact ? 16 : 18,
                color: sedan ? homeGreen : homeInk,
                h: 1.1,
              ).copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.2),
            ),
            if (d.venue != null && !compact) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 14,
                    color: homeMutedText,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      d.venue!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: homeMutedText,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: compact ? 10 : 12),
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: d.categoryColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: card,
        ),
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final DvcrMatchCardData data;
  final bool compact;

  const _TimeBlock({required this.data, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final d = data;
    final live = d.phase == HomeMatchPhase.live;
    final size = compact ? 36.0 : 46.0;
    final Widget big;
    if (live) {
      big = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _LiveDot(),
          const SizedBox(width: 8),
          Text(
            'DIRECT',
            style: _condensed(size - 2, color: homeRed, h: 0.95),
          ),
        ],
      );
    } else if (d.phase == HomeMatchPhase.result && d.hasScore) {
      big = Text(
        '${d.scoreHome} – ${d.scoreAway}',
        style: _condensed(size, h: 0.95),
      );
    } else {
      big = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          d.hour,
          style: _condensed(
            size,
            color: d.phase == HomeMatchPhase.result ? homeMutedText : homeInk,
            h: 0.95,
          ),
        ),
      );
    }
    final sub =
        compact && d.phase == HomeMatchPhase.upcoming ? null : d.subline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          d.kicker,
          style: _kicker(color: live ? homeRed : homeInk).copyWith(
            fontSize: 10.5,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        big,
        if (sub != null) ...[
          const SizedBox(height: 4),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: live
                  ? homeRed
                  : d.phase == HomeMatchPhase.result
                      ? homeMutedText
                      : homeGreen,
              height: 1.2,
            ),
          ),
        ],
      ],
    );
  }
}

class _CrestDuel extends StatelessWidget {
  final DvcrMatchCardData data;
  final double crest;

  const _CrestDuel({required this.data, this.crest = 44});

  @override
  Widget build(BuildContext context) {
    final d = data;
    final middle = d.phase == HomeMatchPhase.live && d.hasScore
        ? Text('${d.scoreHome}–${d.scoreAway}', style: _condensed(26))
        : Text('VS', style: _kicker(color: homeInk).copyWith(fontSize: 11));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DvcrClubCrest(url: d.logo1, teamName: d.team1 ?? '', size: crest),
        SizedBox(width: 48, child: Center(child: middle)),
        DvcrClubCrest(url: d.logo2, teamName: d.team2 ?? '', size: crest),
      ],
    );
  }
}

class _EventBadge extends StatelessWidget {
  final DvcrMatchCardData data;
  final double size;

  const _EventBadge({required this.data, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: data.categoryColor.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: data.categoryColor.withValues(alpha: 0.4)),
      ),
      child: Icon(
        data.categoryIcon,
        size: size * 0.46,
        color: data.categoryColor,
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
        color: homeRed,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: homeRed.withValues(alpha: 0.45),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

/// Écusson rond (logo du club) — monogramme si pas de logo.
class DvcrClubCrest extends StatelessWidget {
  final String? url;
  final String teamName;
  final double size;

  const DvcrClubCrest({
    super.key,
    required this.url,
    required this.teamName,
    this.size = 44,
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
    final highlight = isSedanTeam(teamName);
    final fallback = Center(
      child: FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.center,
        child: Text(
          monogram(teamName),
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: GoogleFonts.barlowCondensed(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: highlight ? homeGreen : homeInk,
            height: 1,
          ),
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
          color: highlight ? homeGreen : homeBorder,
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
              alignment: Alignment.center,
              width: size * 0.76,
              height: size * 0.76,
              cacheWidth: dvcrCrestCacheWidth(context, size),
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}
