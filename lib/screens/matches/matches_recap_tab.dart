import 'package:flutter/material.dart';

import '../../models/season_palmares.dart';
import '../../navigation/main_shell_insets.dart';
import '../../services/season_palmares_service.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import '../calendar/widgets/calendar_ui.dart';
import 'matches_recap_widgets.dart';

/// Onglet calendrier « Récap » : stats saison par compétition (R1 / R2 / Coupes).
class MatchesRecapTab extends StatefulWidget {
  const MatchesRecapTab({
    super.key,
    this.initialScope = SeasonRecapScope.r1,
    this.lockScope = false,
  });

  final SeasonRecapScope initialScope;

  /// Si vrai, le périmètre suit [initialScope] (onglet calendrier) — pas de
  /// bandeau R1 / R2 / Coupes en doublon.
  final bool lockScope;

  @override
  State<MatchesRecapTab> createState() => _MatchesRecapTabState();
}

class _MatchesRecapTabState extends State<MatchesRecapTab> {
  late SeasonRecapScope _scope;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
  }

  @override
  void didUpdateWidget(covariant MatchesRecapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lockScope && oldWidget.initialScope != widget.initialScope) {
      _scope = widget.initialScope;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MainShellInsets.tabScrollTail(context, extra: 8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.lockScope) ...[
          const SizedBox(height: 8),
          MatchesRecapScopeStrip(
            selected: _scope,
            onSelected: (s) => setState(() => _scope = s),
          ),
          const SizedBox(height: 4),
        ],
        Expanded(
          child: StreamBuilder<SeasonPalmares>(
            key: ValueKey(_scope),
            stream: SeasonPalmaresService.watchCurrentSeason(scope: _scope),
            builder: (context, snap) {
              if (snap.hasError) {
                return ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(bottom: bottom),
                  children: const [
                    CalendarErrorState(
                      title: 'Récap indisponible',
                      body:
                          'Impossible de charger les stats de la saison. '
                          'Vérifie ta connexion et réessaie.',
                    ),
                  ],
                );
              }

              if (!snap.hasData) {
                return ListView(
                  padding: EdgeInsets.only(top: 8, bottom: bottom),
                  children: const [CalendarLoadingTape(rows: 6)],
                );
              }

              final palmares = snap.data!;
              final boards = _scope.showsSeasonBoards;
              if (palmares.isEmpty ||
                  (!boards && palmares.matchRecaps.isEmpty)) {
                return ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(bottom: bottom),
                  children: [
                    CalendarEmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: 'Encore personne',
                      body: boards
                          ? 'Saison ${palmares.seasonLabel} · ${palmares.scope.longLabel}\n'
                              'Aucune Homme du match ni statistique stockée '
                              'pour ce périmètre.'
                          : 'Saison ${palmares.seasonLabel} · ${_scope.longLabel}\n'
                              'Aucun match stocké pour ce périmètre.',
                    ),
                  ],
                );
              }

              return ListView(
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
                      scope: palmares.scope,
                      seasonLabel: palmares.seasonLabel,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (boards) ...[
                    MatchesRecapNoteBanner(palmares: palmares),
                    const SizedBox(height: 18),
                    MatchesRecapLeaderboard.fromHdm(
                      hdm: palmares.hdm,
                      accent: _accentFor(palmares.scope),
                    ),
                    const SizedBox(height: 14),
                    MatchesRecapLeaderboard.fromStats(
                      title: 'Buteurs',
                      stats: palmares.scorers,
                      accent: CalendarTheme.green,
                      unitSingular: 'but',
                      unitPlural: 'buts',
                      emptyHint:
                          'Aucun buteur Sedan enregistré sur ${palmares.scope.longLabel}.',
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
                    if (palmares.redCards.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      MatchesRecapLeaderboard.fromStats(
                        title: 'Cartons rouges',
                        stats: palmares.redCards,
                        accent: CalendarTheme.red,
                        unitSingular: 'carton',
                        unitPlural: 'cartons',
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
              );
            },
          ),
        ),
      ],
    );
  }

  Color _accentFor(SeasonRecapScope scope) => switch (scope) {
        SeasonRecapScope.r1 => CalendarTheme.green,
        SeasonRecapScope.r2 => CalendarTheme.goldDeep,
        SeasonRecapScope.cups => const Color(0xFF8E1B32),
      };
}
