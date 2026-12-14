import 'package:dvcr/widgets/live_public_stats_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('sans stats : message public, pas la saisie staff', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LivePublicStatsView(
            team1: 'CS Sedan Ardennes',
            team2: 'FC Saint-Dizier',
            scoreHome: 0,
            scoreAway: 1,
            stats: {},
          ),
        ),
      ),
    );

    expect(find.text('Les stats en direct arrivent'), findsOneWidget);
    expect(find.text('Saisie en cours…'), findsNothing);
    expect(find.text('Mode attente'), findsNothing);
    expect(find.text('Vider chiffres'), findsNothing);
    expect(find.text('POSSESSION'), findsNothing);
  });

  testWidgets('affiche seulement les stats saisies', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LivePublicStatsView(
              team1: 'CS Sedan Ardennes',
              team2: 'FC Saint-Dizier',
              scoreHome: 2,
              scoreAway: 1,
              stats: {
                'possession1': 58,
                'possession2': 42,
                'tirs1': 8,
                'tirs2': 5,
                'corners1': 4,
                'corners2': 2,
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Les stats en direct arrivent'), findsNothing);
    expect(find.text('POSSESSION'), findsOneWidget);
    expect(find.text('58%'), findsOneWidget);
    expect(find.text('42%'), findsOneWidget);
    expect(find.text('TIRS'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('JEU'), findsOneWidget);
    expect(find.text('PASSES'), findsNothing);
    expect(find.text('FAUTES'), findsNothing);
    expect(find.text('Saisie en cours…'), findsNothing);
  });

  test('publicStatLines ignore les zéros', () {
    final lines = publicStatLines({
      'possession1': 60,
      'possession2': 40,
      'fautes1': 0,
      'fautes2': 0,
    });
    expect(lines.map((l) => l.label), ['Possession']);
    expect(lines.single.home, 60);
    expect(lines.single.away, 40);
  });
}
