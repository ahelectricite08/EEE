import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../features/home/presentation/widgets/home_palette.dart';
import '../features/home/presentation/widgets/home_theme.dart';
import '../models/match_lineup.dart';
import '../navigation/main_shell_insets.dart';
import '../screens/matches/matches_helpers.dart';
import '../services/live_state_service.dart';
import 'dvcr_match_card.dart' show DvcrClubCrest;

/// Feuille publique : les onze saisis par le staff (lecture seule).
///
/// Source = `live/current`, puis la fiche `matches`, puis `match_stats`.
/// Aucun joueur n’est inventé. L’éditeur admin (Stats | Compo) n’est pas touché.
void showLiveCompoSheet(BuildContext context) {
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
        child: const _LiveCompoLoader(),
      );
    },
  );
}

class _LiveCompoLoader extends StatelessWidget {
  const _LiveCompoLoader();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: LiveStateService.watchCurrentSnapshots(),
      builder: (context, liveSnap) {
        if (liveSnap.hasError) {
          return const LiveCompoView(
            team1: '',
            team2: '',
            lineups: MatchLineups(),
            unavailable: true,
          );
        }
        if (!liveSnap.hasData) {
          return const _CompoLoading();
        }
        final live = liveSnap.data?.data();
        final matchId = (live?['matchId'] as String? ?? '').trim();
        if (matchId.isEmpty || matchId.startsWith('live_')) {
          return _scroll(context, _view(live, null, null));
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('matches')
              .doc(matchId)
              .snapshots(),
          builder: (context, matchSnap) {
            final match = matchSnap.data?.data();
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('match_stats')
                  .doc(matchId)
                  .snapshots(),
              builder: (context, statsSnap) {
                final stats =
                    statsSnap.hasError ? null : statsSnap.data?.data();
                return _scroll(context, _view(live, match, stats));
              },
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

  static LiveCompoView _view(
    Map<String, dynamic>? live,
    Map<String, dynamic>? match,
    Map<String, dynamic>? stats,
  ) {
    return LiveCompoView(
      team1: _label(live?['team1'], match?['team1'], 'Domicile'),
      team2: _label(live?['team2'], match?['team2'], 'Extérieur'),
      logo1: _label(live?['logo1'], match?['logo1'], ''),
      logo2: _label(live?['logo2'], match?['logo2'], ''),
      lineups: MatchLineups.mergeForMotm(live, match, stats),
    );
  }

  static String _label(dynamic primary, dynamic fallback, String empty) {
    final a = primary?.toString().trim() ?? '';
    if (a.isNotEmpty) return a;
    final b = fallback?.toString().trim() ?? '';
    if (b.isNotEmpty) return b;
    return empty;
  }
}

class _CompoLoading extends StatelessWidget {
  const _CompoLoading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 220,
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: homeGreen,
          ),
        ),
      ),
    );
  }
}

/// Corps de la feuille (sans Firestore) — titulaires saisis, ou état vide.
class LiveCompoView extends StatelessWidget {
  final String team1;
  final String team2;
  final String logo1;
  final String logo2;
  final MatchLineups lineups;

  /// Lecture impossible (réseau). Pas une compo vide.
  final bool unavailable;

  const LiveCompoView({
    super.key,
    required this.team1,
    required this.team2,
    required this.lineups,
    this.logo1 = '',
    this.logo2 = '',
    this.unavailable = false,
  });

