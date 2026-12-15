import 'package:dvcr/screens/calendar/theme/calendar_theme.dart';
import 'package:dvcr/screens/matches/matches_division_bar.dart';
import 'package:dvcr/screens/matches/matches_ranking_tab.dart';
import 'package:dvcr/screens/matches/ranking_collapsing_header.dart';
import 'package:dvcr/screens/matches/ranking_table_ui.dart';
import 'package:dvcr/services/ranking_season_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers/dvcr_mockup_kit.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');

RankingTableRow _row(
  int pos,
  String team, {
  int v = 5,
  int n = 2,
  int d = 4,
  int bf = 18,
  int bc = 10,
  String? forme,
  DateTime? updatedAt,
}) {
  return RankingTableRow(
    '$pos',
    team,
    null,
    v + n + d,
    v,
    n,
    d,
    bf,
    bc,
    v * 3 + n,
    journee: 11,
    forme: forme,
    updatedAt: updatedAt,
  );
}

final _sedan = 'SEDAN ARDENNES CS';

List<RankingTableRow> _table() => [
      _row(1, 'ÉPINAL B', v: 9, n: 1, d: 1, bf: 28, bc: 7, forme: 'WWWDW'),
      _row(2, 'REIMS SAINTE-ANNE', v: 8, n: 2, d: 1, bf: 22, bc: 9),
      _row(3, 'BAR-LE-DUC FC', v: 7, n: 3, d: 1, bf: 19, bc: 11),
      _row(4, 'ASPTT METZ', v: 6, n: 3, d: 2, bf: 17, bc: 12),
      _row(
        5,
        _sedan,
        v: 5,
        n: 2,
        d: 4,
        bf: 20,
        bc: 12,
        forme: 'WDWLW',
        updatedAt: DateTime(2026, 12, 13, 18, 40),
      ),
      _row(6, 'CHÂLONS-EN-CHAMPAGNE', v: 5, n: 2, d: 4, bf: 16, bc: 14),
      _row(7, 'THAON ES', v: 4, n: 3, d: 4, bf: 14, bc: 15),
      _row(8, 'CSO AMNÉVILLE', v: 4, n: 2, d: 5, bf: 13, bc: 16),
      _row(9, 'PRIX-LÈS-MÉZIÈRES', v: 3, n: 3, d: 5, bf: 11, bc: 18),
      _row(10, 'GIVET AS', v: 2, n: 2, d: 7, bf: 9, bc: 22),
      _row(11, 'CHARLEVILLE', v: 2, n: 1, d: 8, bf: 8, bc: 24),
      _row(12, 'BOULZICOURT', v: 1, n: 2, d: 8, bf: 7, bc: 26),
    ];

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('fr_FR', null);
    await loadMockupFonts();
  });

  test('zones promotion / descente / champion', () {
    expect(rankingZoneFor(position: 1, tableSize: 12), RankingZone.champion);
    expect(rankingZoneFor(position: 2, tableSize: 12), RankingZone.promotion);
    expect(rankingZoneFor(position: 3, tableSize: 12), RankingZone.promotion);
    expect(rankingZoneFor(position: 5, tableSize: 12), RankingZone.mid);
    expect(rankingZoneFor(position: 10, tableSize: 12), RankingZone.relegation);
    expect(rankingZoneFor(position: 12, tableSize: 12), RankingZone.relegation);
  });

  test('copie FFF : les points ne sont pas recalculés', () {
    const table = RankingSeasonTable(
      competition: RankingCompetition.r1,
      seasonLabel: '2025-2026',
      leagueLabel: 'Régional 1',
      journee: 26,
      rows: [
        RankingSeasonRow(
          position: 4,
          team: 'SEDAN ARDENNES CS',
          mj: 10,
          v: 1,
          n: 0,
          d: 0,
          bf: 3,
          bc: 1,
          pts: 99,
        ),
      ],
    );
    final rows = rankingRowsFromSeason(table);
    expect(rows, hasLength(1));
    expect(rows.single.pts, 99);
    expect(rows.single.pos, '4');
    expect(rows.single.mj, 10);
    expect(rows.single.journee, 26);
  });

  test('forme FFF → pills V/N/D', () {
    expect(rankingFormLetters('WDWLW'), ['V', 'N', 'V', 'D', 'V']);
    expect(rankingFormLetters('VVNVN'), ['V', 'V', 'N', 'V', 'N']);
    expect(rankingFormLetters(null), isEmpty);
    expect(rankingFormLetters(''), isEmpty);
  });

  testWidgets('hero, saison, repli au scroll, highlight, 360dp', (tester) async {
    final rows = _table();
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var season = '2026-2027';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: CalendarTheme.scaffold,
          body: StatefulBuilder(
            builder: (context, setState) {
              return MatchesRankingTableView(
                rows: rows,
                season: season,
                seasons: const ['2026-2027', '2025-2026'],
                onSeasonSelected: (next) => setState(() => season = next),
                leagueLabel: 'Régional 2',
                favoriteTeam: _sedan,
                bottomPadding: 96,
                division: MatchesFffDivision.r2,
                showSync: true,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(rankingHeaderExpandedKey), findsOneWidget);
    expect(find.text('MON ÉQUIPE'), findsOneWidget);
    expect(find.textContaining('5e'), findsWidgets);
    expect(find.text('SEDAN ARDENNES CS'), findsWidgets);
    expect(find.text('SEDAN ARDENNES…'), findsNothing);
    expect(find.text('2026-2027'), findsWidgets);
    expect(find.text('JOURNÉE 11'), findsOneWidget);
    expect(find.textContaining('mis à jour'), findsNothing);
    expect(tester.takeException(), isNull);

    final paper = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(const Key('ranking-my-team')),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((paper.decoration as BoxDecoration).color, rankingMyTeamFill);

    await tester.tap(find.byKey(rankingSeasonChipKey));
    await tester.pumpAndSettle();
    expect(find.text('2025-2026'), findsOneWidget);
    await tester.tap(find.text('2025-2026'));
    await tester.pumpAndSettle();
    expect(find.text('2025-2026'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.byKey(rankingHeaderCollapsedKey), findsOneWidget);
    expect(find.byKey(rankingHeaderExpandedKey), findsNothing);
    expect(find.text('MON ÉQUIPE'), findsNothing);
    expect(find.text('CLASSEMENT · R2'), findsOneWidget);
    expect(find.text('5e · 17 pts'), findsOneWidget);
    expect(find.text('2025-2026'), findsWidgets);
    expect(find.byIcon(Icons.sync_rounded), findsOneWidget);
    // Pas de 2ᵉ sélecteur R1/R2 : la division suit l’onglet calendrier.
    expect(find.text('RÉGIONAL 2'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1400));
    await tester.pumpAndSettle();
    expect(find.text('MON ÉQUIPE'), findsOneWidget);
    expect(find.byKey(rankingHeaderExpandedKey), findsOneWidget);
    expect(find.text('5e · 17 pts'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('horodatage classement réservé à l’admin', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: CalendarTheme.scaffold,
          body: MatchesRankingTableView(
            rows: _table(),
            season: '2026-2027',
            leagueLabel: 'Régional 2',
            favoriteTeam: _sedan,
            division: MatchesFffDivision.r2,
            showUpdatedAt: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('JOURNÉE 11'), findsOneWidget);
    expect(find.textContaining('mis à jour le'), findsOneWidget);
    expect(find.textContaining('18:40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('06 classement v2 mockup', (tester) async {
    if (!_enabled) return;

    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 47 * 3);
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: CalendarTheme.scaffold,
            body: Stack(
              children: [
                SafeArea(
                  bottom: false,
                  child: MatchesRankingTableView(
                    rows: _table(),
                    season: '2026-2027',
                    seasons: const ['2026-2027', '2025-2026'],
                    leagueLabel: 'Régional 2',
                    favoriteTeam: _sedan,
                    bottomPadding: 110,
                    division: MatchesFffDivision.r2,
                    showSync: true,
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 18,
                  child: glassNavReplica(selected: 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/calendrier_v2/06_classement_v2.png',
    );
  }, skip: !_enabled);

  testWidgets('06b classement replié', (tester) async {
    if (!_enabled) return;

    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 47 * 3);
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: CalendarTheme.scaffold,
            body: Stack(
              children: [
                SafeArea(
                  bottom: false,
                  child: MatchesRankingTableView(
                    rows: _table(),
                    season: '2026-2027',
                    seasons: const ['2026-2027', '2025-2026'],
                    leagueLabel: 'Régional 2',
                    favoriteTeam: _sedan,
                    bottomPadding: 110,
                    division: MatchesFffDivision.r2,
                    showSync: true,
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 18,
                  child: glassNavReplica(selected: 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    final max = scrollable.position.maxScrollExtent;
    scrollable.position.jumpTo(max < 260 ? max : 260);
    await tester.pump();
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/calendrier_v2/06b_classement_collapsed.png',
    );
  }, skip: !_enabled);
}
