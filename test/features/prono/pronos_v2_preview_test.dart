// Aperçus PNG Pronos V2.
//
//   flutter test test/features/prono/pronos_v2_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/pronos_v2/01_accueil.png … 07_ligues_duels.png.
import 'package:dvcr/features/prono/presentation/shell/prono_v2_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/dvcr_mockup_kit.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(_w, _h) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = const FakeViewPadding(top: 47 * _dpr, bottom: 34 * _dpr);
  addTearDown(tester.view.reset);
}

Widget _shot(int tab) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: tab == 3 ? 0 : 128),
          child: PronoV2Preview(tab: tab),
        ),
        if (tab != 3)
          Positioned(
            left: 16,
            right: 16,
            bottom: 42,
            child: glassNavReplica(selected: 4),
          ),
      ],
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('accueil : Sedan à jouer, pas de R2', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_shot(0));
    await tester.pump();
    expect(find.text('LES PRONOS'), findsOneWidget);
    expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
    expect(find.text('SEDAN ARDENNES CS'), findsWidgets);
    expect(find.text('FAIRE MON PRONO'), findsOneWidget);
    expect(find.textContaining('Régional 2'), findsNothing);
    expect(find.textContaining('Charleville'), findsNothing);
  });

  testWidgets('matchs : uniquement l’équipe première', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_shot(1));
    await tester.pump();
    expect(find.text('FAIRE MON PRONO'), findsOneWidget);
    expect(find.text('COUPE DE FRANCE'), findsOneWidget);
    expect(find.textContaining('Hettange'), findsNothing);
    expect(find.textContaining('Régional 2'), findsNothing);
  });

  testWidgets('aperçus PNG', (tester) async {
    await tester.runAsync(loadMockupFonts);
    const files = [
      (0, '01_accueil'),
      (1, '02_matchs'),
      (2, '03_progression'),
      (3, '04_compo_xi'),
      (6, '05_classement_peloton'),
      (4, '06_mes_pronos'),
      (5, '07_ligues_duels'),
      (5, '08_ligues_hub'),
      (7, '09_ligues_privees'),
      (8, '10_duels'),
      (9, '11_amis'),
      (10, '12_top_ligues'),
      (11, '13_pronostic'),
      (15, '15_xi_comparaison'),
    ];
    for (final (tab, name) in files) {
      _phone(tester);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _shot(tab)),
      );
      await tester.pump();
      await settleMockupImages(tester);
      await tester.pump();
      await writeMockupPng(
        tester,
        key,
        'docs/mockups/pronos_v2/$name.png',
      );
    }
  }, skip: !_enabled);
}
