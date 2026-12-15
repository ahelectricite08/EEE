import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/home/domain/home_week_sheet.dart';
import '../../models/season_palmares.dart';
import '../../widgets/dvcr_match_card.dart';
import '../../widgets/dvcr_network_image.dart';
import '../../widgets/dvcr_skinned_tab.dart';
import '../../widgets/xi_mini_pitch.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/v2/calendar_v2_style.dart';
import 'matches_helpers.dart';

TextStyle _condensed(
  double size, {
  Color color = CalendarTheme.ink,
  FontWeight weight = FontWeight.w900,
  double h = 1,
}) =>
    GoogleFonts.barlowCondensed(
      fontSize: size,
      fontWeight: weight,
      height: h,
      letterSpacing: -0.2,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

TextStyle _inter(
  double size, {
  Color color = CalendarTheme.textMuted,
  FontWeight weight = FontWeight.w600,
}) =>
    GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.2,
    );

Color _scopeColor(SeasonRecapScope scope) => switch (scope) {
      SeasonRecapScope.r1 => CalendarV2Palette.r1,
      SeasonRecapScope.r2 => CalendarV2Palette.r2,
      SeasonRecapScope.cups => CalendarV2Palette.coupe,
    };

/// Bandeau d’onglets stylisés R1 / R2 / Coupes.
class MatchesRecapScopeStrip extends StatelessWidget {
  const MatchesRecapScopeStrip({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final SeasonRecapScope selected;
  final ValueChanged<SeasonRecapScope> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: CalendarTheme.gutter),
        children: [
          for (final scope in SeasonRecapScope.values)
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: DvcrSkinnedTab(
                selected: scope == selected,
                onTap: () => onSelected(scope),
                skin: DvcrTabSkin(
                  color: _scopeColor(scope),
                  label: scope.label,
                  skew: -0.12,
                  icon: scope == SeasonRecapScope.cups
                      ? Icons.emoji_events_rounded
                      : Icons.shield_rounded,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Carte hero « Homme du match » (leader du classement HDM).
class MatchesRecapMotmHero extends StatelessWidget {
  const MatchesRecapMotmHero({
    super.key,
    required this.leader,
    required this.scope,
    required this.seasonLabel,
  });

  final HdmPlayerTally leader;
  final SeasonRecapScope scope;
  final String seasonLabel;

  @override
  Widget build(BuildContext context) {
    final accent = _scopeColor(scope);
    final times = leader.count == 1 ? '1 titre' : '${leader.count} titres';
    return Container(
      decoration: BoxDecoration(
        color: CalendarTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'HOMME DU MATCH',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        _inter(10, color: Colors.white, weight: FontWeight.w800)
                            .copyWith(letterSpacing: 0.8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'SAISON $seasonLabel',
                style: _inter(10, weight: FontWeight.w700)
                    .copyWith(letterSpacing: 0.4),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _PlayerAvatar(
                name: leader.name,
                photoUrl: leader.photoUrl,
                crestUrl: leader.crestUrl,
                clubName: leader.clubName,
                size: 64,
                ring: accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leader.name.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _condensed(24, h: 1.05),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$times · ${scope.longLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _inter(13, color: accent, weight: FontWeight.w700),
                    ),
                    if (leader.matches.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Dernier : ${leader.matches.first.fixtureLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _inter(12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${leader.count}',
                style: _condensed(36, color: accent, h: 0.95),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Carte moyenne des notes du match pour le scope.
class MatchesRecapNoteBanner extends StatelessWidget {
  const MatchesRecapNoteBanner({super.key, required this.palmares});

  final SeasonPalmares palmares;

  @override
  Widget build(BuildContext context) {
    final has = palmares.averageNote != null;
    return Container(
      decoration: BoxDecoration(
        color: CalendarTheme.sedanPaper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CalendarTheme.hairline),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NOTE DU MATCH',
                  style: _inter(10, weight: FontWeight.w800)
                      .copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  has
                      ? (palmares.ratedMatchCount == 1
                          ? '1 match noté · ${palmares.scope.longLabel}'
                          : '${palmares.ratedMatchCount} matchs notés · ${palmares.scope.longLabel}')
                      : 'Pas encore de note sur ${palmares.scope.longLabel}.',
                  style: _inter(12),
                ),
              ],
            ),
          ),
          Text(
            has ? palmares.averageNoteLabel : '—',
            style: _condensed(
              34,
              color: has ? CalendarTheme.green : CalendarTheme.textSoft,
            ),
          ),
          if (has)
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 4),
              child: Text('/10', style: _inter(12, weight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

/// Classement podium + liste (buteurs, HDM, cartons…).
class MatchesRecapLeaderboard extends StatelessWidget {
  const MatchesRecapLeaderboard({
    super.key,
    required this.title,
    required this.rows,
    this.unitSingular = 'fois',
    this.unitPlural = 'fois',
    this.accent,
    this.emptyHint,
  });

  final String title;
  final List<
      ({
        String name,
        int count,
        String? photoUrl,
        String? crestUrl,
        String? clubName,
      })> rows;
  final String unitSingular;
  final String unitPlural;
  final Color? accent;
  final String? emptyHint;

  factory MatchesRecapLeaderboard.fromHdm({
    required List<HdmPlayerTally> hdm,
    Color? accent,
  }) =>
      MatchesRecapLeaderboard(
        title: 'Hommes du match',
        accent: accent,
        rows: [
          for (final r in hdm)
            (
              name: r.name,
              count: r.count,
              photoUrl: r.photoUrl,
              crestUrl: r.crestUrl,
              clubName: r.clubName,
            ),
        ],
        emptyHint: 'Personne n’a encore été Homme du match.',
      );

  factory MatchesRecapLeaderboard.fromStats({
    required String title,
    required List<PlayerStatTally> stats,
    Color? accent,
    String unitSingular = '',
    String unitPlural = '',
    String? emptyHint,
  }) =>
      MatchesRecapLeaderboard(
        title: title,
        accent: accent,
        unitSingular: unitSingular,
        unitPlural: unitPlural,
        emptyHint: emptyHint,
        rows: [
          for (final r in stats)
            (
              name: r.name,
              count: r.count,
              photoUrl: r.photoUrl,
              crestUrl: r.crestUrl,
              clubName: r.clubName,
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final color = accent ?? CalendarTheme.green;
    if (rows.isEmpty) {
      return _SectionShell(
        title: title,
        child: Text(
          emptyHint ?? 'Aucune donnée stockée pour l’instant.',
          style: _inter(13),
        ),
      );
    }

    final top = rows.take(3).toList();
    final rest = rows.skip(3).toList();

    return _SectionShell(
      title: title,
      countLabel: '${rows.length}',
      child: Column(
        children: [
          if (top.isNotEmpty) _PodiumRow(top: top, accent: color),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < rest.length; i++)
              _RankTile(
                rank: i + 4,
                name: rest[i].name,
                count: rest[i].count,
                photoUrl: rest[i].photoUrl,
                crestUrl: rest[i].crestUrl,
                clubName: rest[i].clubName,
                unit: rest[i].count == 1 ? unitSingular : unitPlural,
                accent: color,
              ),
          ],
        ],
      ),
    );
  }
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({required this.top, required this.accent});

  final List<
      ({
        String name,
        int count,
        String? photoUrl,
        String? crestUrl,
        String? clubName,
      })> top;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    // Ordre visuel : 2e — 1er — 3e
    Widget slot(int index, double size) {
      if (index >= top.length) return const SizedBox.shrink();
      final row = top[index];
      final rank = index + 1;
      final medal = switch (rank) {
        1 => CalendarTheme.podiumGold,
        2 => CalendarTheme.podiumSilver,
        _ => CalendarTheme.podiumBronze,
      };
      return Expanded(
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _PlayerAvatar(
                  name: row.name,
                  photoUrl: row.photoUrl,
                  crestUrl: row.crestUrl,
                  clubName: row.clubName,
                  size: size,
                  ring: medal,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: medal,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      '$rank',
                      style: _condensed(12, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              row.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _inter(
                12,
                color: CalendarTheme.ink,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${row.count}',
              style: _condensed(
                rank == 1 ? 22 : 18,
                color: accent,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        slot(1, 52),
        slot(0, 64),
        slot(2, 52),
      ],
    );
  }
}

class _RankTile extends StatelessWidget {
  const _RankTile({
    required this.rank,
    required this.name,
    required this.count,
    required this.unit,
    required this.accent,
    this.photoUrl,
    this.crestUrl,
    this.clubName,
  });

  final int rank;
  final String name;
  final int count;
  final String unit;
  final Color accent;
  final String? photoUrl;
  final String? crestUrl;
  final String? clubName;

  @override
  Widget build(BuildContext context) {
    final label = unit.isEmpty ? '$count' : '$count $unit';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style: _condensed(18, color: CalendarTheme.textSoft),
            ),
          ),
          _PlayerAvatar(
            name: name,
            photoUrl: photoUrl,
            crestUrl: crestUrl,
            clubName: clubName,
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _inter(14, color: CalendarTheme.ink, weight: FontWeight.w700),
            ),
          ),
          Text(label, style: _inter(13, color: accent, weight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Carte récap d’un match (score, HDM, buteurs) — style DvcrMatchCard.
class MatchesRecapMatchCard extends StatelessWidget {
  const MatchesRecapMatchCard({super.key, required this.row});

  final MatchRecapRow row;

  @override
  Widget build(BuildContext context) {
    final sedanHome = SeasonPalmares.isSedanName(row.team1);
    final data = DvcrMatchCardData(
      categoryLabel: recapCompetitionLabel(row.competition),
      categoryColor: _toneColor(row.competition),
      categoryIcon: Icons.sports_soccer_rounded,
      dateLabel: shortDateLabel(row.date).toUpperCase(),
      kicker: 'TERMINÉ',
      phase: HomeMatchPhase.result,
      hour: '',
      scoreHome: row.scoreHome,
      scoreAway: row.scoreAway,
      team1: row.team1,
      team2: row.team2,
      logo1: row.logo1,
      logo2: row.logo2,
      subline: row.hdmName == null ? null : 'HDM · ${row.hdmName}',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DvcrMatchCard(data: data, compact: true),
        if (row.hdmName != null ||
            row.sedanScorers.isNotEmpty ||
            row.note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (row.hdmName != null)
                  _Chip(
                    icon: Icons.star_rounded,
                    label: row.hdmName!,
                    color: CalendarTheme.goldDeep,
                  ),
                for (final scorer in row.sedanScorers)
                  _Chip(
                    icon: Icons.sports_soccer_rounded,
                    label: scorer,
                    color: sedanHome || SeasonPalmares.isSedanName(row.team2)
                        ? CalendarTheme.green
                        : CalendarTheme.textMuted,
                  ),
                if (row.note != null)
                  _Chip(
                    icon: Icons.grade_rounded,
                    label: SeasonPalmares.formatClubNote(row.note!),
                    color: CalendarTheme.greenBright,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Color _toneColor(String competition) {
    final c = competition.toLowerCase();
    if (c.contains('régional 2') || c.contains('regional 2') || c.contains('r2')) {
      return CalendarV2Palette.r2;
    }
    if (c.contains('coupe') || c.contains('barrage')) {
      return CalendarV2Palette.coupe;
    }
    return CalendarV2Palette.r1;
  }
}

String recapCompetitionLabel(String competition) {
  final raw = competition.trim();
  if (raw.isEmpty || raw.toLowerCase() == 'championnat') return 'Régional 1';
  return raw;
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                softWrap: true,
                style: _inter(12, color: color, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Initiales de secours : le numéro de maillot ne compte pas (« 28 Masson » → M, pas 2).
String recapAvatarInitials(String name) {
  var raw = name.trim().replaceFirst(RegExp(r'^\d{1,3}\s+'), '');
  raw = raw.replaceAll(RegExp(r'\s*\(\d+\)\s*$'), '');
  final parts = raw
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty && !RegExp(r'^\d+$').hasMatch(p))
      .toList();
  if (parts.isEmpty) return '?';
  String letter(String word) {
    final cleaned = word.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), '');
    if (cleaned.isEmpty) return '';
    return cleaned[0].toUpperCase();
  }

  if (parts.length == 1) {
    final w = parts.first.toUpperCase().replaceAll(RegExp(r'[^A-ZÀ-Ÿ]'), '');
    if (w.isEmpty) return '?';
    return w.length <= 2 ? w : w.substring(0, 2);
  }
  final out = '${letter(parts.first)}${letter(parts.last)}';
  return out.isEmpty ? '?' : out;
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({
    required this.name,
    this.photoUrl,
    this.crestUrl,
    this.clubName,
    this.size = 48,
    this.ring,
  });

  final String name;
  final String? photoUrl;
  final String? crestUrl;
  final String? clubName;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final initials = recapAvatarInitials(name);
    final border = ring ?? CalendarTheme.border;
    final initialsFallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CalendarTheme.surfaceMuted,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 2),
      ),
      child: Text(
        initials,
        style: _condensed(size * 0.32, color: CalendarTheme.green),
      ),
    );
    final club = clubName?.trim() ?? '';
    final crest = crestUrl?.trim() ?? '';
    Widget crestFallback() {
      if (crest.isEmpty && club.isEmpty) return initialsFallback;
      return DvcrClubCrest(
        url: crest.isEmpty ? null : crest,
        teamName: club.isEmpty ? 'CS Sedan Ardennes' : club,
        size: size,
      );
    }

    final url = photoUrl?.trim() ?? '';
    if (url.isEmpty) return crestFallback();

    // Même pipeline que [SedanPlayerFace] : fond studio CSSA + zoom + ClipOval
    // (les portraits cs-sedan ont un cadre carré baked-in).
    const ringW = 2.5;
    final inner = (size - ringW * 2).clamp(8.0, size);
    final photoExtent = inner * kSedanPortraitCropZoom;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: border, width: ringW),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140A1C18),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipOval(
        clipBehavior: Clip.hardEdge,
        child: ColoredBox(
          color: kSedanPortraitStudioFill,
          child: OverflowBox(
            maxWidth: photoExtent,
            maxHeight: photoExtent,
            alignment: Alignment.center,
            child: DvcrNetworkImage(
              url,
              fit: BoxFit.cover,
              width: photoExtent,
              height: photoExtent,
              cacheWidth: dvcrImageCacheWidth(context, photoExtent),
              errorBuilder: (_, __, ___) => crestFallback(),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionShell extends StatelessWidget {
  const _SectionShell({
    required this.title,
    required this.child,
    this.countLabel,
  });

  final String title;
  final Widget child;
  final String? countLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: CalendarTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CalendarTheme.hairline),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: _condensed(18).copyWith(letterSpacing: 0.6),
                ),
              ),
              if (countLabel != null)
                Text(countLabel!, style: _inter(12, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
