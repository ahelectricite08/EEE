import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../features/home/presentation/widgets/home_palette.dart';
import '../features/home/presentation/widgets/home_theme.dart';
import '../models/match_model.dart';
import '../models/match_stats_schema.dart';
import '../navigation/main_shell_insets.dart';
import '../screens/matches/matches_helpers.dart';
import '../services/live_state_service.dart';
import 'dvcr_match_card.dart' show DvcrClubCrest;

/// Feuille publique : stats live déjà saisies (lecture seule).
///
/// L’éditeur staff (Mode attente, Stats | Compo) reste [showLiveStatsBottomSheet].
void showLivePublicStatsSheet(BuildContext context, {String? matchId}) {
  final id = matchId?.trim() ?? '';
  showDvcrModalBottomSheet<void>(
    context: context,
    backgroundColor: homeBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final maxH = MediaQuery.sizeOf(ctx).height * 0.92;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: _LivePublicStatsLoader(matchId: id.isEmpty ? null : id),
      );
    },
  );
}

class _LivePublicStatsLoader extends StatelessWidget {
  final String? matchId;

  const _LivePublicStatsLoader({this.matchId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: LiveStateService.watchCurrentSnapshots(),
      builder: (context, liveSnap) {
        if (liveSnap.hasError) {
          return const LivePublicStatsView(
            team1: '',
            team2: '',
            stats: {},
            unavailable: true,
          );
        }
        if (!liveSnap.hasData) {
          return const _StatsLoading();
        }
        final live = liveSnap.data?.data();
        final liveId = (live?['matchId'] as String? ?? '').trim();
        final id = matchId ?? liveId;
        final liveApplies = matchId == null || matchId == liveId;
        if (id.isEmpty || id.startsWith('live_')) {
          return _scroll(
            context,
            _view(liveApplies ? live : null, null),
          );
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('matches')
              .doc(id)
              .snapshots(),
          builder: (context, matchSnap) {
            return _scroll(
              context,
              _view(liveApplies ? live : null, matchSnap.data?.data()),
            );
          },
        );
      },
    );
  }

  static Widget _scroll(BuildContext context, Widget child) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MainShellInsets.sheetBottom(context, extra: 20),
      ),
      child: child,
    );
  }

  static LivePublicStatsView _view(
    Map<String, dynamic>? live,
    Map<String, dynamic>? match,
  ) {
    final stats = MatchStatsSchema.resolveFromLiveHub(
      live: live ?? const {},
      match: match,
    );
    return LivePublicStatsView(
      team1: _label(live?['team1'], match?['team1'], 'Domicile'),
      team2: _label(live?['team2'], match?['team2'], 'Extérieur'),
      logo1: _label(live?['logo1'], match?['logo1'], ''),
      logo2: _label(live?['logo2'], match?['logo2'], ''),
      scoreHome: _score(live?['scoreHome'], match, home: true),
      scoreAway: _score(live?['scoreAway'], match, home: false),
      stats: stats,
    );
  }

  static String _label(dynamic primary, dynamic fallback, String empty) {
    final a = primary?.toString().trim() ?? '';
    if (a.isNotEmpty) return a;
    final b = fallback?.toString().trim() ?? '';
    if (b.isNotEmpty) return b;
    return empty;
  }

  static int? _score(dynamic liveValue, Map<String, dynamic>? match, {required bool home}) {
    if (liveValue is num) return liveValue.toInt();
    if (match == null) return null;
    final raw = home
        ? (match['score1'] ?? match['homeScore'])
        : (match['score2'] ?? match['awayScore']);
    return MatchModel.parseScoreField(raw);
  }
}

class _StatsLoading extends StatelessWidget {
  const _StatsLoading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 220,
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.4, color: homeGreen),
        ),
      ),
    );
  }
}

/// Une ligne affichable : les deux côtés, déjà saisis (zéros exclus).
class PublicStatLine {
  final String group;
  final String label;
  final int home;
  final int away;
  final String suffix;

  const PublicStatLine({
    required this.group,
    required this.label,
    required this.home,
    required this.away,
    this.suffix = '',
  });
}

/// Lignes présentes dans la map normalisée. Rien n’est inventé.
List<PublicStatLine> publicStatLines(Map<String, dynamic> stats) {
  int? read(String key) {
    final v = stats[key];
    if (v is num && v != 0) return v.toInt();
    return null;
  }

  const specs = <(String, String, String, String, String)>[
    ('POSSESSION', 'Possession', 'possession1', 'possession2', '%'),
    ('TIRS', 'Total', 'tirs1', 'tirs2', ''),
    ('TIRS', 'Cadrés', 'tirsCadres1', 'tirsCadres2', ''),
    ('TIRS', 'Poteaux', 'poteau1', 'poteau2', ''),
    ('TIRS', 'Contrés', 'blocked1', 'blocked2', ''),
    ('PASSES', 'Réussies', 'passes1', 'passes2', ''),
    ('PASSES', 'Ratées', 'passInacc1', 'passInacc2', ''),
    ('CENTRES', 'Réussis', 'crossAcc1', 'crossAcc2', ''),
    ('CENTRES', 'Ratés', 'crossInacc1', 'crossInacc2', ''),
    ('DUELS', 'Gagnés', 'duelWon1', 'duelWon2', ''),
    ('JEU', 'Corners', 'corners1', 'corners2', ''),
    ('JEU', 'Hors-jeu', 'horsJeu1', 'horsJeu2', ''),
    ('JEU', 'Fautes', 'fautes1', 'fautes2', ''),
    ('JEU', 'Arrêts', 'arretsGardien1', 'arretsGardien2', ''),
  ];

  final out = <PublicStatLine>[];
  for (final spec in specs) {
    final h = read(spec.$3);
    final a = read(spec.$4);
    if (h == null && a == null) continue;
    out.add(
      PublicStatLine(
        group: spec.$1,
        label: spec.$2,
        home: h ?? 0,
        away: a ?? 0,
        suffix: spec.$5,
      ),
    );
  }
  return out;
}

