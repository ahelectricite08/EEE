import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../widgets/dvcr_match_card.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import 'matches_helpers.dart';

/// Bordeaux zone descente — même famille que Coupe / calendrier V2.
const Color rankingRelegation = Color(0xFF8E1B32);

/// Lavis vert — ligne du club suivi.
const Color rankingMyTeamFill = Color(0xFFE4F2EB);

/// Teinte de zone dérivée du rang dans le tableau FFF (pas recalculée).
enum RankingZone {
  champion,
  promotion,
  mid,
  relegation,
}

/// Règles d’affichage des barres de zone — lecture pure du rang reçu.
RankingZone rankingZoneFor({
  required int position,
  required int tableSize,
}) {
  if (position <= 0 || tableSize <= 0) return RankingZone.mid;
  if (position == 1) return RankingZone.champion;
  // Régional 1/2 typique Grand Est : 1 champion, 2–3 montée, 3 dernières descente.
  if (tableSize >= 10) {
    if (position <= 3) return RankingZone.promotion;
    if (position > tableSize - 3) return RankingZone.relegation;
  }
  return RankingZone.mid;
}

Color? rankingZoneBarColor(RankingZone zone) {
  switch (zone) {
    case RankingZone.champion:
      return CalendarTheme.podiumGold;
    case RankingZone.promotion:
      return CalendarTheme.green;
    case RankingZone.relegation:
      return rankingRelegation;
    case RankingZone.mid:
      return null;
  }
}

Color rankingPodiumNumeral(int position) {
  switch (position) {
    case 1:
      return CalendarTheme.podiumGold;
    case 2:
      return CalendarTheme.podiumSilver;
    case 3:
      return CalendarTheme.podiumBronze;
    default:
      return CalendarTheme.textSoft;
  }
}

/// Derniers résultats FFF (`forme` = W/D/L ou V/N/D). Vide si absent.
List<String> rankingFormLetters(String? forme) {
  final raw = (forme ?? '').trim().toUpperCase();
  if (raw.isEmpty) return const [];
  // Alphabet FR (V/N/D) vs EN (W/D/L) — D = défaite en FR, nul en EN.
  final french = raw.contains('V') || raw.contains('N');
  final out = <String>[];
  for (final ch in raw.split('')) {
    switch (ch) {
      case 'W':
      case 'V':
        out.add('V');
      case 'N':
        out.add('N');
      case 'L':
        out.add('D');
      case 'D':
        out.add(french ? 'D' : 'N');
      default:
        break;
    }
  }
  if (out.isEmpty) return const [];
  return out.length <= 5 ? out : out.sublist(out.length - 5);
}

/// 1er, 2e, 5e… — libellé d’affichage, pas un calcul de points.
String rankingPlaceLabel(int pos) {
  if (pos <= 0) return '—';
  if (pos == 1) return '1er';
  return '${pos}e';
}

String rankingDiffLabel(int bf, int bc) {
  final d = bf - bc;
  if (d > 0) return '+$d';
  return '$d';
}

Color rankingDiffColor(int bf, int bc) {
  final d = bf - bc;
  if (d > 0) return CalendarTheme.accent;
  if (d < 0) return CalendarTheme.red;
  return CalendarTheme.textMuted;
}

String? rankingUpdatedCaption(DateTime? updatedAt) {
  if (updatedAt == null) return null;
  final local = updatedAt.toLocal();
  final day = DateFormat('d MMM', 'fr_FR').format(local);
  final time = DateFormat('HH:mm', 'fr_FR').format(local);
  return 'mis à jour le $day · $time';
}

/// Écart pts / rang vers le leader (lu dans le tableau FFF).
String? rankingGapToLeader({
  required RankingTableRow entry,
  required List<RankingTableRow> table,
}) {
  if (table.isEmpty) return null;
  final leader = table.first;
  final pos = int.tryParse(entry.pos) ?? 0;
  if (pos <= 1) return null;
  final gap = leader.pts - entry.pts;
  if (gap <= 0) return 'À égalité du leader';
  return '−$gap pts du leader';
}

/// Écart vers la dernière place de « montée » (rang 3) si hors podium.
String? rankingGapToPromotion({
  required RankingTableRow entry,
  required List<RankingTableRow> table,
}) {
  if (table.length < 3) return null;
  final pos = int.tryParse(entry.pos) ?? 0;
  if (pos <= 0 || pos <= 3) return null;
  final target = table[2];
  final gap = target.pts - entry.pts;
  if (gap <= 0) return 'Dans la zone montée (pts)';
  return '−$gap pts de la montée';
}

