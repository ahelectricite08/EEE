import 'package:dvcr/features/community/domain/tribune_hub.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_salon_skin.dart';
import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Hub « La Tribune » — affichage pur (les lectures sont dans [TribunePage]).
class TribuneHubView extends StatelessWidget {
  final TribuneLive? live;
  final String? activityLabel;
  final List<TribuneTickerMessage> ticker;
  final TribunePoll? poll;
  final String? votedOptionId;
  final bool voting;
  final ValueChanged<String>? onVote;
  final List<TribuneSupporter> supporters;
  final List<TribuneSalonSummary> salons;
  final String myUid;
  final Map<String, DateTime> seenAt;
  final DateTime now;
  final bool isAdherent;
  final bool isStaff;
  final bool ready;
  final double bottomInset;
  final bool showAdhereCta;
  final VoidCallback? onJoinLive;
  final void Function(TribuneSalon salon)? onOpenSalon;
  final VoidCallback? onAdhere;

  const TribuneHubView({
    super.key,
    required this.now,
    this.live,
    this.activityLabel,
    this.ticker = const [],
    this.poll,
    this.votedOptionId,
    this.voting = false,
    this.onVote,
    this.supporters = const [],
    this.salons = const [],
    this.myUid = '',
    this.seenAt = const {},
    this.isAdherent = false,
    this.isStaff = false,
    this.ready = true,
    this.bottomInset = 24,
    this.showAdhereCta = true,
    this.onJoinLive,
    this.onOpenSalon,
    this.onAdhere,
  });

  @override
  Widget build(BuildContext context) {
    final body = <Widget>[
      if (!ready) ...[
            const SizedBox(height: 48),
            const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: homeGreen,
                ),
              ),
            ),
          ] else ...[
            if (live != null) ...[
              const SizedBox(height: 22),
              _LiveCard(
                live: live!,
                activityLabel: activityLabel,
                ticker: ticker,
                onJoin: onJoinLive,
              ),
            ],
            if (poll != null) ...[
              const SizedBox(height: 26),
              _PollCard(
                poll: poll!,
                votedOptionId: votedOptionId,
                voting: voting,
                onVote: onVote,
              ),
            ],
            const SizedBox(height: 26),
            _SupportersBlock(supporters: supporters),
            const SizedBox(height: 26),
            _SalonsBlock(
              salons: salons,
              myUid: myUid,
              seenAt: seenAt,
              now: now,
              isAdherent: isAdherent,
              isStaff: isStaff,
              showAdhereCta: showAdhereCta,
              onOpenSalon: onOpenSalon,
              onAdhere: onAdhere,
            ),
          ],
    ];
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Masthead(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead();

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(HomeTheme.gutter, 10, 8, 10),
      child: Row(
        children: [
          Image.asset(
            'assets/images/logo dvcr.png',
            height: 38,
            cacheHeight: (38 * dpr).round(),
            filterQuality: FilterQuality.medium,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'DRAPEAU VERT CARTON ROUGE',
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        color: homeGreenBright,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'LA TRIBUNE',
                    key: const Key('tribune-title'),
                    maxLines: 1,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      letterSpacing: 0.2,
                      color: homeInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Text(
        text,
        style: GoogleFonts.barlowCondensed(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          height: 1,
          letterSpacing: 0.3,
          color: homeInk,
        ),
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  final Color rail;
  final Widget child;
  const _Paper({required this.rail, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: homeHairline),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(color: rail, child: const SizedBox(height: 4)),
            Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), child: child),
          ],
        ),
      ),
    );
  }
}

class _LiveCard extends StatelessWidget {
  final TribuneLive live;
  final String? activityLabel;
  final List<TribuneTickerMessage> ticker;
  final VoidCallback? onJoin;

