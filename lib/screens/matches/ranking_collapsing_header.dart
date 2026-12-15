import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../widgets/dvcr_match_card.dart';
import '../../widgets/dvcr_skinned_tab.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import 'matches_division_bar.dart';
import 'ranking_table_ui.dart';

const Key rankingHeaderExpandedKey = Key('ranking-header-expanded');
const Key rankingHeaderCollapsedKey = Key('ranking-header-collapsed');
const Key rankingSeasonChipKey = Key('ranking-season-chip');

/// Hauteurs du bandeau classement (déployé → compact).
abstract final class RankingChromeMetrics {
  static const padTop = 6.0;
  static const padBottom = 4.0;
  static const titleMax = 62.0;
  static const titleMin = 44.0;
  static const heroMax = 214.0;
  static const tabsMax = 46.0;
  static const tabsMin = 34.0;
  static const mineChip = 30.0;

  static double titleH(double t) => _lerp(titleMax, titleMin, t);

  static double tabsH(double t, {bool showTabs = true}) =>
      showTabs ? _lerp(tabsMax, tabsMin, t) : 0;

  static double heroH(bool hero, double t) => hero ? _lerp(heroMax, 0, t) : 0;

  static double mineH(bool hero, double t) =>
      hero ? _lerp(0, mineChip, t) : 0;

  static double extent(bool hero, double t, {bool showTabs = true}) =>
      padTop +
      titleH(t) +
      heroH(hero, t) +
      mineH(hero, t) +
      tabsH(t, showTabs: showTabs) +
      padBottom;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

/// Données du bandeau (titre, saison, onglets, hero).
class RankingScrollChrome {
  final String leagueLabel;
  final MatchesFffDivision division;
  final ValueChanged<MatchesFffDivision> onDivisionChanged;
  final bool showDivisionSwitcher;
  final String seasonLabel;
  final List<String> seasons;
  final ValueChanged<String>? onSeasonSelected;
  final Widget? trailing;
  final RankingTableRow? favoriteEntry;
  final String? favoriteTeam;
  final String? favoriteLogo;
  final List<RankingTableRow> table;

  const RankingScrollChrome({
    required this.leagueLabel,
    required this.division,
    required this.onDivisionChanged,
    required this.seasonLabel,
    this.showDivisionSwitcher = true,
    this.seasons = const [],
    this.onSeasonSelected,
    this.trailing,
    this.favoriteEntry,
    this.favoriteTeam,
    this.favoriteLogo,
    this.table = const [],
  });

  bool get hasHero =>
      favoriteEntry != null && (favoriteTeam ?? '').trim().isNotEmpty;
}

Widget rankingCollapsingHeaderSliver(RankingScrollChrome chrome) {
  return SliverPersistentHeader(
    pinned: true,
    delegate: _RankingChromeDelegate(chrome),
  );
}

class _RankingChromeDelegate extends SliverPersistentHeaderDelegate {
  final RankingScrollChrome chrome;

  _RankingChromeDelegate(this.chrome);

  @override
  double get maxExtent => RankingChromeMetrics.extent(
        chrome.hasHero,
        0,
        showTabs: chrome.showDivisionSwitcher,
      );

  @override
  double get minExtent => RankingChromeMetrics.extent(
        chrome.hasHero,
        1,
        showTabs: chrome.showDivisionSwitcher,
      );

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final span = (maxExtent - minExtent).clamp(1.0, double.infinity);
    final t = (shrinkOffset / span).clamp(0.0, 1.0);
    final current =
        (maxExtent - shrinkOffset).clamp(minExtent, maxExtent);
    return _RankingChromeBody(
      chrome: chrome,
      t: t,
      height: current,
      showHairline: overlapsContent || t > 0.04,
    );
  }

  @override
  bool shouldRebuild(covariant _RankingChromeDelegate oldDelegate) => true;
}

class _RankingChromeBody extends StatelessWidget {
  final RankingScrollChrome chrome;
  final double t;
  final double height;
  final bool showHairline;

  const _RankingChromeBody({
    required this.chrome,
    required this.t,
    required this.height,
    required this.showHairline,
  });