/// Ligne tableau — modèle FFF inchangé (jamais recalculé côté UI).
class RankingTableRow {
  final String pos;
  final String team;
  final String? logo;
  final int mj;
  final int v;
  final int n;
  final int d;
  final int bf;
  final int bc;
  final int pts;
  final int journee;
  final String? forme;
  final DateTime? updatedAt;

  const RankingTableRow(
    this.pos,
    this.team,
    this.logo,
    this.mj,
    this.v,
    this.n,
    this.d,
    this.bf,
    this.bc,
    this.pts, {
    this.journee = 0,
    this.forme,
    this.updatedAt,
  });
}

/// « JOURNÉE n » pour tout le monde. L’horodatage « mis à jour le … »
/// n’est ajouté que si [showUpdatedAt] (admin).
Widget? rankingJourneeLabel(
  List<RankingTableRow> entries, {
  bool showUpdatedAt = false,
}) {
  if (entries.isEmpty) return null;
  final maxJournee =
      entries.map((e) => e.journee).reduce((a, b) => a > b ? a : b);
  String? updateCap;
  if (showUpdatedAt) {
    DateTime? latestUpdate;
    for (final e in entries) {
      final u = e.updatedAt;
      if (u == null) continue;
      if (latestUpdate == null || u.isAfter(latestUpdate)) latestUpdate = u;
    }
    updateCap = rankingUpdatedCaption(latestUpdate);
  }
  if (maxJournee <= 0 && updateCap == null) return null;
  return Padding(
    padding: const EdgeInsets.fromLTRB(
      CalendarTheme.gutter,
      0,
      CalendarTheme.gutter,
      10,
    ),
    child: Text(
      [
        if (maxJournee > 0) 'JOURNÉE $maxJournee',
        if (updateCap != null) updateCap,
      ].join(' · '),
      style: CalendarType.kicker.copyWith(color: CalendarTheme.goldDeep),
    ),
  );
}

/// Corps scrollable. [headerSlivers] (bandeau repliable) reste épinglé ;
/// le hero inline n’est dessiné que si [showInlineHero].
Widget rankingTableScrollView({
  required List<RankingTableRow> entries,
  RankingTableRow? favoriteEntry,
  String? favoriteTeam,
  String? Function(RankingTableRow row)? logoFor,
  required EdgeInsets padding,
  ScrollPhysics? physics,
  ScrollController? controller,
  List<Widget> headerSlivers = const [],
  bool showInlineHero = true,
  Widget? emptyPlaceholder,
  bool showUpdatedAt = false,
}) {
  String? logo(RankingTableRow e) => logoFor?.call(e) ?? e.logo;
  final journee = rankingJourneeLabel(entries, showUpdatedAt: showUpdatedAt);

  if (entries.isEmpty) {
    return CustomScrollView(
      controller: controller,
      physics: physics,
      slivers: [
        ...headerSlivers,
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            padding.left,
            8,
            padding.right,
            padding.bottom,
          ),
          sliver: SliverToBoxAdapter(
            child: emptyPlaceholder ?? const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  return CustomScrollView(
    controller: controller,
    physics: physics,
    slivers: [
      ...headerSlivers,
      SliverPadding(
        padding: EdgeInsets.only(
          top: padding.top,
          left: padding.left,
          right: padding.right,
        ),
        sliver: SliverList(
          delegate: SliverChildListDelegate([
            if (showInlineHero &&
                favoriteEntry != null &&
                favoriteTeam != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CalendarTheme.gutter,
                  4,
                  CalendarTheme.gutter,
                  12,
                ),
                child: RankingFavoriteHero(
                  entry: favoriteEntry,
                  favoriteTeam: favoriteTeam,
                  resolvedLogo: logo(favoriteEntry),
                  table: entries,
                ),
              ),
            if (journee != null) journee,
          ]),
        ),
      ),
      SliverPersistentHeader(
        pinned: true,
        delegate: _RankingHeaderDelegate(),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          6,
          padding.right,
          padding.bottom,
        ),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final mine = teamMatchesPreference(entries[i].team, favoriteTeam);
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  CalendarTheme.gutter,
                  0,
                  CalendarTheme.gutter,
                  6,
                ),
                child: RankingRowCard(
                  key: mine ? const Key('ranking-my-team') : null,
                  entry: entries[i],
                  position: i + 1,
                  tableSize: entries.length,
                  favoriteTeam: favoriteTeam,
                  resolvedLogo: logo(entries[i]),
                ),
              );
            },
            childCount: entries.length,
          ),
        ),
      ),
    ],
  );
}

