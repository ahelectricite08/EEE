import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../features/home/presentation/widgets/home_palette.dart';
import '../widgets/prono_ui.dart';
import '../../../../widgets/dvcr_match_card.dart';
import '../../../../widgets/dvcr_skinned_tab.dart';

/// Habillage Pronos V2 — même voix que Les matchs et Les actus.
abstract final class PronoV2Type {
  static TextStyle get eyebrow => GoogleFonts.inter(
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
        height: 1.1,
        color: homeGreenBright,
      );

  static TextStyle get title => GoogleFonts.barlowCondensed(
        fontSize: 32,
        fontWeight: FontWeight.w900,
        height: 0.95,
        letterSpacing: 0.2,
        color: homeInk,
      );

  static TextStyle get section => GoogleFonts.barlowCondensed(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1,
        letterSpacing: 0.3,
        color: homeInk,
      );

  static TextStyle get numeral => GoogleFonts.barlowCondensed(
        fontSize: 40,
        fontWeight: FontWeight.w900,
        height: 0.9,
        letterSpacing: -0.6,
        color: homeInk,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle get meta => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: homeMutedText,
      );

  static TextStyle get kicker => GoogleFonts.inter(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: homeMutedText,
      );
}

class PronoV2Masthead extends StatelessWidget {
  final String title;

  const PronoV2Masthead({super.key, this.title = 'LES PRONOS'});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/logo dvcr.png',
            height: 38,
            cacheHeight: (38 * dpr).round(),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox(width: 30, height: 38),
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
                      style: PronoV2Type.eyebrow,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: PronoV2Type.title,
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

class PronoV2Tabs extends StatefulWidget {
  final int index;
  final ValueChanged<int> onChanged;

  const PronoV2Tabs({
    super.key,
    required this.index,
    required this.onChanged,
  });

  @override
  State<PronoV2Tabs> createState() => _PronoV2TabsState();
}

class _PronoV2TabsState extends State<PronoV2Tabs> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  @override
  void didUpdateWidget(PronoV2Tabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final target = switch (widget.index) {
      >= 4 => max,
      3 => max * 0.62,
      _ => 0.0,
    };
    _scroll.jumpTo(target.clamp(0.0, max));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.barlowCondensed(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.4,
      height: 1,
    );
    final skins = <DvcrTabSkin>[
      DvcrTabSkin(
        color: homeGreen,
        label: 'ACCUEIL',
        icon: Icons.home_rounded,
        style: style,
      ),
      DvcrTabSkin(
        color: homeGreenBright,
        label: 'MATCHS',
        icon: Icons.sports_soccer_rounded,
        style: style,
        skew: -0.06,
      ),
      DvcrTabSkin(
        color: homeGold,
        label: 'PROGRESSION',
        icon: Icons.insights_rounded,
        iconColor: const Color(0xFF8C7018),
        style: style,
      ),
      DvcrTabSkin(
        color: homeGreen,
        label: 'MES PRONOS',
        icon: Icons.receipt_long_rounded,
        style: style,
      ),
      DvcrTabSkin(
        color: const Color(0xFF8C7018),
        label: 'LIGUES',
        icon: Icons.groups_rounded,
        style: style,
      ),
    ];
    return SizedBox(
      height: 46,
      child: ListView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
        children: [
          for (var i = 0; i < skins.length; i++) ...[
            if (i > 0) const SizedBox(width: 18),
            DvcrSkinnedTab(
              skin: skins[i],
              selected: widget.index == i,
              onTap: () => widget.onChanged(i),
            ),
          ],
        ],
      ),
    );
  }
}

/// Coque des onglets : en-tête + onglets stylisés, le corps défile.
class PronoV2Frame extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final Widget body;

  const PronoV2Frame({
    super.key,
    required this.index,
    required this.onChanged,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SafeArea(
          bottom: false,
          child: PronoV2Masthead(),
        ),
        PronoV2Tabs(index: index, onChanged: onChanged),
        const SizedBox(height: 6),
        Expanded(child: body),
      ],
    );
  }
}

