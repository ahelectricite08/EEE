// Aperçus Accueil V2 (À l’affiche, semaine, feuille « En direct ») en PNG.
//
//   flutter test test/features/home/accueil_v2_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit dans docs/mockups/accueil_v2/. Ignoré sans le define (CI inchangée).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shell_header.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/models/match_lineup.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/widgets/live_compo_sheet.dart';
import 'package:dvcr/widgets/live_public_stats_sheet.dart';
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

/// Mercredi 16 déc. 2026, 10:00 à Paris.
final _now = DateTime.utc(2026, 12, 16, 9);

DateTime _paris(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour - 1, minute);

MatchModel _m(
  String id,
  String t1,
  String t2,
  DateTime date, {
  String competition = 'Régional 1',
  MatchStatus status = MatchStatus.upcoming,
  int? s1,
  int? s2,
  String? lieu,
}) =>
    MatchModel(
      id: id,
      team1: t1,
      team2: t2,
      date: date,
      competition: competition,
      status: status,
      score1: s1,
      score2: s2,
      lieu: lieu,
    );

final _nextMatch = _m(
  'r1_j14',
  'CS Sedan Ardennes',
  'ASPTT Châlons',
  _paris(19, 15),
  lieu: 'Stade Louis-Dugauguez',
);

final _liveMatch = _m(
  'cge_8',
  'CS Sedan Ardennes',
  'FC Saint-Dizier',
  _paris(16, 20),
  competition: 'Coupe Grand Est',
  status: MatchStatus.live,
);

final _weekPool = <MatchModel>[
  _m('mon1', 'Reims Sainte-Anne', 'CS Sedan Ardennes', _paris(14, 20),
      status: MatchStatus.finished, s1: 1, s2: 2),
  _liveMatch,
  _m('fri1', 'Charleville AS Prix', 'SAS Épinal B', _paris(18, 20)),
  _nextMatch,
  _m('sat2', 'FC Saint-Dizier', 'US Raon B', _paris(19, 18)),
  _m('sat3', 'ASPV Strasbourg', 'Thionville Lusitanos B', _paris(19, 18)),
  _m('sat4', 'Lunéville FC', 'Bar-le-Duc FC', _paris(19, 18)),
  _m('sat5', 'FC Metz C', 'Amnéville CSO', _paris(19, 19)),
  _m('fff_r2_sun1', 'CS Sedan Ardennes 2', 'Revin Rocroi', _paris(20, 15),
      competition: 'Régional 2'),
  _m('fff_r2_sun2', 'Givet AS', 'Bogny RC', _paris(20, 15),
      competition: 'Régional 2'),
  _m('sun3', 'Prix-lès-Mézières', 'Fismes FC', _paris(20, 15)),
  // Semaine suivante (aperçu balayage).
  _m('r1_j15', 'SAS Épinal B', 'CS Sedan Ardennes', _paris(26, 18),
      lieu: 'Stade de la Colombière'),
  _m('nxt2', 'Reims Sainte-Anne', 'ASPTT Châlons', _paris(26, 18)),
  _m('fff_r2_nxt', 'Revin Rocroi', 'CS Sedan Ardennes 2', _paris(27, 15),
      competition: 'Régional 2'),
  _m('cge_9', 'CS Sedan Ardennes', 'US Raon', _paris(23, 20),
      competition: 'Coupe Grand Est'),
];

