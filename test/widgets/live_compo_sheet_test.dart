import 'package:dvcr/models/match_lineup.dart';
import 'package:dvcr/widgets/live_compo_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('compo vide : aucun joueur inventé', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LiveCompoView(
            team1: 'CS Sedan Ardennes',
            team2: 'Reims Sainte-Anne',
            lineups: MatchLineups(),
          ),
        ),
      ),
    );

    expect(find.text('Compo pas encore publiée'), findsOneWidget);
    expect(find.text('TITULAIRES'), findsNothing);
    expect(find.text('Diallo'), findsNothing);
  });

  testWidgets('affiche les titulaires saisis, des deux côtés', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LiveCompoView(
              team1: 'CS Sedan Ardennes',
              team2: 'Reims Sainte-Anne',
              lineups: MatchLineups(
                home: MatchLineupSide(
                  formation: '4-2-3-1',
                  coach: 'Joubert',
                  starters: ['9 Diallo', '10 Martin'],
                  substitutes: ['12 Bernard'],
                ),
                away: MatchLineupSide(
                  formation: '4-4-2',
                  coach: 'Morel',
                  starters: ['7 Roux'],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Compo pas encore publiée'), findsNothing);
    expect(find.text('TITULAIRES'), findsOneWidget);
    expect(find.text('REMPLAÇANTS'), findsOneWidget);
    expect(find.text('Diallo'), findsOneWidget);
    expect(find.text('Martin'), findsOneWidget);
    expect(find.text('Roux'), findsOneWidget);
    expect(find.text('Bernard'), findsOneWidget);
    expect(find.text('Entr. Joubert'), findsOneWidget);
    expect(find.text('Entr. Morel'), findsOneWidget);
    expect(find.text('4-2-3-1'), findsOneWidget);
    expect(find.text('4-4-2'), findsOneWidget);
  });

  test('splitLineupLabel sépare le numéro', () {
    expect(splitLineupLabel('9 Diallo'), ('9', 'Diallo'));
    expect(splitLineupLabel('Diallo'), ('', 'Diallo'));
    expect(splitLineupLabel('  10  Martin '), ('10', 'Martin'));
  });
}