/// Liste plate (tests / aperçus sans sticky).
List<Widget> rankingTableChildren(
  List<RankingTableRow> entries, {
  RankingTableRow? favoriteEntry,
  String? favoriteTeam,
  String? Function(RankingTableRow row)? logoFor,
  bool showUpdatedAt = false,
}) {
  String? logo(RankingTableRow e) => logoFor?.call(e) ?? e.logo;
  final journee = rankingJourneeLabel(entries, showUpdatedAt: showUpdatedAt);
  return [
    if (favoriteEntry != null && favoriteTeam != null)
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CalendarTheme.gutter,
          4,
          CalendarTheme.gutter,
          12,
        ),
        child: RankingFavoriteHero(
          entry: favoriteEntry,
          favoriteTeam: favoriteTeam,
          resolvedLogo: logo(favoriteEntry),
          table: entries,
        ),
      ),
    if (journee != null) journee,
    const RankingColumnHeader(),
    const SizedBox(height: 6),
    for (var i = 0; i < entries.length; i++)
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CalendarTheme.gutter,
          0,
          CalendarTheme.gutter,
          6,
        ),
        child: RankingRowCard(
          key: teamMatchesPreference(entries[i].team, favoriteTeam)
              ? const Key('ranking-my-team')
              : null,
          entry: entries[i],
          position: i + 1,
          tableSize: entries.length,
          favoriteTeam: favoriteTeam,
          resolvedLogo: logo(entries[i]),
        ),
      ),
  ];
}

class _RankingHeaderDelegate extends SliverPersistentHeaderDelegate {
  static const double _h = 40;

  @override
  double get minExtent => _h;