  @override
  Widget build(BuildContext context) {
    final hero = chrome.hasHero;
    final showTabs = chrome.showDivisionSwitcher;
    final titleH = RankingChromeMetrics.titleH(t);
    final tabsH = RankingChromeMetrics.tabsH(t, showTabs: showTabs);
    final mineH = RankingChromeMetrics.mineH(hero, t);
    final heroSpace = (height -
            RankingChromeMetrics.padTop -
            RankingChromeMetrics.padBottom -
            titleH -
            mineH -
            tabsH)
        .clamp(0.0, RankingChromeMetrics.heroMax);
    final showHero = hero && t < 0.92 && heroSpace > 20;
    final showMine = hero && t > 0.62 && mineH > 12;

    return SizedBox(
      height: height,
      child: ColoredBox(
        color: CalendarTheme.scaffold,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(
                top: RankingChromeMetrics.padTop,
                bottom: RankingChromeMetrics.padBottom,
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: titleH,
                    child: _TitleRow(chrome: chrome, t: t),
                  ),
                  if (heroSpace > 0)
                    SizedBox(
                      height: heroSpace,
                      child: showHero
                          ? _HeroSlot(chrome: chrome)
                          : const SizedBox.shrink(),
                    ),
                  if (mineH > 0)
                    SizedBox(
                      height: mineH,
                      child: showMine
                          ? _MineChip(chrome: chrome)
                          : const SizedBox.shrink(),
                    ),
                  if (showTabs)
                    SizedBox(
                      height: tabsH,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CalendarTheme.gutter,
                        ),
                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: _RankingDivisionTabs(
                              division: chrome.division,
                              onChanged: chrome.onDivisionChanged,
                              dense: t > 0.55,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (showHairline)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ColoredBox(
                  color: CalendarTheme.hairline,
                  child: SizedBox(height: 1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  final RankingScrollChrome chrome;
  final double t;

  const _TitleRow({required this.chrome, required this.t});

  @override
  Widget build(BuildContext context) {
    final showExpanded = t < 0.88;
    final showCollapsed = t > 0.38;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CalendarTheme.gutter),
      child: Row(
        crossAxisAlignment:
            t < 0.45 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: t < 0.45 ? 6 : 0),
            child: Container(width: 16, height: 3, color: CalendarTheme.gold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: constraints.maxWidth,
                    maxWidth: constraints.maxWidth,
                    minHeight: 0,
                    maxHeight: 80,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        if (showExpanded)
                          Opacity(
                            opacity: (1 - t / 0.75).clamp(0.0, 1.0),
                            child: _ExpandedTitle(
                              leagueLabel: chrome.leagueLabel,
                            ),
                          ),
                        if (showCollapsed)
                          Opacity(
                            opacity: ((t - 0.38) / 0.5).clamp(0.0, 1.0),
                            child: _CollapsedTitle(division: chrome.division),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 6),
          RankingSeasonChip(
            season: chrome.seasonLabel,
            seasons: chrome.seasons,
            onSelected: chrome.onSeasonSelected,
          ),
          if (chrome.trailing != null) ...[
            const SizedBox(width: 6),
            chrome.trailing!,
          ],
        ],
      ),
    );
  }
}

class _ExpandedTitle extends StatelessWidget {
  final String leagueLabel;

  const _ExpandedTitle({required this.leagueLabel});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: rankingHeaderExpandedKey,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CLASSEMENT',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CalendarType.kicker.copyWith(color: CalendarTheme.text),
        ),
        const SizedBox(height: 2),
        Text(
          leagueLabel,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: CalendarType.title,
        ),
      ],
    );
  }
}

class _CollapsedTitle extends StatelessWidget {
  final MatchesFffDivision division;

  const _CollapsedTitle({required this.division});

  @override
  Widget build(BuildContext context) {
    final short = division == MatchesFffDivision.r2 ? 'R2' : 'R1';
    return FittedBox(
      key: rankingHeaderCollapsedKey,
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        'CLASSEMENT · $short',
        maxLines: 1,
        style: CalendarType.title.copyWith(fontSize: 17, height: 1),
      ),
    );
  }
}

class _HeroSlot extends StatelessWidget {
  final RankingScrollChrome chrome;

  const _HeroSlot({required this.chrome});