final _calendarEvents = <CalendarEvent>[
  CalendarEvent(
    id: 'debrief',
    title: 'Le Débrief DVCR — spécial Coupe',
    category: 'emission',
    startsAt: _paris(17, 20),
    endsAt: _paris(17, 21, 30),
    youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
    description:
        'Retour sur la qualif’ face à Saint-Dizier, les notes des joueurs '
        'et vos questions en direct dans le chat YouTube.',
  ),
  CalendarEvent(
    id: 'dvcrfc',
    title: 'DVCR FC – Les Ardennais du Dimanche',
    category: 'dvcr_fc',
    startsAt: _paris(20, 10, 30),
    youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
  ),
  CalendarEvent(
    id: 'avant',
    title: 'L’avant-match Sedan – Épinal',
    category: 'emission',
    startsAt: _paris(26, 17, 30),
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

  const inter = [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
  ];
  const barlow = [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black',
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

/// Bandeau DVCR (même recette que l’app : photo + voile + masthead + filet vert).
class _PreviewHero extends StatelessWidget {
  final bool live;
  const _PreviewHero({this.live = false});

  @override
  Widget build(BuildContext context) {
    const bodyH = 136.0;
    const h = _topInset + 48 + bodyH + HomeTheme.stripeHeight;
    Widget icon(IconData i) => Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(26),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withAlpha(70)),
          ),
          child: Icon(i, size: 19, color: Colors.white),
        );
    return SizedBox(
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/IMG_0842.JPG',
            fit: BoxFit.cover,
            alignment: const Alignment(-1, 0.6),
            cacheWidth: 1170,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.30),
                  Colors.black.withValues(alpha: 0.06),
                  Colors.black.withValues(alpha: 0.52),
                  Colors.black.withValues(alpha: 0.70),
                ],
                stops: const [0.0, 0.34, 0.78, 1.0],
              ),
            ),
          ),
          Positioned(
            top: _topInset + 6,
            left: 12,
            right: 12,
            child: Row(
              children: [
                icon(Icons.public_rounded),
                if (live) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: HomeTheme.red,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'EN DIRECT',
                      style: HomeType.kicker.copyWith(color: Colors.white),
                    ),
                  ),
                ],
                const Spacer(),
                icon(Icons.search_rounded),
                const SizedBox(width: 8),
                icon(Icons.person_rounded),
              ],
            ),
          ),
          Positioned(
            left: HomeTheme.gutter - 4,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 44, height: 2, color: HomeTheme.accent),
                const SizedBox(height: 10),
                // Pas de BlackItalic embarqué : même repli que l’app (famille + italique synthétique).
                Text(
                  'DVCR',
                  style: const TextStyle(
                    fontFamily: 'BarlowCondensed',
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    height: 0.86,
                    letterSpacing: -0.8,
                    color: HomeTheme.heroText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'LE MÉDIA 800% CSSA',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 1.0,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: HomeTheme.stripeHeight,
            child: ColoredBox(color: HomeTheme.accent),
          ),
        ],
      ),
    );
  }
}

class _PreviewPage extends StatelessWidget {
  final HomeAfficheState state;
  final HomeWeekFilter filter;
  final int weekOffset;
  final List<CalendarEvent> events;

  const _PreviewPage({
    required this.state,
    required this.filter,
    this.weekOffset = 0,
    this.events = const [],
  });