class PronoV2SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const PronoV2SectionTitle({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 14,
          height: 3,
          margin: const EdgeInsets.only(bottom: 4),
          color: homeGreen,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title.toUpperCase(), style: PronoV2Type.section),
        ),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: homeGold),
              ),
              child: Text(
                action!.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PronoV2Type.kicker.copyWith(
                  color: const Color(0xFF8C7018),
                  fontSize: 9,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PronoV2SeasonCard extends StatelessWidget {
  final String rankLabel;
  final String rankCaption;
  final String pointsLabel;
  final String streakLabel;
  final String xpLabel;
  final double xpProgress;

  const PronoV2SeasonCard({
    super.key,
    required this.rankLabel,
    required this.rankCaption,
    required this.pointsLabel,
    required this.streakLabel,
    required this.xpLabel,
    required this.xpProgress,
  });

  @override
  Widget build(BuildContext context) {
    final progress = xpProgress.isNaN ? 0.0 : xpProgress.clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: homeBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TA SAISON', style: PronoV2Type.kicker),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rankLabel, style: PronoV2Type.numeral),
                    const SizedBox(height: 2),
                    Text(rankCaption, style: PronoV2Type.meta),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(pointsLabel, style: PronoV2Type.numeral.copyWith(color: homeGreen)),
                  const SizedBox(height: 2),
                  Text('PTS', style: PronoV2Type.kicker.copyWith(color: const Color(0xFF8C7018))),
                  const SizedBox(height: 4),
                  Text(streakLabel, style: PronoV2Type.meta),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 4,
              child: Stack(
                children: [
                  const ColoredBox(
                    color: homeSurfaceMuted,
                    child: SizedBox.expand(),
                  ),
                  FractionallySizedBox(
                    widthFactor: progress,
                    child: const ColoredBox(color: homeGold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(xpLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: PronoV2Type.meta),
        ],
      ),
    );
  }
}

/// Série en carte : gros chiffre, filet d’or, chaîne de matchs.
class PronoV2StreakCard extends StatelessWidget {
  final int streak;

  const PronoV2StreakCard({super.key, required this.streak});

  @override
  Widget build(BuildContext context) {
    final live = streak > 0;
    final caption = streak <= 0
        ? 'Aucun bon résultat d’affilée'
        : streak == 1
            ? 'match de suite'
            : 'matchs de suite';
    final links = streak <= 0 ? 0 : streak.clamp(0, 8);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: live ? const Color(0x66C8A436) : homeBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 16,
                color: live ? homeGold : homeMutedText,
              ),
              const SizedBox(width: 6),
              Text(
                'SÉRIE',
                style: PronoV2Type.kicker.copyWith(
                  color: const Color(0xFF8C7018),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                live ? '$streak' : '—',
                style: PronoV2Type.numeral.copyWith(
                  fontSize: 64,
                  height: 0.85,
                  color: live ? homeGreen : homeInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    caption,
                    style: PronoV2Type.meta.copyWith(
                      color: homeInk,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 8; i++)
                Container(
                  width: i < links ? 18 : 8,
                  height: 3,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: i < links ? homeGold : homeSurfaceMuted,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '3 pts si le score est exact, 1 pt si le résultat est bon.',
            style: PronoV2Type.meta.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// Carte compo — barème XI, distinct de la série de scores.
class PronoV2CompoCard extends StatelessWidget {
  final int lineupPoints;
  final int perfectXi;
  /// Copie XP déjà résolue (aperçus). Sinon le barème live.
  final String? xpNote;

  const PronoV2CompoCard({
    super.key,
    this.lineupPoints = 0,
    this.perfectXi = 0,
    this.xpNote,
  });

  @override
  Widget build(BuildContext context) {
    final live = lineupPoints > 0;
    final caption = live
        ? 'pts de compo'
        : 'Aucun point de compo pour l’instant';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: live ? const Color(0x66167A5F) : homeBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.groups_rounded,
                size: 16,
                color: live ? homeGreen : homeMutedText,
              ),
              const SizedBox(width: 6),
              Text(
                'COMPO',
                style: PronoV2Type.kicker.copyWith(color: homeGreen),
              ),
              if (perfectXi > 0) ...[
                const Spacer(),
                Text(
                  perfectXi == 1 ? '1 SANS-FAUTE' : '$perfectXi SANS-FAUTE',
                  style: PronoV2Type.kicker.copyWith(
                    color: const Color(0xFF8C7018),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                live ? '$lineupPoints' : '—',
                style: PronoV2Type.numeral.copyWith(
                  fontSize: 64,
                  height: 0.85,
                  color: live ? homeGreen : homeInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    caption,
                    style: PronoV2Type.meta.copyWith(
                      color: homeInk,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Row(
            children: [
              Expanded(child: _CompoTier(points: '+1', label: '9/11')),
              SizedBox(width: 8),
              Expanded(child: _CompoTier(points: '+2', label: '10/11')),
              SizedBox(width: 8),
              Expanded(child: _CompoTier(points: '+3', label: '11/11')),
            ],
          ),
          const SizedBox(height: 12),
          if (xpNote != null)
            Text(
              xpNote!,
              style: PronoV2Type.meta.copyWith(fontSize: 11),
            )
          else
            PronoXpScaleBuilder(
              builder: (context, xp) => Text(
                'Et de l’XP : +${xp.xiNine} si 9/11, +${xp.xiTen} si 10/11, '
                '+${xp.xiPerfect} si 11/11.',
                style: PronoV2Type.meta.copyWith(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompoTier extends StatelessWidget {
  final String points;
  final String label;

  const _CompoTier({required this.points, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: homeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: homeBorder),
      ),
      child: Column(
        children: [
          Text(
            points,
            style: GoogleFonts.barlowCondensed(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1,
              color: const Color(0xFF8C7018),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: PronoV2Type.kicker.copyWith(color: homeInk)),
        ],
      ),
    );
  }
}

/// Ta place, sur ivoire — plus de bandeau photo.
class PronoV2MyRankCard extends StatelessWidget {
  final String rankLabel;
  final String detail;
  final VoidCallback? onShare;

  const PronoV2MyRankCard({
    super.key,
    required this.rankLabel,
    required this.detail,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x66C8A436)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120A1C18),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TA PLACE',
                  style: PronoV2Type.kicker.copyWith(
                    color: const Color(0xFF8C7018),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  rankLabel,
                  style: PronoV2Type.numeral.copyWith(
                    fontSize: 48,
                    height: 0.9,
                    color: homeGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(detail, style: PronoV2Type.meta),
              ],
            ),
          ),
          if (onShare != null)
            GestureDetector(
              onTap: onShare,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                child: Column(
                  children: [
                    const Icon(
                      Icons.ios_share_rounded,
                      size: 18,
                      color: Color(0xFF8C7018),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PARTAGER',
                      style: PronoV2Type.kicker.copyWith(
                        color: const Color(0xFF8C7018),
                        fontSize: 9,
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

/// Ligne d’entrée d’un onglet (ligues, duels, amis).
class PronoV2LinkRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const PronoV2LinkRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: homeSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: homeBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: homeGreen),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: PronoV2Type.section.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: PronoV2Type.meta),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: homeMutedText,
            ),
          ],
        ),
      ),
    );
  }
}

class PronoV2FixtureCard extends StatelessWidget {
  final String competition;
  final String dateLabel;
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final String phaseLabel;
  final String? scoreLabel;
  final String? pronoLine;
  final String cta;
  final bool ctaEnabled;
  final VoidCallback? onTap;

  /// Sans marge horizontale quand le parent a déjà une gouttière.
  final bool flush;

  const PronoV2FixtureCard({
    super.key,
    required this.competition,
    required this.dateLabel,
    required this.team1,
    required this.team2,
    this.logo1,
    this.logo2,
    required this.phaseLabel,
    this.scoreLabel,
    this.pronoLine,
    required this.cta,
    this.ctaEnabled = true,
    this.onTap,
    this.flush = false,
  });

  @override
  Widget build(BuildContext context) {
    final center = scoreLabel ?? '—';
    return Padding(
      padding: EdgeInsets.fromLTRB(flush ? 0 : 20, 0, flush ? 0 : 20, 12),
      child: Material(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: ctaEnabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              color: homeSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: homeBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.shield_rounded, size: 14, color: homeGreen),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          competition.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PronoV2Type.kicker.copyWith(color: homeGreen),
                        ),
                      ),
                      Text(dateLabel, style: PronoV2Type.kicker),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Club(name: team1, logo: logo1),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          children: [
                            Text(phaseLabel, style: PronoV2Type.kicker.copyWith(color: const Color(0xFF8C7018))),
                            const SizedBox(height: 2),
                            Text(
                              center,
                              style: GoogleFonts.barlowCondensed(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                height: 1,
                                color: homeInk,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _Club(name: team2, logo: logo2)),
                    ],
                  ),
                  if (pronoLine != null) ...[
                    const SizedBox(height: 8),
                    Text(pronoLine!, textAlign: TextAlign.center, style: PronoV2Type.meta),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: ctaEnabled ? homeGreen : homeSurfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Text(
                          cta.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: ctaEnabled ? Colors.white : homeMutedText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Club extends StatelessWidget {
  final String name;
  final String? logo;

  const _Club({required this.name, this.logo});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DvcrClubCrest(url: logo, teamName: name, size: 44),
        const SizedBox(height: 6),
        Text(
          name.toUpperCase(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.barlowCondensed(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            height: 1.05,
            letterSpacing: 0.2,
            color: homeInk,
          ),
        ),
      ],
    );
  }
}

class PronoV2RankLine extends StatelessWidget {
  final String rank;
  final String name;
  final String points;
  final bool me;

  const PronoV2RankLine({
    super.key,
    required this.rank,
    required this.name,
    required this.points,
    this.me = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              rank,
              style: GoogleFonts.barlowCondensed(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: me ? homeGreen : homeMutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: me ? FontWeight.w800 : FontWeight.w600,
                color: homeInk,
              ),
            ),
          ),
          Text(
            '$points PTS',
            style: GoogleFonts.barlowCondensed(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: homeGreen,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau sombre du vestiaire — même encre que la fiche Pronostic.
class PronoV2InkBanner extends StatelessWidget {
  final String kicker;
  final String title;
  final String subtitle;

  const PronoV2InkBanner({
    super.key,
    required this.kicker,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: homeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 22, height: 3, color: homeGreen),
          const SizedBox(height: 8),
          Text(
            kicker.toUpperCase(),
            style: PronoV2Type.kicker.copyWith(color: homeGreen),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.barlowCondensed(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1,
              color: homeInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: PronoV2Type.meta,
          ),
        ],
      ),
    );
  }
}

class PronoV2Standing {
  final int rank;
  final String name;
  final String points;
  final bool me;
  final bool unranked;

  const PronoV2Standing({
    required this.rank,
    required this.name,
    required this.points,
    this.me = false,
    this.unranked = false,
  });
}

/// Aperçu classement — podium 2·1·3, puis le reste. Ta ligne porte « TOI ».
class PronoV2Standings extends StatelessWidget {
  final List<PronoV2Standing> rows;

  const PronoV2Standings({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    PronoV2Standing? pick(int rank) {
      for (final row in rows) {
        if (row.rank == rank) return row;
      }
      return null;
    }

    final hasPodium = rows.any((row) => !row.unranked && row.rank <= 3);
    final rest = rows.where((row) => row.unranked || row.rank > 3).toList();
    return Column(
      children: [
        if (hasPodium)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _MedalCard(entry: pick(2))),
              const SizedBox(width: 8),
              Expanded(child: _MedalCard(entry: pick(1), first: true)),
              const SizedBox(width: 8),
              Expanded(child: _MedalCard(entry: pick(3))),
            ],
          ),
        for (final row in rest) ...[
          SizedBox(height: row.me && (row.unranked || row.rank > 5) ? 14 : 8),
          _StandingRow(entry: row),
        ],
      ],
    );
  }
}

class _MedalCard extends StatelessWidget {
  final PronoV2Standing? entry;
  final bool first;

  const _MedalCard({required this.entry, this.first = false});

  @override
  Widget build(BuildContext context) {
    final row = entry;
    if (row == null) return const SizedBox(height: 8);
    final metal = switch (row.rank) {
      1 => homeGold,
      2 => const Color(0xFF9A958B),
      _ => const Color(0xFFB07A4A),
    };
    return Container(
      padding: EdgeInsets.fromLTRB(8, first ? 12 : 10, 8, 12),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: row.me ? homeGold : homeBorder,
          width: row.me ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: first ? 36 : 30,
            height: first ? 36 : 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: metal, shape: BoxShape.circle),
            child: Text(
              '${row.rank}',
              style: GoogleFonts.barlowCondensed(
                fontSize: first ? 18 : 15,
                fontWeight: FontWeight.w900,
                color: row.rank == 1 ? const Color(0xFF0A1C18) : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            row.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.barlowCondensed(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: homeInk,
            ),
          ),
          if (row.me) ...[
            const SizedBox(height: 2),
            Text(
              'TOI',
              style: PronoV2Type.kicker.copyWith(
                color: const Color(0xFF8C7018),
                fontSize: 9,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            row.points,
            style: GoogleFonts.barlowCondensed(
              fontSize: first ? 26 : 20,
              fontWeight: FontWeight.w900,
              height: 1,
              color: homeGreen,
            ),
          ),
          Text('PTS', style: PronoV2Type.kicker.copyWith(fontSize: 8)),
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  final PronoV2Standing entry;

  const _StandingRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: entry.me ? const Color(0xFFF8F1DC) : homeSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: entry.me ? homeGold : homeBorder),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              entry.unranked ? '—' : '${entry.rank}',
              style: GoogleFonts.barlowCondensed(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: entry.me ? const Color(0xFF8C7018) : homeMutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.barlowCondensed(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: homeInk,
              ),
            ),
          ),
          if (entry.me) ...[
            Text(
              'TOI',
              style: PronoV2Type.kicker.copyWith(
                color: const Color(0xFF8C7018),
                fontSize: 9,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            entry.unranked ? entry.points : '${entry.points} PTS',
            style: GoogleFonts.barlowCondensed(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: homeGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class PronoV2LockedNote extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String body;

  const PronoV2LockedNote({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: homeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_rounded, size: 14, color: homeGold),
              const SizedBox(width: 6),
              Text(eyebrow.toUpperCase(), style: PronoV2Type.kicker.copyWith(color: const Color(0xFF8C7018))),
            ],
          ),
          const SizedBox(height: 6),
          Text(title, style: PronoV2Type.section.copyWith(fontSize: 20)),
          const SizedBox(height: 4),
          Text(body, style: PronoV2Type.meta),
        ],
      ),
    );
  }
}

/// Barème XI inchangé : 9/11 +1, 10/11 +2, 11/11 +3.
class PronoV2XiBareme extends StatelessWidget {
  final String? xpNote;

  const PronoV2XiBareme({super.key, this.xpNote});

  @override
  Widget build(BuildContext context) {
    const cells = [
      ('+1', '9 sur 11'),
      ('+2', '10 sur 11'),
      ('+3', '11 sur 11'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('BARÈME', style: PronoV2Type.kicker.copyWith(color: const Color(0xFF8C7018))),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: homeSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: homeBorder),
                  ),
                  child: Column(
                    children: [
                      Text(
                        cells[i].$1,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          color: const Color(0xFF8C7018),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(cells[i].$2, style: PronoV2Type.kicker),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        if (xpNote != null) ...[
          const SizedBox(height: 8),
          Text(xpNote!, style: PronoV2Type.meta),
        ],
      ],
    );
  }
}

/// Tableau de sélection — carte ivoire, écussons, compteurs de postes.
class PronoV2XiBoard extends StatelessWidget {
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final String value;
  final String note;
  final Map<String, int> counts;
  final double progress;

  const PronoV2XiBoard({
    super.key,
    required this.team1,
    required this.team2,
    this.logo1,
    this.logo2,
    required this.value,
    required this.note,
    required this.counts,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);
    const keys = ['GB', 'DEF', 'MIL', 'ATT'];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: homeGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              DvcrClubCrest(url: logo1, teamName: team1, size: 36),
              Expanded(
                child: Column(
                  children: [
                    Text('TON XI', style: PronoV2Type.kicker.copyWith(color: homeGold)),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: Colors.white,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              DvcrClubCrest(url: logo2, teamName: team2, size: 36),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 4,
              child: Stack(
                children: [
                  ColoredBox(
                    color: Colors.white.withValues(alpha: 0.2),
                    child: const SizedBox.expand(),
                  ),
                  FractionallySizedBox(
                    widthFactor: p,
                    child: const ColoredBox(color: homeGold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final k in keys)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${counts[k] ?? 0}',
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(k, style: PronoV2Type.kicker.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            note,
            textAlign: TextAlign.center,
            style: PronoV2Type.kicker.copyWith(color: homeGold),
          ),
        ],
      ),
    );
  }
}

class PronoV2XiPlayerRow extends StatelessWidget {
  final String number;
  final String name;
  final String position;
  final bool selected;
  final bool dimmed;
  final VoidCallback? onTap;
  final Widget? leading;

  const PronoV2XiPlayerRow({
    super.key,
    required this.number,
    required this.name,
    required this.position,
    required this.selected,
    this.dimmed = false,
    this.onTap,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final ink = dimmed ? homeMutedText : homeInk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Material(
        color: selected ? const Color(0xFFE7F2EC) : homeSurface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? homeGreen : homeBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                leading ??
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: homeBorder),
                        color: Colors.white,
                      ),
                      child: Text(
                        number,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: homeGreen,
                        ),
                      ),
                    ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
                Text(position, style: PronoV2Type.kicker),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? homeGreen : Colors.transparent,
                    border: Border.all(
                      color: selected ? homeGreen : homeBorder,
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
