// Aperçus PNG du Calendrier V2 (données fictives, aucun réseau).
//
//   flutter test test/screens/calendar/calendrier_v2_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/calendrier_v2/01_mois.png … 04_classement.png.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/calendar/theme/calendar_theme.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_cards.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_hooks.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_screen.dart';
import 'package:dvcr/models/season_palmares.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/screens/matches/matches_ranking_tab.dart';
import 'package:dvcr/screens/matches/matches_recap_preview_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/calendar_v2_fixtures.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

const _crestColors = <String, Color>{
  'asset:metz': Color(0xFF6B1E2E),
  'asset:chalons': Color(0xFF1F4E8C),
  'asset:thaon': Color(0xFFB8860B),
  'asset:bar': Color(0xFF2E6B3A),
  'asset:epinal': Color(0xFF9E1B32),
  'asset:reims': Color(0xFF14181A),
  'asset:givet': Color(0xFF3D6489),
  'asset:charleville': Color(0xFF0F5C4E),
};

Widget _crest(BuildContext context, String? url, String team, double size) {
  final color = _crestColors[url];
  if (color == null) return CalendarCrestFallback(team: team, size: size);
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: size > 30 ? 2 : 1),
      boxShadow: const [
        BoxShadow(
            color: Color(0x220A1C18), blurRadius: 4, offset: Offset(0, 1)),
      ],
    ),
    child: Text(
      teamInitials(team),
      style: GoogleFonts.barlowCondensed(
        fontSize: size * 0.38,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        height: 1,
      ),
    ),
  );
}

RankingTableRow _row(
  int pos,
  String team,
  int v,
  int n,
  int d,
  int bf,
  int bc,
) =>
    RankingTableRow(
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
      journee: 12,
    );

final _rows = [
  _row(1, 'SAS Épinal B', 8, 3, 1, 24, 10),
  _row(2, sedan, 8, 2, 2, 22, 9),
  _row(3, 'Reims Sainte-Anne', 7, 3, 2, 19, 11),
  _row(4, 'Bar-le-Duc FC', 6, 4, 2, 17, 12),
  _row(5, 'ASPTT Metz', 6, 2, 4, 15, 14),
  _row(6, 'Châlons-en-Champagne', 5, 4, 3, 16, 13),
  _row(7, 'Thaon ES', 5, 2, 5, 14, 15),
  _row(8, 'CSO Amnéville', 4, 4, 4, 13, 14),
  _row(9, 'Prix-lès-Mézières', 3, 4, 5, 11, 17),
  _row(10, 'Givet AS', 3, 3, 6, 10, 18),
];

CalendarV2Hooks _hooks() => CalendarV2Hooks(
      openMatch: (_, __) {},
      openReplay: (_, __) {},
      openUrl: (_, __) {},
      crest: _crest,
      reminder: (_, MatchModel m) => CalendarCardAction(
        icon: m.id == 'r1_epinal'
            ? Icons.notifications_active_rounded
            : Icons.notifications_none_rounded,
        label: m.id == 'r1_epinal' ? 'Rappel activé' : 'Rappel',
        color:
            m.id == 'r1_epinal' ? CalendarTheme.ink : CalendarTheme.textMuted,
        onTap: () {},
      ),
      prono: (_, MatchModel m, upcoming) {
        if (m.id == 'r1_epinal') {
          return CalendarCardAction(
            icon: Icons.sports_soccer_rounded,
            label: 'Faire mon prono',
            color: CalendarTheme.goldDeep,
            onTap: () {},
          );
        }
        if (m.id == 'r1_thaon') {
          return CalendarCardAction(
            icon: Icons.sports_soccer_rounded,
            label: 'Ton prono 2–0 · 3 pts',
            color: CalendarTheme.goldDeep,
            onTap: () {},
          );
        }
        return null;
      },
      classement: (_, __) => MatchesRankingTableView(
        rows: _rows,
        season: '2026-2027',
        leagueLabel: 'Régional 1 · Grand Est',
        favoriteTeam: sedan,
      ),
      recap: (_, __) => MatchesRecapPreviewBody(
        palmares: fakeRecapPalmaresR1(),
        scope: SeasonRecapScope.r1,
      ),
      effectif: (_, __) => const Center(child: Text('EFFECTIF PREVIEW')),
    );

Future<ByteData> _fileBytes(String path) async {
  final bytes = await File(path).readAsBytes();
  return ByteData.view(Uint8List.fromList(bytes).buffer);
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(_fileBytes(f));
    }
    await loader.load();
  }

  const inter = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];
  const barlow = [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black'
  ];
  await family('Inter', [for (final w in inter) 'google_fonts/Inter-$w.ttf']);
  await family('BarlowCondensed', [
    for (final w in barlow) 'google_fonts/BarlowCondensed-$w.ttf',
  ]);
  final exeDir = File(Platform.resolvedExecutable).parent;
  final candidates = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '${exeDir.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final c in candidates) {
    if (File(c).existsSync()) {
      await family('MaterialIcons', [c]);
      break;
    }
  }
}

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  required bool month,
  CalendarV2SubTab subTab = CalendarV2SubTab.upcoming,
  String? favorite,
  Future<void> Function(WidgetTester tester)? afterPump,
}) async {
  tester.view.physicalSize = const Size(_w, _h) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = const FakeViewPadding(top: 47 * _dpr);
  addTearDown(tester.view.reset);

  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: CalendarV2Screen(
          source: FakeCalendarSource(),
          hooks: _hooks(),
          favoriteTeam: () => favorite,
          now: () => fixtureNow,
          initialMonthView: month,
          initialSubTab: subTab,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (afterPump != null) await afterPump(tester);
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 10), onTimeout: () {});
    }
  });
  await tester.pumpAndSettle();

  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('docs/mockups/calendrier_v2/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    debugPrint('[preview] ${file.absolute.path} '
        '(${image.width}×${image.height})');
  });
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadFonts();
  });

  testWidgets('01 mois', (tester) async {
    await _shoot(tester, '01_mois', month: true);
  }, skip: !_enabled);

  testWidgets('02 liste à venir', (tester) async {
    await _shoot(tester, '02_liste_a_venir', month: false);
  }, skip: !_enabled);

  testWidgets('03 liste passés', (tester) async {
    await _shoot(
      tester,
      '03_liste_passes',
      month: false,
      subTab: CalendarV2SubTab.past,
    );
  }, skip: !_enabled);

  testWidgets('04 classement', (tester) async {
    await _shoot(
      tester,
      '04_classement',
      month: false,
      subTab: CalendarV2SubTab.classement,
    );
  }, skip: !_enabled);

  testWidgets('05 équipe favorite', (tester) async {
    await _shoot(
      tester,
      '05_equipe_favorite',
      month: false,
      favorite: sedan,
      afterPump: (t) async {
        await t.tap(find.byTooltip('Mon équipe favorite : $sedan'));
        await t.pumpAndSettle();
      },
    );
  }, skip: !_enabled);

  testWidgets('07 récap', (tester) async {
    await _shoot(
      tester,
      '07_recap',
      month: false,
      subTab: CalendarV2SubTab.recap,
    );
  }, skip: !_enabled);
}