  @override
  Widget build(BuildContext context) {
    List<HomeWeekDay> weekAt(int offset) => buildHomeWeek(
          now: _now,
          weekOffset: offset,
          matches: filterHomeWeekMatches(_weekPool, filter),
          events: events,
        );
    const news = [
      ('assets/images/terrain.jpg', 'Avant-match', 'Sedan – Châlons : le CSSA veut finir 2026 en tête'),
      ('assets/images/stadebogny.jpg', 'Coulisses', 'Une soirée au Dugauguez avec les bénévoles'),
      ('assets/images/IMG_0842.JPG', 'Analyse', 'Pressing, transitions : ce qui a changé depuis octobre'),
    ];
    const dates = ['Il y a 3h', 'Hier', '12 déc 2026'];
    return ColoredBox(
      color: HomeTheme.scaffold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PreviewHero(live: state.isLive),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            child: HomeAfficheCard(
              state: state,
              now: _now,
              onTap: () {},
              onAvantMatchTap: () {},
              liveActions: state.isLive
                  ? const [
                      HomeLiveChip(
                        icon: Icons.bar_chart_rounded,
                        label: 'STATS',
                      ),
                      HomeLiveChip(
                        icon: Icons.groups_rounded,
                        label: 'COMPO',
                      ),
                    ]
                  : const [],
            ),
          ),
          const SizedBox(height: 22),
          HomeWeekStrip(
            weekOffset: weekOffset,
            monday: homeWeekMondayAt(_now, weekOffset),
            controller: PageController(
              initialPage: homeWeekPageForOffset(weekOffset),
            ),
            weekAt: weekAt,
            filter: filter,
            onFilterChanged: (_) {},
            onDayTap: (_) {},
            onBackToToday: weekOffset == 0 ? null : () {},
          ),
          const HomeFeedRule(),
          HomeSectionHeader(
            title: 'LES DERNIÈRES ACTUS',
            icon: Icons.article_outlined,
            showBadge: false,
            onSeeAll: () {},
          ),
          SizedBox(
            height: HomeNewsRailCard.height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
              itemCount: news.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => HomeNewsRailCard(
                image: Image.asset(
                  news[i].$1,
                  fit: BoxFit.cover,
                  cacheWidth: 264,
                ),
                kicker: news[i].$2,
                title: news[i].$3,
                dateLabel: dates[i],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

HomeAfficheState get _liveState => HomeAfficheState.live(
      match: _liveMatch,
      scoreHome: 2,
      scoreAway: 1,
      minuteLabel: '67’',
      watchUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      liveDetails: const HomeLiveDetails(
        events: [
          HomeLiveEvent(type: 'goal', minute: 58, label: 'Diallo', homeSide: true),
          HomeLiveEvent(type: 'goal', minute: 23, label: 'Martin', homeSide: true),
          HomeLiveEvent(type: 'goal', minute: 41, label: 'Roux', homeSide: false),
        ],
        yellowAway: 2,
        yellowHome: 1,
        statsAvailable: true,
        lineupAvailable: true,
      ),
    );

HomeAfficheState get _nextState => HomeAfficheState.next(match: _nextMatch);

List<HomeSheetAction> _liveActions() => const [
      HomeSheetAction(
        icon: Icons.play_arrow_rounded,
        title: 'Regarder en direct',
        subtitle: 'YouTube DVCR',
        primary: true,
      ),
      HomeSheetAction(
        icon: Icons.article_outlined,
        title: 'Voir la fiche du match',
        subtitle: 'Compo, stats, infos pratiques',
      ),
      HomeSheetAction(icon: Icons.ios_share_rounded, title: 'Partager ce match'),
    ];

List<HomeSheetAction> _nextActions() => const [
      HomeSheetAction(
        icon: Icons.notifications_none_rounded,
        title: 'Activer le rappel',
        subtitle: 'Notif avant le coup d’envoi',
        primary: true,
      ),
      HomeSheetAction(
        icon: Icons.sports_soccer_rounded,
        title: 'Faire mon prono',
        subtitle: 'Score, buteur, homme du match',
      ),
      HomeSheetAction(
        icon: Icons.article_outlined,
        title: 'Voir la fiche du match',
        subtitle: 'Compo, stats, infos pratiques',
      ),
    ];

Widget _withSheet(Widget page, Widget sheet) => SizedBox.fromSize(
      size: _size,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: double.infinity,
                child: page,
              ),
            ),
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0x8A0A1C18))),
          Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: HomeTheme.scaffold,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              clipBehavior: Clip.antiAlias,
              child: sheet,
            ),
          ),
        ],
      ),
    );

/// `--dart-define=DVCR_MOCKUP_ONLY=01_accueil_prochain_match,07_semaine_avec_emission`
const _only = String.fromEnvironment('DVCR_MOCKUP_ONLY');

