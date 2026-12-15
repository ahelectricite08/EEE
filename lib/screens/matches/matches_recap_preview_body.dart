import 'package:flutter/material.dart';

import '../../models/season_palmares.dart';
import '../../navigation/main_shell_insets.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import 'matches_recap_widgets.dart';

/// Corps du récap avec données déjà agrégées (mockups / tests, pas Firebase).
class MatchesRecapPreviewBody extends StatelessWidget {
  const MatchesRecapPreviewBody({
    super.key,
    required this.palmares,
    this.scope = SeasonRecapScope.r1,
    this.onScopeChanged,
    this.lockScope = true,
  });

  final SeasonPalmares palmares;
  final SeasonRecapScope scope;
  final ValueChanged<SeasonRecapScope>? onScopeChanged;

  /// Si vrai, pas de bandeau R1 / R2 / Coupes (le calendrier le choisit déjà).
  final bool lockScope;

  @override
  Widget build(BuildContext context) {
    final bottom = MainShellInsets.tabScrollTail(context, extra: 8);
    final boards = scope.showsSeasonBoards;
    final accent = switch (scope) {
      SeasonRecapScope.r1 => CalendarTheme.green,
      SeasonRecapScope.r2 => CalendarTheme.goldDeep,
      SeasonRecapScope.cups => const Color(0xFF8E1B32),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!lockScope) ...[
          const SizedBox(height: 8),
          MatchesRecapScopeStrip(
            selected: scope,
            onSelected: onScopeChanged ?? (_) {},
          ),
          const SizedBox(height: 4),
        ],
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              CalendarTheme.gutter,
              12,
              CalendarTheme.gutter,
              bottom,
            ),
            children: [
              if (boards && palmares.hdm.isNotEmpty) ...[
                MatchesRecapMotmHero(
                  leader: palmares.hdm.first,
                  scope: scope,
                  seasonLabel: palmares.seasonLabel,
                ),
                const SizedBox(height: 14),
              ],
              if (boards) ...[
                MatchesRecapNoteBanner(palmares: palmares),
                const SizedBox(height: 18),
                MatchesRecapLeaderboard.fromHdm(
                  hdm: palmares.hdm,
                  accent: accent,
                ),
                const SizedBox(height: 14),
                MatchesRecapLeaderboard.fromStats(
                  title: 'Buteurs',
                  stats: palmares.scorers,
                  accent: CalendarTheme.green,
                  unitSingular: 'but',
                  unitPlural: 'buts',
                ),
                if (palmares.assists.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  MatchesRecapLeaderboard.fromStats(
                    title: 'Passeurs',
                    stats: palmares.assists,
                    accent: CalendarTheme.goldDeep,
                    unitSingular: 'passe',
                    unitPlural: 'passes',
                  ),
                ],
              ],
              if (palmares.matchRecaps.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  'MATCHS',
                  style: CalendarType.kicker.copyWith(
                    color: CalendarTheme.ink,
                    fontSize: 13,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                for (final row in palmares.matchRecaps) ...[
                  MatchesRecapMatchCard(row: row),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Jeu de données fictif pour le PNG `07_recap.png` (R1).
SeasonPalmares fakeRecapPalmaresR1() {
  final d1 = DateTime(2026, 9, 6, 18);
  final d2 = DateTime(2026, 9, 13, 18);
  final d3 = DateTime(2026, 9, 20, 18);
  return SeasonPalmares(
    seasonLabel: '2026-2027',
    scope: SeasonRecapScope.r1,
    averageNote: 6.8,
    ratedMatchCount: 3,
    hdm: [
      HdmPlayerTally(
        name: 'Yannis',
        count: 3,
        clubName: 'CS Sedan Ardennes',
        matches: [
          HdmMatchRef(matchId: '1', date: d3, fixtureLabel: 'Épinal'),
          HdmMatchRef(matchId: '2', date: d2, fixtureLabel: 'Thaon'),
          HdmMatchRef(matchId: '3', date: d1, fixtureLabel: 'Metz'),
        ],
      ),
      const HdmPlayerTally(
        name: 'Koffi',
        count: 2,
        clubName: 'CS Sedan Ardennes',
        matches: [],
      ),
      const HdmPlayerTally(
        name: 'Diallo',
        count: 1,
        clubName: 'CS Sedan Ardennes',
        matches: [],
      ),
      const HdmPlayerTally(
        name: 'Martin',
        count: 1,
        clubName: 'CS Sedan Ardennes',
        matches: [],
      ),
    ],
    noteHistory: const [],
    scorers: const [
      PlayerStatTally(
        name: 'Yannis',
        count: 5,
        clubName: 'CS Sedan Ardennes',
      ),
      PlayerStatTally(
        name: 'Koffi',
        count: 4,
        clubName: 'CS Sedan Ardennes',
      ),
      PlayerStatTally(
        name: 'Diallo',
        count: 2,
        clubName: 'CS Sedan Ardennes',
      ),
      PlayerStatTally(
        name: 'Bernard',
        count: 1,
        clubName: 'CS Sedan Ardennes',
      ),
    ],
    yellowCards: const [
      PlayerStatTally(
        name: 'Martin',
        count: 3,
        clubName: 'CS Sedan Ardennes',
      ),
      PlayerStatTally(
        name: 'Diallo',
        count: 2,
        clubName: 'CS Sedan Ardennes',
      ),
    ],
    matchRecaps: [
      MatchRecapRow(
        matchId: '1',
        date: d3,
        team1: 'CS Sedan Ardennes',
        team2: 'SAS Épinal B',
        competition: 'Régional 1',
        scoreHome: 2,
        scoreAway: 1,
        hdmName: 'Yannis',
        sedanScorers: const [
          '5 Idrissa Mane',
          '7 Colin Villa',
          '18 Daouda Gueye',
        ],
        note: 7.2,
      ),
      MatchRecapRow(
        matchId: '2',
        date: d2,
        team1: 'Thaon ES',
        team2: 'CS Sedan Ardennes',
        competition: 'Régional 1',
        scoreHome: 0,
        scoreAway: 2,
        hdmName: 'Yannis',
        sedanScorers: const ['Yannis (2)'],
        note: 6.5,
      ),
    ],
  );
}
