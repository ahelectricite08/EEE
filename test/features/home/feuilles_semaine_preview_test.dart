// Aperçus des feuilles « Cette semaine » (carte riche + actions) en PNG.
//
//   flutter test test/features/home/feuilles_semaine_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit dans docs/mockups/accueil_v2/. Ignoré sans le define (CI inchangée).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _outDir = 'docs/mockups/accueil_v2';
const _size = Size(390, 844);
const _dpr = 3.0;
const _topInset = 47.0;
const _bottomInset = 34.0;

/// Mercredi 13 janv. 2027, 10:00 à Paris.
final _now = DateTime.utc(2027, 1, 13, 9);

DateTime _paris(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2027, 1, day, hour - 1, minute);

MatchModel _m(
  String id,
  String t1,
  String t2,
  DateTime date, {
  String competition = 'Régional 1',
  String? lieu,
  String? ville,
  String? youtubeUrl,
}) =>
    MatchModel(
      id: id,
      team1: t1,
      team2: t2,
      date: date,
      competition: competition,
      status: MatchStatus.upcoming,
      lieu: lieu,
      ville: ville,
      youtubeUrl: youtubeUrl,
    );

final _sedan = _m(
  'r1_j15',
  'Sedan Ardennes CS',
  'Epernay Champagne RC',
  _paris(16, 18, 30),
  lieu: 'Stade Louis-Dugauguez',
  ville: 'Sedan',
  youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
);

final _pool = <MatchModel>[
  _m('mon', 'Reims Sainte-Anne', 'Sedan Ardennes CS', _paris(11, 20)),
  _sedan,
  _m('sat2', 'Charleville AS Prix', 'SAS Épinal B', _paris(16, 18, 30)),
  _m('fff_r2_sat', 'Sedan Ardennes CS 2', 'Revin Rocroi', _paris(16, 15),
      competition: 'Régional 2', lieu: 'Stade Emile-Albeau'),
];

final _events = <CalendarEvent>[
  CalendarEvent(
    id: 'debrief',
    title: 'Le Débrief DVCR',
    category: 'emission',
    startsAt: _paris(16, 21),
    endsAt: _paris(16, 22),
    youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
  ),
];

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
  const barlow = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'];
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

/// Fond : la carte « À l’affiche » et le bandeau de la semaine, sous le voile.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: HomeTheme.scaffold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: _topInset + 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            child: HomeAfficheCard(
              state: HomeAfficheState.next(match: _sedan),
              now: _now,
              onTap: () {},
            ),
          ),
          const SizedBox(height: 22),
          HomeWeekStrip(
            weekOffset: 0,
            monday: homeWeekMondayAt(_now, 0),
            controller: PageController(initialPage: homeWeekPageForOffset(0)),
            weekAt: (o) => buildHomeWeek(
              now: _now,
              weekOffset: o,
              matches: filterHomeWeekMatches(_pool, HomeWeekFilter.tous),
              events: _events,
            ),
            filter: HomeWeekFilter.tous,
            onFilterChanged: (_) {},
            onDayTap: (_) {},
          ),
        ],
      ),
    );
  }
}

Widget _withSheet(Widget sheet) => SizedBox.fromSize(
      size: _size,
      child: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          const Positioned.fill(child: ColoredBox(color: Color(0x8A0A1C18))),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: _size.height * 0.88),
              child: Material(
                color: HomeTheme.scaffold,
                shape: homeSheetShape,
                clipBehavior: Clip.antiAlias,
                child: MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(bottom: _bottomInset),
                  ),
                  child: sheet,
                ),
              ),
            ),
          ),
        ],
      ),
    );

Future<void> _shoot(WidgetTester tester, String name, Widget child) async {
  final key = GlobalKey();
  tester.view.physicalSize = _size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = const FakeViewPadding(
    top: _topInset * _dpr,
    bottom: _bottomInset * _dpr,
  );
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Material(
          color: HomeTheme.scaffold,
          child: SizedBox.fromSize(size: _size, child: child),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

List<HomeSheetAction> _upcomingActions() => [
      HomeSheetAction(
        icon: Icons.notifications_rounded,
        title: 'Me rappeler',
        subtitle: 'Notification 1h avant le coup d’envoi',
        toggleValue: true,
        onToggle: (_) {},
      ),
      HomeSheetAction.youtube(onTap: () {}),
      const HomeSheetAction(
        icon: Icons.mic_none_rounded,
        title: 'L’avant-match DVCR',
        subtitle: 'Dès 18:00 · YouTube',
      ),
      const HomeSheetAction(
        icon: Icons.article_outlined,
        title: 'Voir la fiche du match',
        subtitle: 'Compo, stats, infos pratiques',
      ),
      const HomeSheetAction(
        icon: Icons.ios_share_rounded,
        title: 'Partager ce match',
      ),
    ];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('aperçus feuilles semaine', (tester) async {
    await tester.runAsync(_loadFonts);

    HomeWeekDay saturday(List<MatchModel> matches, List<CalendarEvent> ev) =>
        buildHomeWeek(now: _now, matches: matches, events: ev)[5];

    await _shoot(
      tester,
      '15_feuille_match_a_venir',
      _withSheet(
        HomeWeekDaySheetBody(
          day: saturday([_sedan], const []),
          now: _now,
          detailBuilder: (_, __) =>
              HomeSheetActionGroup(actions: _upcomingActions()),
        ),
      ),
    );
    await _shoot(
      tester,
      '16_feuille_jour_multiple',
      _withSheet(
        HomeWeekDaySheetBody(
          day: saturday(_pool, _events),
          now: _now,
        ),
      ),
    );
  }, skip: !_enabled);
}