  @override
  double get maxExtent => _h;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return const SizedBox(
      height: _h,
      child: ColoredBox(
        color: CalendarTheme.scaffold,
        child: Align(
          alignment: Alignment.center,
          child: RankingColumnHeader(),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _RankingHeaderDelegate oldDelegate) => false;
}

class RankingFavoriteHero extends StatelessWidget {
  final RankingTableRow entry;
  final String favoriteTeam;
  final String? resolvedLogo;
  final List<RankingTableRow> table;

  const RankingFavoriteHero({
    super.key,
    required this.entry,
    required this.favoriteTeam,
    required this.resolvedLogo,
    required this.table,
  });

  @override
  Widget build(BuildContext context) {
    final diff = entry.bf - entry.bc;
    final pos = int.tryParse(entry.pos) ?? 0;
    final form = rankingFormLetters(entry.forme);
    final gapLeader = rankingGapToLeader(entry: entry, table: table);
    final gapPromo = rankingGapToPromotion(entry: entry, table: table);
    final gaps = [
      if (gapLeader != null) gapLeader,
      if (gapPromo != null) gapPromo,
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: CalendarTheme.surface,
        borderRadius: BorderRadius.circular(CalendarTheme.paperRadius),
        border: Border.all(color: CalendarTheme.green.withValues(alpha: 0.22)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CalendarTheme.paperRadius),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: CalendarTheme.gold),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MON ÉQUIPE',
                        style: CalendarType.kicker.copyWith(
                          color: CalendarTheme.goldDeep,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            rankingPlaceLabel(pos),
                            style: CalendarType.display.copyWith(
                              fontSize: 48,
                              color: CalendarTheme.goldDeep,
                              height: 0.88,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  favoriteTeam,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: CalendarType.title.copyWith(
                                    fontSize: 20,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${entry.pts} pts · ${entry.mj} MJ',
                                  style: CalendarType.caption,
                                ),
                                if (form.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  RankingFormPills(letters: form),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          DvcrClubCrest(
                            url: resolvedLogo,
                            teamName: entry.team,
                            size: 48,
                          ),
                        ],
                      ),
                      if (gaps.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          gaps.join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CalendarType.meta.copyWith(
                            color: CalendarTheme.textSoft,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          RankingHeroStat(value: '${entry.v}', label: 'V'),
                          _heroDivider(),
                          RankingHeroStat(value: '${entry.n}', label: 'N'),
                          _heroDivider(),
                          RankingHeroStat(value: '${entry.d}', label: 'D'),
                          _heroDivider(),
                          RankingHeroStat(
                            value: '${diff > 0 ? '+' : ''}$diff',
                            label: 'DIFF',
                            valueColor: rankingDiffColor(entry.bf, entry.bc),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: CalendarTheme.hairline,
    );
  }
}

class RankingHeroStat extends StatelessWidget {
  final String value;
  final String label;
  final Color? valueColor;

  const RankingHeroStat({
    super.key,
    required this.value,
    required this.label,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: CalendarType.stat.copyWith(
              fontSize: 22,
              color: valueColor ?? CalendarTheme.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: CalendarType.kicker.copyWith(fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class RankingFormPills extends StatelessWidget {
  final List<String> letters;

  const RankingFormPills({super.key, required this.letters});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < letters.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          _pill(letters[i]),
        ],
      ],
    );
  }

  Widget _pill(String letter) {
    final Color bg;
    switch (letter) {
      case 'V':
        bg = CalendarTheme.green;
      case 'N':
        bg = CalendarTheme.textSoft;
      default:
        bg = rankingRelegation;
    }
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        letter,
        style: CalendarType.kicker.copyWith(
          color: Colors.white,
          fontSize: 9,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class RankingColumnHeader extends StatelessWidget {
  const RankingColumnHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CalendarTheme.gutter),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CalendarTheme.surfaceMuted.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text('#', style: _label()),
              ),
              const SizedBox(width: 28),
              Expanded(child: Text('CLUB', style: _label(ink: true))),
              _col('MJ'),
              _col('V'),
              _col('N'),
              _col('D'),
              _col('DIFF', width: 34),
              _col('PTS', width: 34, ink: true),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _label({bool ink = false}) => CalendarType.kicker.copyWith(
        fontSize: 9,
        letterSpacing: 1.1,
        color: ink ? CalendarTheme.text : CalendarTheme.textSoft,
      );

  Widget _col(String t, {double width = 26, bool ink = false}) {
    return SizedBox(
      width: width,
      child: Text(
        t,
        textAlign: TextAlign.center,
        style: _label(ink: ink),
      ),
    );
  }
}

class RankingRowCard extends StatelessWidget {
  final RankingTableRow entry;
  final int position;
  final int tableSize;
  final String? favoriteTeam;
  final String? resolvedLogo;

  const RankingRowCard({
    super.key,
    required this.entry,
    required this.position,
    required this.tableSize,
    required this.resolvedLogo,
    this.favoriteTeam,
  });

  @override
  Widget build(BuildContext context) {
    final isFavorite = teamMatchesPreference(entry.team, favoriteTeam);
    final isSedan = isSedanTeam(entry.team);
    final isHighlighted = isFavorite || (favoriteTeam == null && isSedan);
    final zone = rankingZoneFor(position: position, tableSize: tableSize);
    final zoneBar = rankingZoneBarColor(zone);
    final rankColor = isHighlighted
        ? CalendarTheme.accent
        : (position <= 3
            ? rankingPodiumNumeral(position)
            : CalendarTheme.textSoft);
    final paper = isHighlighted ? rankingMyTeamFill : CalendarTheme.surface;
    final stroke = isHighlighted
        ? CalendarTheme.green.withValues(alpha: 0.45)
        : CalendarTheme.hairline;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (zoneBar != null || isHighlighted)
                Container(
                  width: 3.5,
                  color: isHighlighted
                      ? CalendarTheme.green
                      : zoneBar,
                )
              else
                const SizedBox(width: 3.5),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$position',
                          style: CalendarType.rank.copyWith(
                            fontSize: 18,
                            color: rankColor,
                          ),
                        ),
                      ),
                      DvcrClubCrest(
                        url: resolvedLogo,
                        teamName: entry.team,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.team,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CalendarType.fixture.copyWith(
                            fontSize: 14,
                            height: 1.1,
                            color: CalendarTheme.text,
                          ),
                        ),
                      ),
                      _stat('${entry.mj}'),
                      _stat('${entry.v}'),
                      _stat('${entry.n}'),
                      _stat('${entry.d}'),
                      _stat(
                        rankingDiffLabel(entry.bf, entry.bc),
                        width: 34,
                        color: rankingDiffColor(entry.bf, entry.bc),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text(
                          '${entry.pts}',
                          textAlign: TextAlign.center,
                          style: CalendarType.rank.copyWith(
                            fontSize: 17,
                            color: isHighlighted
                                ? CalendarTheme.accent
                                : CalendarTheme.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String value, {double width = 26, Color? color}) {
    return SizedBox(
      width: width,
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: CalendarType.meta.copyWith(
          fontSize: 11,
          color: color ?? CalendarTheme.textMuted,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