  @override
  Widget build(BuildContext context) {
    final entry = chrome.favoriteEntry!;
    final team = chrome.favoriteTeam!;
    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: 0,
            maxHeight: 360,
            minWidth: constraints.maxWidth,
            maxWidth: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CalendarTheme.gutter,
                2,
                CalendarTheme.gutter,
                8,
              ),
              child: RankingFavoriteHero(
                entry: entry,
                favoriteTeam: team,
                resolvedLogo: chrome.favoriteLogo,
                table: chrome.table,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MineChip extends StatelessWidget {
  final RankingScrollChrome chrome;

  const _MineChip({required this.chrome});

  @override
  Widget build(BuildContext context) {
    final entry = chrome.favoriteEntry!;
    final pos = int.tryParse(entry.pos) ?? 0;
    final label = '${rankingPlaceLabel(pos)} · ${entry.pts} pts';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CalendarTheme.gutter,
        0,
        CalendarTheme.gutter,
        2,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: rankingMyTeamFill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: CalendarTheme.green.withValues(alpha: 0.35),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DvcrClubCrest(
                  url: chrome.favoriteLogo,
                  teamName: entry.team,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: CalendarType.rank.copyWith(
                    fontSize: 14,
                    color: CalendarTheme.green,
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

/// Chip « 2026-2027 ▾ » — saisons fournies par [RankingSeasonService].
class RankingSeasonChip extends StatelessWidget {
  final String season;
  final List<String> seasons;
  final ValueChanged<String>? onSelected;

  const RankingSeasonChip({
    super.key,
    required this.season,
    this.seasons = const [],
    this.onSelected,
  });

  bool get _canPick => seasons.length > 1;

  @override
  Widget build(BuildContext context) {
    final label = season.trim().isEmpty ? '…' : season.trim();
    return Material(
      key: rankingSeasonChipKey,
      color: CalendarTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: CalendarTheme.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _canPick ? () => _open(context) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: CalendarType.meta.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CalendarTheme.text,
                ),
              ),
              if (_canPick) ...[
                const SizedBox(width: 1),
                const Icon(
                  Icons.expand_more_rounded,
                  size: 16,
                  color: CalendarTheme.textMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || overlay == null) return;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
    final rect = RelativeRect.fromRect(
      origin & box.size,
      Offset.zero & overlay.size,
    );
    final picked = await showMenu<String>(
      context: context,
      position: rect,
      color: CalendarTheme.surface,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: [
        for (final s in seasons)
          PopupMenuItem<String>(
            value: s,
            height: 42,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s,
                  style: CalendarType.label.copyWith(
                    color: s == season.trim()
                        ? CalendarTheme.green
                        : CalendarTheme.text,
                  ),
                ),
                if (s == season.trim()) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: CalendarTheme.green,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
    if (picked != null && picked != season.trim()) onSelected?.call(picked);
  }
}

class _RankingDivisionTabs extends StatelessWidget {
  final MatchesFffDivision division;
  final ValueChanged<MatchesFffDivision> onChanged;
  final bool dense;

  const _RankingDivisionTabs({
    required this.division,
    required this.onChanged,
    required this.dense,
  });

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.barlowCondensed(
      fontSize: dense ? 13 : 16,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.35,
      height: 1,
    );
    final r1 = DvcrTabSkin(
      color: CalendarTheme.green,
      label: 'RÉGIONAL 1',
      icon: dense ? null : Icons.shield_rounded,
      style: style,
    );
    final r2 = DvcrTabSkin(
      color: CalendarTheme.goldDeep,
      label: 'RÉGIONAL 2',
      icon: dense ? null : Icons.emoji_events_outlined,
      iconColor: CalendarTheme.gold,
      style: style,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        children: [
          DvcrSkinnedTab(
            skin: r1,
            selected: division == MatchesFffDivision.r1,
            onTap: () => onChanged(MatchesFffDivision.r1),
            semanticLabel: 'Régional 1',
          ),
          SizedBox(width: dense ? 16 : 20),
          DvcrSkinnedTab(
            skin: r2,
            selected: division == MatchesFffDivision.r2,
            onTap: () => onChanged(MatchesFffDivision.r2),
            semanticLabel: 'Régional 2',
          ),
        ],
      ),
    );
  }
}
