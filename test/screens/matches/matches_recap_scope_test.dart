import 'package:dvcr/models/season_palmares.dart';
import 'package:dvcr/screens/matches/matches_recap_preview_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> pump(WidgetTester tester, SeasonRecapScope scope) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MatchesRecapPreviewBody(
          palmares: fakeRecapPalmaresR1(),
          scope: scope,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('R2 n’affiche que les cartes match', (tester) async {
    await pump(tester, SeasonRecapScope.r2);
    expect(find.text('HOMME DU MATCH'), findsNothing);
    expect(find.text('NOTE DU MATCH'), findsNothing);
    expect(find.text('BUTEURS'), findsNothing);
    expect(find.text('CARTONS JAUNES'), findsNothing);
    expect(find.text('5 Idrissa Mane'), findsOneWidget);
    expect(find.text('7 Colin Villa'), findsOneWidget);
    expect(find.text('18 Daouda Gueye'), findsOneWidget);
    expect(find.text('HDM · Yannis'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('R1 garde les classements et un chip par buteur', (tester) async {
    await pump(tester, SeasonRecapScope.r1);
    expect(find.text('HOMME DU MATCH'), findsWidgets);
    expect(find.text('NOTE DU MATCH'), findsOneWidget);
    expect(find.text('BUTEURS'), findsOneWidget);
    expect(find.text('CARTONS JAUNES'), findsNothing);
    expect(find.textContaining('Idrissa Mane ·'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