  const _LiveCard({
    required this.live,
    required this.activityLabel,
    required this.ticker,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final emission = live.kind == TribuneLiveKind.emission;
    final rail = emission
        ? const Color(0xFFB0521A)
        : live.tone == HomeCompetitionTone.cup
            ? homeCupBlue
            : dvcrCompetitionColor(live.tone);
    final lines = ticker.take(3).toList();
    return Column(
      key: const Key('tribune-live'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('EN DIRECT DANS LA TRIBUNE'),
        _Paper(
          rail: rail,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    live.onAir ? 'EN DIRECT' : 'JOUR DE MATCH',
                    style: HomeType.kicker.copyWith(
                      color: live.onAir ? homeRed : homeGreen,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const Spacer(),
                  if (live.onAir) const _LivePill(),
                ],
              ),
              const SizedBox(height: 12),
              if (emission)
                _EmissionHead(live: live)
              else
                _MatchHead(live: live),
              if (live.competition.trim().isNotEmpty && !emission) ...[
                const SizedBox(height: 8),
                Text(
                  live.competition,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.meta.copyWith(color: rail),
                ),
              ],
              if (live.lastEvent.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  live.lastEvent,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: homeText,
                  ),
                ),
              ],
              if (activityLabel != null && activityLabel!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  activityLabel!,
                  style: HomeType.meta,
                ),
              ],
              if (lines.isNotEmpty) ...[
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: homeSurfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < lines.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: lines[i].author,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: homeInk,
                                  ),
                                ),
                                TextSpan(text: '  ${lines[i].text}'),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              height: 1.3,
                              color: homeText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _Cta(
                label: 'Rejoindre',
                background: homeGreen,
                foreground: Colors.white,
                onPressed: onJoin,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: homeRed.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: homeRed,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'LIVE',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: homeRed,
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchHead extends StatelessWidget {
  final TribuneLive live;
  const _MatchHead({required this.live});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: _CrestName(name: live.team1, url: live.logo1)),
        SizedBox(
          width: 108,
          child: Column(
            children: [
              if (live.hasScore)
                Text(
                  '${live.scoreHome} – ${live.scoreAway}',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    letterSpacing: -0.5,
                    color: homeInk,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else
                Text(
                  live.statusLabel,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    letterSpacing: 0.2,
                    color: homeGreen,
                  ),
                ),
              if (live.hasScore) ...[
                const SizedBox(height: 4),
                Text(
                  live.statusLabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: HomeType.kicker.copyWith(letterSpacing: 0.8),
                ),
              ],
            ],
          ),
        ),
        Expanded(child: _CrestName(name: live.team2, url: live.logo2)),
      ],
    );
  }
}

class _CrestName extends StatelessWidget {
  final String name;
  final String? url;
  const _CrestName({required this.name, required this.url});

  @override
  Widget build(BuildContext context) {
    final label = name.trim().isEmpty ? '—' : name.trim();
    return Column(
      children: [
        DvcrClubCrest(url: url, teamName: label, size: 48),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: homeText,
          ),
        ),
      ],
    );
  }
}

class _EmissionHead extends StatelessWidget {
  final TribuneLive live;
  const _EmissionHead({required this.live});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFB0521A).withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.mic_rounded, color: Color(0xFFB0521A)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            live.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.barlowCondensed(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 0.95,
              color: homeInk,
            ),
          ),
        ),
      ],
    );
  }
}

class _PollCard extends StatelessWidget {
  final TribunePoll poll;
  final String? votedOptionId;
  final bool voting;
  final ValueChanged<String>? onVote;

  const _PollCard({
    required this.poll,
    required this.votedOptionId,
    required this.voting,
    required this.onVote,
  });