/// Corps de la feuille (sans Firestore).
class LivePublicStatsView extends StatelessWidget {
  final String team1;
  final String team2;
  final String logo1;
  final String logo2;
  final int? scoreHome;
  final int? scoreAway;
  final Map<String, dynamic> stats;
  final bool unavailable;

  const LivePublicStatsView({
    super.key,
    required this.team1,
    required this.team2,
    required this.stats,
    this.logo1 = '',
    this.logo2 = '',
    this.scoreHome,
    this.scoreAway,
    this.unavailable = false,
  });

  @override
  Widget build(BuildContext context) {
    final lines = publicStatLines(stats);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: SizedBox(
            width: 36,
            height: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: homeBorder,
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'STATS',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: homeGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'En direct',
          textAlign: TextAlign.center,
          style: GoogleFonts.barlowCondensed(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1,
            color: homeInk,
          ),
        ),
        if (team1.isNotEmpty || team2.isNotEmpty) ...[
          const SizedBox(height: 16),
          _ScoreHead(
            team1: team1,
            team2: team2,
            logo1: logo1,
            logo2: logo2,
            scoreHome: scoreHome,
            scoreAway: scoreAway,
          ),
        ],
        const SizedBox(height: 18),
        if (unavailable || lines.isEmpty)
          _EmptyStats(unavailable: unavailable)
        else
          _StatGroups(lines: lines, team1: team1),
      ],
    );
  }
}

class _EmptyStats extends StatelessWidget {
  final bool unavailable;

  const _EmptyStats({required this.unavailable});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: HomeTheme.surface,
              shape: BoxShape.circle,
              border: Border.all(color: HomeTheme.hairline),
            ),
            child: const Icon(
              Icons.bar_chart_rounded,
              color: homeGreen,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            unavailable
                ? 'Stats indisponibles'
                : 'Les stats en direct arrivent',
            textAlign: TextAlign.center,
            style: GoogleFonts.barlowCondensed(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1,
              color: homeInk,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            unavailable
                ? 'Réessaie dans un instant.'
                : 'Possession, tirs, passes : dès qu’elles sont publiées.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.35,
              color: homeMutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreHead extends StatelessWidget {
  final String team1;
  final String team2;
  final String logo1;
  final String logo2;
  final int? scoreHome;
  final int? scoreAway;

  const _ScoreHead({
    required this.team1,
    required this.team2,
    required this.logo1,
    required this.logo2,
    required this.scoreHome,
    required this.scoreAway,
  });

  @override
  Widget build(BuildContext context) {
    final showScore = scoreHome != null && scoreAway != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Club(
            name: team1,
            logo: logo1,
          ),
        ),
        if (showScore)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '$scoreHome  –  $scoreAway',
              style: GoogleFonts.barlowCondensed(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                height: 1,
                color: homeInk,
              ),
            ),
          ),
        Expanded(
          child: _Club(
            name: team2,
            logo: logo2,
          ),
        ),
      ],
    );
  }
}

class _Club extends StatelessWidget {
  final String name;
  final String logo;

  const _Club({required this.name, required this.logo});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DvcrClubCrest(url: logo, teamName: name, size: 44),
        const SizedBox(height: 8),
        Text(
          name.toUpperCase(),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.barlowCondensed(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            height: 1,
            color: homeInk,
          ),
        ),
      ],
    );
  }
}

class _StatGroups extends StatelessWidget {
  final List<PublicStatLine> lines;
  final String team1;

  const _StatGroups({required this.lines, required this.team1});

  @override
  Widget build(BuildContext context) {
    final groups = <String>[];
    for (final line in lines) {
      if (groups.isEmpty || groups.last != line.group) groups.add(line.group);
    }
    final sedanHome = isSedanTeam(team1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups) ...[
          _GroupLabel(group),
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            decoration: BoxDecoration(
              color: HomeTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HomeTheme.hairline),
            ),
            child: Column(
              children: [
                for (final line in lines.where((l) => l.group == group))
                  _StatBar(line: line, sedanHome: sedanHome),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String label;

  const _GroupLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: homeGreen,
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(child: Divider(height: 1, color: homeHairline)),
      ],
    );
  }
}

class _StatBar extends StatelessWidget {
  final PublicStatLine line;
  final bool sedanHome;

  const _StatBar({required this.line, required this.sedanHome});

  @override
  Widget build(BuildContext context) {
    final total = line.home + line.away;
    final frac = total == 0 ? 0.5 : line.home / total;
    final homeFlex = (frac * 100).round().clamp(8, 92);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  '${line.home}${line.suffix}',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: sedanHome ? homeGreen : homeInk,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  line.label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: homeMutedText,
                  ),
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${line.away}${line.suffix}',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: sedanHome ? homeInk : homeGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 5,
              child: Row(
                children: [
                  Expanded(
                    flex: homeFlex,
                    child: const ColoredBox(color: homeGreen),
                  ),
                  Expanded(
                    flex: 100 - homeFlex,
                    child: const ColoredBox(color: homeBorder),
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