Future<void> _shoot(WidgetTester tester, String name, Widget child) async {
  if (_only.isNotEmpty && !_only.split(',').contains(name)) return;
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
          child: SizedBox.fromSize(
            size: _size,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: double.infinity,
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 10), onTimeout: () {});
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  // Débordements transitoires (police pas encore métrée) : le PNG reste la preuve.
  while (tester.takeException() != null) {}

  debugPrint('[preview] $name: rendu');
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

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('aperçus Accueil V2', (tester) async {
    await tester.runAsync(_loadFonts);

    await _shoot(
      tester,
      '01_accueil_prochain_match',
      _PreviewPage(state: _nextState, filter: HomeWeekFilter.favoris),
    );
    await _shoot(
      tester,
      '02_accueil_direct',
      _PreviewPage(state: _liveState, filter: HomeWeekFilter.tous),
    );
    await _shoot(
      tester,
      '03_feuille_en_direct',
      _withSheet(
        _PreviewPage(state: _liveState, filter: HomeWeekFilter.tous),
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: _bottomInset),
          ),
          child: HomeAfficheSheetBody(
            state: _liveState,
            actions: _liveActions(),
            now: _now,
          ),
        ),
      ),
    );
    await _shoot(
      tester,
      '04_feuille_a_l_affiche',
      _withSheet(
        _PreviewPage(state: _nextState, filter: HomeWeekFilter.favoris),
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: _bottomInset),
          ),
          child: HomeAfficheSheetBody(
            state: _nextState,
            actions: _nextActions(),
            now: _now,
          ),
        ),
      ),
    );
    final day = buildHomeWeek(
      now: _now,
      matches: filterHomeWeekMatches(_weekPool, HomeWeekFilter.tous),
    )[5];
    await _shoot(
      tester,
      '05_feuille_jour_samedi',
      _withSheet(
        _PreviewPage(state: _nextState, filter: HomeWeekFilter.tous),
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: _bottomInset),
          ),
          child: HomeWeekDaySheetBody(day: day, now: _now),
        ),
      ),
    );
    await _shoot(
      tester,
      '06_semaine_prochaine_swipe',
      _PreviewPage(
        state: _nextState,
        filter: HomeWeekFilter.tous,
        weekOffset: 1,
        events: _calendarEvents,
      ),
    );
    await _shoot(
      tester,
      '07_semaine_avec_emission',
      _PreviewPage(
        state: _nextState,
        filter: HomeWeekFilter.favoris,
        events: _calendarEvents,
      ),
    );
    await _shoot(
      tester,
      '08_feuille_evenement',
      _withSheet(
        _PreviewPage(
          state: _nextState,
          filter: HomeWeekFilter.favoris,
          events: _calendarEvents,
        ),
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: _bottomInset),
          ),
          child: HomeCalendarEventSheetBody(
            event: _calendarEvents.first,
            category: kDefaultCalendarCategories.first,
            now: _now,
            onWatch: () {},
          ),
        ),
      ),
    );
    await _shoot(
      tester,
      'stats_live_sheet',
      _withSheet(
        _PreviewPage(state: _liveState, filter: HomeWeekFilter.tous),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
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
              'tirsCadres1': 4,
              'tirsCadres2': 2,
              'corners1': 5,
              'corners2': 3,
              'fautes1': 9,
              'fautes2': 11,
            },
          ),
        ),
      ),
    );
    await _shoot(
      tester,
      'compo_live_sheet',
      _withSheet(
        _PreviewPage(state: _liveState, filter: HomeWeekFilter.tous),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: LiveCompoView(
            team1: 'CS Sedan Ardennes',
            team2: 'FC Saint-Dizier',
            lineups: MatchLineups(
              home: MatchLineupSide(
                formation: '4-2-3-1',
                coach: 'Joubert',
                starters: [
                  '1 Leroy',
                  '4 Bernard',
                  '5 Morel',
                  '2 Petit',
                  '3 Robert',
                  '6 Garcia',
                  '8 Martin',
                  '10 Diallo',
                  '7 Simon',
                  '11 Laurent',
                  '9 Roux',
                ],
                substitutes: ['12 Blanc', '14 Noel', '16 Adam'],
              ),
              away: MatchLineupSide(
                formation: '4-4-2',
                coach: 'Mercier',
                starters: [
                  '1 Blanc',
                  '2 Colin',
                  '4 Noel',
                  '5 Fabre',
                  '3 Henry',
                  '6 Robin',
                  '8 Mercier',
                  '10 Chevalier',
                  '7 Bonnet',
                  '11 Girard',
                  '9 Masson',
                ],
                substitutes: ['13 Dupont', '15 Lefevre'],
              ),
            ),
          ),
        ),
      ),
    );
    await _shoot(
      tester,
      '09_affiche_emission_direct',
      _PreviewPage(
        state: HomeAfficheState.event(
          event: _calendarEvents.first,
          eventCategory: kDefaultCalendarCategories.first,
          watchUrl: _calendarEvents.first.youtubeUrl,
        ),
        filter: HomeWeekFilter.favoris,
        events: _calendarEvents,
      ),
    );
  }, skip: !_enabled);
}