  bool get _hasFieldedPlayers =>
      lineups.home.hasMotmPlayers || lineups.away.hasMotmPlayers;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetHandle(),
        const SizedBox(height: 10),
        if (unavailable || !_hasFieldedPlayers)
          _EmptyCompo(unavailable: unavailable)
        else ...[
          _ClubsHeader(
            team1: team1,
            team2: team2,
            logo1: logo1,
            logo2: logo2,
            formation1: lineups.home.formation,
            formation2: lineups.away.formation,
          ),
          if (lineups.home.starters.isNotEmpty ||
              lineups.away.starters.isNotEmpty) ...[
            const SizedBox(height: 14),
            const _SectionLabel('TITULAIRES'),
            const SizedBox(height: 8),
            _XiCard(
              home: lineups.home.starters,
              away: lineups.away.starters,
              homeIsSedan: isSedanTeam(team1),
              awayIsSedan: isSedanTeam(team2),
              starters: true,
            ),
          ],
          if (lineups.home.substitutes.isNotEmpty ||
              lineups.away.substitutes.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _SectionLabel('REMPLAÇANTS'),
            const SizedBox(height: 8),
            _XiCard(
              home: lineups.home.substitutes,
              away: lineups.away.substitutes,
              homeIsSedan: isSedanTeam(team1),
              awayIsSedan: isSedanTeam(team2),
              starters: false,
            ),
          ],
          if (lineups.home.coach.trim().isNotEmpty ||
              lineups.away.coach.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _CoachRow(
              coach1: lineups.home.coach.trim(),
              coach2: lineups.away.coach.trim(),
            ),
          ],
        ],
      ],
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: homeBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _EmptyCompo extends StatelessWidget {
  final bool unavailable;

  const _EmptyCompo({required this.unavailable});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 28, 12, 36),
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
              Icons.groups_rounded,
              color: homeGreen,
              size: 26,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'COMPOSITION',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: homeGreen,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            unavailable
                ? 'Compo indisponible'
                : 'Compo pas encore publiée',
            textAlign: TextAlign.center,
            style: GoogleFonts.barlowCondensed(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1,
              color: homeInk,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            unavailable
                ? 'Réessaie dans un instant.'
                : 'Les onze s’afficheront ici dès leur publication.',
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

class _ClubsHeader extends StatelessWidget {
  final String team1;
  final String team2;
  final String logo1;
  final String logo2;
  final String formation1;
  final String formation2;

  const _ClubsHeader({
    required this.team1,
    required this.team2,
    required this.logo1,
    required this.logo2,
    required this.formation1,
    required this.formation2,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'COMPOSITION',
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: homeGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Les onze de départ',
          style: GoogleFonts.barlowCondensed(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1,
            color: homeInk,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ClubMark(
                name: team1,
                logo: logo1,
                formation: formation1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'VS',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: homeMutedText,
                ),
              ),
            ),
            Expanded(
              child: _ClubMark(
                name: team2,
                logo: logo2,
                formation: formation2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ClubMark extends StatelessWidget {
  final String name;
  final String logo;
  final String formation;

  const _ClubMark({
    required this.name,
    required this.logo,
    required this.formation,
  });

  @override
  Widget build(BuildContext context) {
    final sedan = isSedanTeam(name);
    return Column(
      children: [
        DvcrClubCrest(url: logo, teamName: name, size: 48),
        const SizedBox(height: 8),
        Text(
          name.toUpperCase(),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.barlowCondensed(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            height: 1,
            color: homeInk,
          ),
        ),
        if (formation.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            formation,
            style: GoogleFonts.barlowCondensed(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              height: 1,
              color: sedan ? homeGreen : homeMutedText,
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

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

class _XiCard extends StatelessWidget {
  final List<String> home;
  final List<String> away;
  final bool homeIsSedan;
  final bool awayIsSedan;
  final bool starters;

  const _XiCard({
    required this.home,
    required this.away,
    required this.homeIsSedan,
    required this.awayIsSedan,
    required this.starters,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HomeTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomeTheme.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _NameColumn(
                names: home,
                sedan: homeIsSedan,
                starters: starters,
              ),
            ),
            const ColoredBox(
              color: homeHairline,
              child: SizedBox(width: 1),
            ),
            Expanded(
              child: _NameColumn(
                names: away,
                sedan: awayIsSedan,
                starters: starters,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameColumn extends StatelessWidget {
  final List<String> names;
  final bool sedan;
  final bool starters;

  const _NameColumn({
    required this.names,
    required this.sedan,
    required this.starters,
  });

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) {
      return const SizedBox(height: 44);
    }
    return Column(
      children: [
        for (var i = 0; i < names.length; i++)
          _PlayerLine(
            raw: names[i],
            sedan: sedan,
            starters: starters,
            last: i == names.length - 1,
          ),
      ],
    );
  }
}

class _PlayerLine extends StatelessWidget {
  final String raw;
  final bool sedan;
  final bool starters;
  final bool last;

  const _PlayerLine({
    required this.raw,
    required this.sedan,
    required this.starters,
    required this.last,
  });

  @override
  Widget build(BuildContext context) {
    final (number, name) = splitLineupLabel(raw);
    final shown = name.isEmpty ? raw.trim() : name;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: homeHairline)),
      ),
      child: Row(
        children: [
          if (number.isNotEmpty) ...[
            SizedBox(
              width: 22,
              child: Text(
                number,
                textAlign: TextAlign.center,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: sedan ? homeGreen : homeInk,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              shown,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: starters ? FontWeight.w700 : FontWeight.w500,
                height: 1.15,
                color: starters ? homeText : homeMutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoachRow extends StatelessWidget {
  final String coach1;
  final String coach2;

  const _CoachRow({required this.coach1, required this.coach2});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _coach(coach1)),
        const SizedBox(width: 8),
        Expanded(child: _coach(coach2)),
      ],
    );
  }

  Widget _coach(String name) {
    if (name.isEmpty) return const SizedBox.shrink();
    return Text(
      'Entr. $name',
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: homeMutedText,
      ),
    );
  }
}

/// `9 Diallo` → numéro + nom. Sans numéro, le libellé entier.
(String, String) splitLineupLabel(String raw) {
  final trimmed = raw.trim();
  final space = trimmed.indexOf(' ');
  if (space > 0 && space <= 3) {
    final head = trimmed.substring(0, space);
    if (int.tryParse(head) != null) {
      return (head, trimmed.substring(space + 1).trim());
    }
  }
  return ('', trimmed);
}
