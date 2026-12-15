import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_cards.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_hooks.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_logic.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_screen.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/widgets/dvcr_wordmark_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/calendar_v2_fixtures.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final opened = <String>[];
  final urls = <String>[];

  CalendarV2Hooks hooks() => CalendarV2Hooks(
        openMatch: (_, MatchModel m) => opened.add(m.id),
        openReplay: (_, MatchModel m) => opened.add('replay:${m.id}'),
        openUrl: (_, url) => urls.add(url),
        classement: (_, r2) => Text(r2 ? 'TABLEAU R2' : 'TABLEAU R1'),
        recap: (_, __) => const Text('RÉCAP SAISON'),
        effectif: (_, tab) => Text(
          tab == CalendarCat.r2 ? 'EFFECTIF R2' : 'EFFECTIF R1',
        ),
      );

  Future<GlobalKey<CalendarV2ScreenState>> pump(
    WidgetTester tester, {
    bool month = true,
    String? favorite,
    ValueNotifier<String?>? favoriteListenable,
    List<String>? picked,
    LiveHubState liveHub = LiveHubState.empty,
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey<CalendarV2ScreenState>();
    final fav = favoriteListenable;
    await tester.pumpWidget(
      MaterialApp(
        home: CalendarV2Screen(
          key: key,
          source: FakeCalendarSource(),
          hooks: hooks(),
          favoriteTeam: () => fav?.value ?? favorite,
          favoriteTeamChanged: fav,
          onFavoriteTeamPicked: (t) async {
            picked?.add(t ?? '');
            fav?.value = t;
          },
          now: () => fixtureNow,
          initialMonthView: month,
          liveHub: liveHub,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key;
  }

  setUp(() {
    opened.clear();
    urls.clear();
  });

  testWidgets('vue mois : titre, LIVE du jour, feuille du jour → fiche match',
      (tester) async {
    await pump(tester);
    expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
    expect(find.text('LES MATCHS'), findsOneWidget);
    expect(find.text('DÉCEMBRE 2026'), findsWidgets);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('20h'), findsOneWidget, reason: 'émission du 18');
    expect(find.text('14h30'), findsOneWidget, reason: 'coupe sans logo');

    await tester.tap(find.bySemanticsLabel(RegExp(r'^12, .*en direct')));
    await tester.pumpAndSettle();
    expect(find.text("AUJOURD'HUI"), findsOneWidget);
    expect(find.text('DIRECT'), findsOneWidget);
    await tester.tap(find.text('BAR-LE-DUC FC'));
    await tester.pumpAndSettle();
    expect(opened, ['r1_bar']);
  });

  testWidgets('liste : À venir groupé par jour, Passés avec REPLAY',
      (tester) async {
    final key = await pump(tester, month: false);
    expect(find.text('LES MATCHS'), findsOneWidget);
    expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
    expect(find.text("AUJOURD'HUI"), findsOneWidget);
    expect(find.text('DEMAIN'), findsNWidgets(2));
    expect(find.text('EN CE MOMENT'), findsOneWidget);
    await tester.tap(find.text('REGARDER'));
    expect(urls, ['https://youtube.com/live/dvcr']);

    key.currentState!.selectSubTab(1);
    await tester.pumpAndSettle();
    expect(find.text('SAM 5 DÉC'), findsWidgets);
    expect(find.text('2 – 0'), findsOneWidget);
    expect(find.text('VICTOIRE'), findsWidgets);
    await tester.tap(find.text('REPLAY').first);
    expect(opened, ['replay:r1_thaon']);
    // Vue Tous : les matchs hors Sedan apparaissent aussi.
    expect(find.textContaining('AMNÉVILLE'), findsOneWidget);
  });

  testWidgets('onglet R2 → classement R2 ; Coupes sans Classement',
      (tester) async {
    final key = await pump(tester, month: false);
    await tester.tap(find.widgetWithText(DvcrWordmarkTab, 'RÉGIONAL 2'));
    await tester.pumpAndSettle();
    expect(find.text('CHARLEVILLE B'), findsOneWidget);
    expect(find.text('BAR-LE-DUC FC'), findsNothing);
    expect(find.text('Classement'), findsOneWidget);

    key.currentState!.selectSubTab(2);
    await tester.pumpAndSettle();
    expect(find.text('TABLEAU R2'), findsOneWidget);
    await tester.tap(find.text('Récap'));
    await tester.pumpAndSettle();
    expect(find.text('RÉCAP SAISON'), findsOneWidget);
    expect(find.text('Effectif'), findsOneWidget);
    await tester.tap(find.text('Effectif'));
    await tester.pumpAndSettle();
    expect(find.text('EFFECTIF R2'), findsOneWidget);

    await tester.tap(find.widgetWithText(DvcrWordmarkTab, 'COUPES'));
    await tester.pumpAndSettle();
    expect(find.text('Classement'), findsNothing);
    expect(find.text('Effectif'), findsNothing);
    expect(find.text('À venir'), findsOneWidget);
    expect(find.text('Passés'), findsOneWidget);
    expect(find.text('Récap'), findsOneWidget);
    expect(find.text('ÉMISSION'), findsNothing);
    expect(find.text('DVCR FC'), findsNothing);
  });

  testWidgets('Tous = toutes équipes ; Favoris filtre ; vide sans choix',
      (tester) async {
    final picked = <String>[];
    final fav = ValueNotifier<String?>(null);
    final key = await pump(
      tester,
      month: false,
      favoriteListenable: fav,
      picked: picked,
    );

    key.currentState!.selectSubTab(1);
    await tester.pumpAndSettle();
    expect(find.textContaining('AMNÉVILLE'), findsOneWidget);

    await tester.tap(find.widgetWithText(DvcrWordmarkTab, 'Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('CHOISIS TON ÉQUIPE'), findsOneWidget);

    await tester.tap(find.byTooltip('Choisir mon équipe favorite'));
    await tester.pumpAndSettle();
    expect(find.text('MON ÉQUIPE FAVORITE'), findsOneWidget);
    await tester.tap(find.text('CS SEDAN ARDENNES'));
    await tester.pumpAndSettle();
    expect(picked, ['CS Sedan Ardennes']);
    expect(find.text('CHOISIS TON ÉQUIPE'), findsNothing);
    expect(find.textContaining('AMNÉVILLE'), findsNothing);
    expect(find.text('THAON ES'), findsOneWidget);
  });

  testWidgets('carte liste : lancé → DIRECT, à venir → DEMAIN + heure',
      (tester) async {
    final now = paris(2026, 12, 12, 18, 35);
    final match = fixtureMatch(
      'demain',
      sedan,
      'SAS Épinal B',
      paris(2026, 12, 13, 2, 28),
    );
    final entry = CalendarEntry.match(match, category: CalendarCat.r1);

    Future<void> show(LiveHubState hub) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CalendarV2EntryCard(
              entry: entry,
              now: now,
              categories: const [],
              hooks: CalendarV2Hooks(
                openMatch: (_, MatchModel m) => opened.add(m.id),
                openReplay: (_, MatchModel m) => opened.add('replay:${m.id}'),
                openUrl: (_, url) => urls.add(url),
                classement: (_, r2) => Text(r2 ? 'TABLEAU R2' : 'TABLEAU R1'),
                recap: (_, __) => const Text('RÉCAP SAISON'),
                effectif: (_, __) => const Text('EFFECTIF'),
                prono: (_, __, canStart) => canStart
                    ? const Text('Faire mon prono')
                    : const SizedBox.shrink(),
              ),
              liveHub: hub,
            ),
          ),
        ),
      );
    }

    await show(LiveHubState.empty);
    expect(find.text('DEMAIN'), findsOneWidget);
    expect(find.text('02:28'), findsOneWidget);
    expect(find.text('DIRECT'), findsNothing);
    expect(find.text('Faire mon prono'), findsOneWidget);
    // Skin CSSA : pastille discrète sur les matchs Sedan uniquement.
    expect(find.text('CSSA'), findsOneWidget);

    await show(
      const LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'demain',
        scoreHome: 0,
        scoreAway: 0,
      ),
    );
    expect(find.text('DIRECT'), findsOneWidget);
    expect(find.text('EN CE MOMENT'), findsOneWidget);
    expect(find.text('DEMAIN'), findsNothing);
    expect(find.text('02:28'), findsNothing);
    expect(find.text('0 – 0'), findsNothing);
    expect(find.text('Faire mon prono'), findsNothing);
    expect(find.text('Partager'), findsNothing);

    await show(
      const LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        liveMatchId: 'demain',
        matchStreamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      ),
    );
    expect(find.text('DIRECT'), findsOneWidget);
    expect(find.text('Partager'), findsOneWidget);
    expect(find.text('Faire mon prono'), findsNothing);
  });

  testWidgets('vue mois : tout le planning, sans puces', (tester) async {
    final key = await pump(tester, month: false);
    await tester.tap(find.widgetWithText(DvcrWordmarkTab, 'RÉGIONAL 1'));
    await tester.pumpAndSettle();
    expect(find.text('À venir'), findsOneWidget);
    expect(find.text('10h30'), findsNothing);

    key.currentState!.showMonth();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DvcrWordmarkTab), findsNothing);
    expect(find.text('À venir'), findsNothing);
    expect(find.text('10h30'), findsOneWidget);
    expect(find.text('20h'), findsOneWidget);
    expect(find.text('14h30'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^27,')));
    await tester.pumpAndSettle();
    expect(find.text('DVCR FC — MATCH DES SUPPORTERS'), findsOneWidget);
  });

  testWidgets('onglet Calendrier : liste À venir, R1 ou Favoris', (tester) async {
    final key = await pump(tester, month: true);
    key.currentState!.showListLanding();
    await tester.pump();
    expect(find.text('À venir'), findsOneWidget);
    expect(find.byType(DvcrWordmarkTab), findsWidgets);
    expect(
      tester
          .widget<DvcrWordmarkTab>(
            find.widgetWithText(DvcrWordmarkTab, 'RÉGIONAL 1'),
          )
          .selected,
      isTrue,
    );

    final fav = ValueNotifier<String?>('CS Sedan Ardennes');
    final keyFav = await pump(tester, month: true, favoriteListenable: fav);
    keyFav.currentState!.showListLanding();
    await tester.pump();
    expect(find.text('À venir'), findsOneWidget);
    expect(
      tester
          .widget<DvcrWordmarkTab>(
            find.widgetWithText(DvcrWordmarkTab, 'Favoris'),
          )
          .selected,
      isTrue,
    );
  });
}