  @override
  Widget build(BuildContext context) {
    final bars = tribunePollShowsPercent(poll);
    return Column(
      key: const Key('tribune-poll'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('LE SONDAGE DU MOMENT'),
        _Paper(
          rail: homeGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                poll.title,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: homeInk,
                ),
              ),
              if (poll.subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(poll.subtitle, style: HomeType.caption),
              ],
              const SizedBox(height: 12),
              for (final o in poll.options) ...[
                _PollOption(
                  option: o,
                  percent: poll.percentOf(o),
                  showPercent: bars,
                  selected: votedOptionId == o.id,
                  enabled: poll.active && !voting && onVote != null,
                  onTap: () => onVote?.call(o.id),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                _pollFoot(poll, bars),
                style: HomeType.meta,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _pollFoot(TribunePoll poll, bool bars) {
  if (!poll.revealResults) return 'Résultats masqués.';
  if (bars) {
    return poll.total <= 1 ? '${poll.total} vote' : '${poll.total} votes';
  }
  return 'Les pourcentages s’affichent dès les premiers votes.';
}

class _PollOption extends StatelessWidget {
  final TribunePollOption option;
  final int percent;
  final bool showPercent;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _PollOption({
    required this.option,
    required this.percent,
    required this.showPercent,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = (percent / 100).clamp(0.0, 1.0);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? homeGreen : homeHairline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              children: [
                if (showPercent)
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction == 0 ? 0.001 : fraction,
                      child: const ColoredBox(color: Color(0x1A167A5F)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    children: [
                      if (selected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: homeGreen,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          option.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            color: homeText,
                          ),
                        ),
                      ),
                      if (showPercent)
                        Text(
                          '$percent %',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: homeGreen,
                            fontFeatures: const [FontFeature.tabularFigures()],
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
    );
  }
}

class _SupportersBlock extends StatelessWidget {
  final List<TribuneSupporter> supporters;
  const _SupportersBlock({required this.supporters});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('tribune-supporters'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('TOP SUPPORTERS'),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Text(
            'XP portée par les derniers messages. Pas de classement du mois.',
            style: HomeType.caption,
          ),
        ),
        _Paper(
          rail: homeGreen,
          child: supporters.isEmpty
              ? Text(
                  'Pas encore assez de messages pour classer les supporters.',
                  style: HomeType.caption,
                )
              : Column(
                  children: [
                    for (var i = 0; i < supporters.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 16, color: homeHairline),
                      _SupporterRow(rank: i + 1, supporter: supporters[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SupporterRow extends StatelessWidget {
  final int rank;
  final TribuneSupporter supporter;
  const _SupporterRow({required this.rank, required this.supporter});

  @override
  Widget build(BuildContext context) {
    final tone = switch (rank) {
      1 => const Color(0xFF8A6A18),
      2 => homeGreen,
      _ => homeMutedText,
    };
    return Row(
      children: [
        SizedBox(
          width: 28,
          child: Text(
            '$rank',
            style: GoogleFonts.barlowCondensed(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1,
              color: tone,
            ),
          ),
        ),
        Expanded(
          child: Text(
            supporter.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: homeText,
            ),
          ),
        ),
        if (supporter.isAdherent) ...[
          Text(
            'ADH',
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: const Color(0xFF8A6A18),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          '${supporter.xp} XP',
          style: GoogleFonts.barlowCondensed(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: homeInk,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SalonsBlock extends StatelessWidget {
  final List<TribuneSalonSummary> salons;
  final String myUid;
  final Map<String, DateTime> seenAt;
  final DateTime now;
  final bool isAdherent;
  final bool isStaff;
  final bool showAdhereCta;
  final void Function(TribuneSalon salon)? onOpenSalon;
  final VoidCallback? onAdhere;

  const _SalonsBlock({
    required this.salons,
    required this.myUid,
    required this.seenAt,
    required this.now,
    required this.isAdherent,
    required this.isStaff,
    required this.showAdhereCta,
    required this.onOpenSalon,
    required this.onAdhere,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('tribune-salons'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('LES SALONS'),
        if (salons.isEmpty)
          _Paper(
            rail: homeInk,
            child: Text(
              'Les salons sont injoignables pour le moment.',
              style: HomeType.caption,
            ),
          )
        else
          for (var i = 0; i < salons.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _SalonCard(
              summary: salons[i],
              myUid: myUid,
              seenAt: seenAt[salons[i].salon.id],
              now: now,
              isAdherent: isAdherent,
              isStaff: isStaff,
              showAdhereCta: showAdhereCta,
              onOpen: onOpenSalon,
              onAdhere: onAdhere,
            ),
          ],
      ],
    );
  }
}

class _SalonCard extends StatelessWidget {
  final TribuneSalonSummary summary;
  final String myUid;
  final DateTime? seenAt;
  final DateTime now;
  final bool isAdherent;
  final bool isStaff;
  final bool showAdhereCta;
  final void Function(TribuneSalon salon)? onOpen;
  final VoidCallback? onAdhere;

  const _SalonCard({
    required this.summary,
    required this.myUid,
    required this.seenAt,
    required this.now,
    required this.isAdherent,
    required this.isStaff,
    required this.showAdhereCta,
    required this.onOpen,
    required this.onAdhere,
  });

  @override
  Widget build(BuildContext context) {
    final salon = summary.salon;
    final skin = TribuneSalonSkin.of(
      salon.name,
      adherentsOnly: salon.adherentsOnly,
    );
    final locked = tribuneSalonAccess(
          salon,
          isAdherent: isAdherent,
          isStaff: isStaff,
        ) ==
        TribuneSalonAccess.adherentsOnly;
    final unread = !locked &&
        tribuneHasUnread(
          summary,
          myUid: myUid,
          seenAt: seenAt,
          now: now,
        );
    final time = summary.lastAt == null
        ? null
        : tribuneTimeLabel(summary.lastAt!, now);
    final card = _Paper(
      rail: skin.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TribuneSalonWordmark(skin: skin, showRule: true),
              ),
              if (unread)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 6),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: skin.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (!locked && time != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(time, style: HomeType.meta),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (locked) ...[
            Text(
              'Réservé aux adhérents',
              style: HomeType.caption,
            ),
            if (showAdhereCta) ...[
              const SizedBox(height: 10),
              _Cta(
                key: Key('tribune-adhere-${salon.id}'),
                label: 'Adhère',
                background: homeGold,
                foreground: homeInk,
                onPressed: onAdhere,
              ),
            ],
          ] else
            Text(
              summary.lastText == null
                  ? 'Pas encore de message'
                  : '${summary.lastAuthor} · ${summary.lastText}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                height: 1.35,
                color: summary.lastText == null ? homeMutedText : homeText,
              ),
            ),
        ],
      ),
    );
    if (locked || onOpen == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onOpen!(salon),
        borderRadius: BorderRadius.circular(18),
        child: card,
      ),
    );
  }
}

class _Cta extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  const _Cta({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.barlowCondensed(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: foreground,
          ),
        ),
      ),
    );
  }
}
