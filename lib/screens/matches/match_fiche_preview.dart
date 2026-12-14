import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/match_model.dart';
import 'match_detail_theme.dart';
import 'match_fiche_chrome.dart';
import 'match_fiche_logic.dart';

/// Aperçu figé de la fiche (aucun réseau) — même chrome que l’écran.
class MatchFichePreview extends StatelessWidget {
  final MatchModel match;
  final DateTime now;
  final int selectedTab;

  const MatchFichePreview({
    super.key,
    required this.match,
    required this.now,
    this.selectedTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tabs = ficheTabsFor(match);
    final selected = selectedTab.clamp(0, tabs.length - 1);
    final top = MediaQuery.paddingOf(context).top;
    return Material(
      color: MatchDetailTheme.scaffold,
      child: Column(
        children: [
          _Hero(match: match, now: now, top: top),
          const FicheBrandEyebrow(),
          FicheTabStrip(
            tabs: tabs,
            selected: selected,
            onSelected: (_) {},
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                MatchDetailTheme.gutter,
                12,
                MatchDetailTheme.gutter,
                28,
              ),
              children: [
                FicheResumePanel(
                  match: match,
                  now: now,
                  onProno: () {},
                  onCompo: () {},
                  onRappel: () {},
                  onWatch: () {},
                  onGo: () {},
                  onCalendar: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final MatchModel match;
  final DateTime now;
  final double top;

  const _Hero({
    required this.match,
    required this.now,
    required this.top,
  });

  @override
  Widget build(BuildContext context) {
    final phase = fichePhase(
      status: match.status,
      kickoff: match.date,
      now: now,
    );
    final score = ficheScoreLabel(
      status: match.status,
      score1: match.score1,
      score2: match.score2,
      earlyPublish: match.earlyPublish,
      kickoff: match.date,
      now: now,
    );
    final competition = match.competition.trim().isEmpty
        ? 'MATCH'
        : match.competition.toUpperCase();
    return SizedBox(
      height: top + 214,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/deee5e84-aacd-4f95-9c55-ed6b9e26841d.jpg',
            fit: BoxFit.cover,
            alignment: const Alignment(0, 0.45),
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF14352C),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66101816),
                  Color(0x33101816),
                  Color(0xCC062921),
                  Color(0xF0062921),
                ],
                stops: [0, 0.28, 0.72, 1],
              ),
            ),
          ),
          Positioned(
            top: top + 4,
            left: 4,
            right: 8,
            child: Row(
              children: [
                const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Container(
                  width: 3,
                  height: 14,
                  color: MatchDetailTheme.greenBright,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    competition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Icon(Icons.ios_share_rounded, color: Colors.white70, size: 20),
                const SizedBox(width: 12),
                const Icon(Icons.star_outline_rounded, color: Colors.white70, size: 22),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: FicheHeroLockup(
              team1: match.team1,
              team2: match.team2,
              hour: ficheKickoffLabel(match.date),
              score: score,
              chip: ficheStatusChip(
                phase: phase,
                kickoff: match.date,
                now: now,
              ),
              phase: phase,
              caption: phase == FichePhase.live ? null : ficheDateCaption(match.date),
              scoreGapNote: ficheScoreGapNote(phase: phase, score: score),
              crest: _paintCrest,
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 2,
            child: ColoredBox(color: MatchDetailTheme.greenBright),
          ),
        ],
      ),
    );
  }
}

Widget _paintCrest(String team, String? url, double size) {
  final sedan = team.toUpperCase().contains('SEDAN') ||
      team.toUpperCase().contains('CSSA');
  final bg = sedan ? const Color(0xFF0A4438) : const Color(0xFF1F4E8C);
  final mark = sedan ? 'CSSA' : 'EPR';
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: bg, width: sedan ? 2 : 1),
      boxShadow: const [
        BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2)),
      ],
    ),
    child: Text(
      mark,
      style: GoogleFonts.barlowCondensed(
        fontSize: size * 0.28,
        fontWeight: FontWeight.w900,
        color: bg,
        height: 1,
      ),
    ),
  );
}
