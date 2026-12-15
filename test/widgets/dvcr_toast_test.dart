import 'package:dvcr/widgets/dvcr_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('showDvcrToast slides in, shows message, closes via croix',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDvcrToast(context, 'XI probable enregistré !'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('XI probable enregistré !'), findsOneWidget);
    expect(find.byTooltip('Fermer'), findsOneWidget);

    await tester.tap(find.byTooltip('Fermer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.text('XI probable enregistré !'), findsNothing);
  });

  testWidgets('auto-dismiss after default duration', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDvcrInfoToast(context, 'Rappel retiré.'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Rappel retiré.'), findsOneWidget);

    await tester.pump(kDvcrToastDuration);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Rappel retiré.'), findsNothing);
  });

  test('duration + paper tokens match Univers / HomeTheme', () {
    expect(kDvcrToastDuration, const Duration(milliseconds: 3500));
    expect(kDvcrToastErrorDuration, const Duration(seconds: 4));
    expect(kDvcrToastPaper, const Color(0xFFFFFDF8));
    expect(kDvcrToastHairline, const Color(0xFFE6E0D1));
    expect(kDvcrToastInk, const Color(0xFF14181A));
    expect(kDvcrToastGreenBright, const Color(0xFF167A5F));
    expect(kDvcrToastRed, const Color(0xFFBA203C));
    expect(kDvcrToastGold, const Color(0xFFC8A436));
    expect(kDvcrToastRadius, 12.0);
  });
}
