// Aperçus des panneaux live R1 (carte, homme du match, note / stats / compo).
//
//   flutter test test/features/home/live_r1_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/live_r1/. Ignoré sans le define (CI inchangée).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_match_sheet_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/sedan_squad.dart';
import 'package:dvcr/theme/app_colors.dart';
import 'package:dvcr/widgets/live_interaction_card_ui.dart';
import 'package:dvcr/widgets/xi_mini_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _outDir = 'docs/mockups/live_r1';
const _dpr = 3.0;

final _now = DateTime(2026, 12, 19, 19, 12);

MatchModel get _liveMatch => MatchModel(
      id: 'r1_live',
      team1: 'CS Sedan Ardennes',
      team2: 'Reims Sainte-Anne',
      date: DateTime(2026, 12, 19, 18),
      competition: 'Régional 1',
      status: MatchStatus.live,
      youtubeUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      lieu: 'Stade Louis-Dugauguez',
    );

HomeAfficheState get _liveState => HomeAfficheState.live(
      match: _liveMatch,
      scoreHome: 1,
      scoreAway: 0,
      minuteLabel: '67’',
      watchUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      liveDetails: const HomeLiveDetails(
        events: [
          HomeLiveEvent(
            type: 'goal',
            minute: 58,
            label: 'Diallo',
            homeSide: true,
          ),
          HomeLiveEvent(
            type: 'yellow',
            minute: 41,
            label: 'Martin',
            homeSide: false,
          ),
        ],
        yellowHome: 1,
        yellowAway: 1,
        statsAvailable: true,
        lineupAvailable: true,
      ),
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

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget child, {
  required Size size,
  String? outPath,
}) async {
  final key = GlobalKey();
  tester.view.physicalSize = size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Material(
          color: HomeTheme.scaffold,
          child: SizedBox.fromSize(size: size, child: child),
        ),
      ),
    ),
  );

  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 8), onTimeout: () {});
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  while (tester.takeException() != null) {}

  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(outPath ?? '$_outDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

Widget _pad(Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: child,
    );

Widget _liveCard() => HomeAfficheCard(
      state: _liveState,
      now: _now,
      onTap: () {},
      liveActions: const [
        HomeLiveChip(icon: Icons.bar_chart_rounded, label: 'STATS'),
        HomeLiveChip(icon: Icons.groups_rounded, label: 'COMPO'),
      ],
    );

class _MotmPreview extends StatelessWidget {
  const _MotmPreview();

  @override
  Widget build(BuildContext context) {
    const players = [
      (n: 1, name: 'Leroy'),
      (n: 4, name: 'Bernard'),
      (n: 5, name: 'Morel'),
      (n: 2, name: 'Petit'),
      (n: 3, name: 'Robert'),
      (n: 6, name: 'Garcia'),
      (n: 8, name: 'Martin'),
      (n: 10, name: 'Diallo'),
      (n: 7, name: 'Simon'),
      (n: 11, name: 'Laurent'),
      (n: 9, name: 'Roux'),
    ];
    return LiveInteractionCardShell(
      fallbackAsset: 'assets/images/deee5e84-aacd-4f95-9c55-ed6b9e26841d.jpg',
      header: const LiveInteractionHeroHeader(
        eyebrow: 'HOMME DU MATCH',
        title: 'Trophée MANEO',
        isLive: true,
        sponsorName: 'MANEO',
        icon: Icons.emoji_events_rounded,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LiveInteractionMetaRow(
            chips: [
              LiveInteractionMetaChip(
                icon: Icons.timer_rounded,
                label: '07:42',
                highlight: true,
              ),
              LiveInteractionMetaChip(
                icon: Icons.how_to_vote_rounded,
                label: '128 votes',
              ),
              LiveInteractionMetaChip(
                icon: Icons.groups_rounded,
                label: '2 équipes',
              ),
              LiveInteractionMetaChip(
                icon: Icons.visibility_off_rounded,
                label: 'Votes masqués',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const LiveInteractionHint(
            text:
                'Choisis ton équipe puis ton joueur. Un seul vote, modifiable tant que le direct est ouvert.',
          ),
          Text(
            'Équipe',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColorsLight.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          LiveInteractionTeamPicker(
            teams: const [
              {'id': 'team_1', 'name': 'CS Sedan Ardennes'},
              {'id': 'team_2', 'name': 'Reims Sainte-Anne'},
            ],
            selectedTeamId: 'team_1',
            enabled: true,
            onTeamSelected: (_) {},
          ),
          const SizedBox(height: 14),
          Text(
            'Joueur',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColorsLight.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final p in players)
                SizedBox(
                  width: 72,
                  child: Column(
                    children: [
                      SedanPlayerFace(
                        player: SedanSquadPlayer(
                          id: 'p${p.n}',
                          name: p.name,
                          number: p.n,
                        ),
                        size: 52,
                        occupied: true,
                        selected: p.name == 'Diallo',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: p.name == 'Diallo'
                              ? AppColorsLight.textPrimary
                              : AppColorsLight.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Ton vote est enregistré',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColorsLight.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotePreview extends StatelessWidget {
  const _NotePreview();

  @override
  Widget build(BuildContext context) {
    return LiveInteractionCardShell(
      fallbackAsset: 'assets/images/deee5e84-aacd-4f95-9c55-ed6b9e26841d.jpg',
      header: const LiveInteractionHeroHeader(
        eyebrow: 'NOTE DU MATCH',
        title: 'CS Sedan Ardennes — Reims Sainte-Anne',
        isLive: true,
        icon: Icons.star_rate_rounded,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LiveInteractionMetaRow(
            chips: [
              LiveInteractionMetaChip(
                icon: Icons.how_to_vote_rounded,
                label: '86 notes',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const LiveInteractionHint(
            text: 'Donne une note de 1 à 10 pour ce match.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var n = 1; n <= 10; n++) _RatingChip(value: n, selected: n == 7),
            ],
          ),
          const SizedBox(height: 10),
          const LiveInteractionResultBanner(text: 'Ta note : 7/10'),
        ],
      ),
    );
  }
}

class _RatingChip extends StatelessWidget {
  final int value;
  final bool selected;

  const _RatingChip({required this.value, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFF9E8) : AppColorsLight.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected
              ? const Color(0xFFC8A436).withAlpha(220)
              : AppColorsLight.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Text(
        '$value',
        style: GoogleFonts.barlowCondensed(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: selected ? AppColors.green : AppColorsLight.textPrimary,
        ),
      ),
    );
  }
}

/// Haut de la feuille réelle `LiveStatsSheet` (ivoire, barres, score).
class _StatsSheetFace extends StatelessWidget {
  const _StatsSheetFace();

  static const _green = Color(0xFF0A4438);
  static const _ink = Color(0xFF173C31);
  static const _muted = Color(0xFF5C6862);
  static const _track = Color(0xFFE4DFD4);
  static const _scoreBg = Color(0xFFF3F0EA);
  static const _gold = Color(0xFFC8A436);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: _track,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.bar_chart_rounded, size: 18, color: _green),
                const SizedBox(width: 8),
                Text(
                  'STATS EN DIRECT',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _green,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.close_rounded, size: 22, color: _muted),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'CS Sedan.',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: _scoreBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _track),
                  ),
                  child: Text(
                    '1  –  0',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Reims S.',
                    textAlign: TextAlign.right,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: _track),
            const SizedBox(height: 12),
            _section('BUTS', Icons.sports_soccer_rounded, _gold),
            _eventLine('Diallo 58\'', ''),
            _section('CARTONS', Icons.credit_card_rounded, const Color(0xFFE8C82A)),
            _bar('JAUNES', '1', '1', const Color(0xFFE8C82A)),
            _section('POSSESSION', Icons.timer_rounded, _gold),
            _bar('POSSESSION', '58%', '42%', _gold),
            _section('TIRS', Icons.sports_soccer_rounded, const Color(0xFF4CAF50)),
            _bar('TOTAL', '11', '6', const Color(0xFF4CAF50)),
            _bar('CADRÉS', '5', '2', const Color(0xFF4CAF50)),
          ],
        ),
      ),
    );
  }

  Widget _section(String label, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Container(height: 1, color: color.withAlpha(50))),
        ],
      ),
    );
  }

  Widget _eventLine(String left, String right) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              left,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
          ),
          const Icon(Icons.sports_soccer_rounded, size: 16, color: _gold),
          Expanded(
            child: Text(
              right,
              textAlign: TextAlign.right,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(String label, String left, String right, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(
                  left,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              SizedBox(
                width: 52,
                child: Text(
                  right,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 4,
              child: Row(
                children: [
                  Expanded(flex: 58, child: ColoredBox(color: color)),
                  Expanded(flex: 42, child: ColoredBox(color: _track)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompoPreview extends StatelessWidget {
  const _CompoPreview();

  @override
  Widget build(BuildContext context) {
    const home = [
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
    ];
    const away = [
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
    ];
    Widget col(String title, List<String> names, {required bool end}) {
      return Expanded(
        child: Column(
          crossAxisAlignment:
              end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: HomeTheme.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            for (final name in names)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  name,
                  textAlign: end ? TextAlign.end : TextAlign.start,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: HomeTheme.ink,
                    height: 1.25,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: HomeTheme.paper(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, size: 16, color: HomeTheme.green),
              const SizedBox(width: 6),
              Text(
                'COMPOSITIONS',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: HomeTheme.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                col('CS SEDAN', home, end: false),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: HomeTheme.hairline,
                ),
                col('REIMS S.-A.', away, end: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _sectionLabel(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: HomeType.kicker),
    );

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('aperçus live R1', (tester) async {
    if (!_enabled) return;
    await tester.runAsync(_loadFonts);

    await _shoot(
      tester,
      '01_live_overlay',
      _pad(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _liveCard(),
            const SizedBox(height: 16),
            HomeSheetActionGroup(
              actions: [
                HomeSheetAction.youtube(live: true),
                const HomeSheetAction(
                  icon: Icons.bar_chart_rounded,
                  title: 'Stats en direct',
                  subtitle: 'Possession, tirs, cartons',
                ),
                const HomeSheetAction(
                  icon: Icons.groups_rounded,
                  title: 'Voir la compo',
                  subtitle: 'Les onze de départ',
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
              ],
            ),
          ],
        ),
      ),
      size: const Size(390, 920),
    );

    await _shoot(
      tester,
      '02_homme_du_match',
      const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: _MotmPreview(),
      ),
      size: const Size(390, 980),
    );

    await _shoot(
      tester,
      '03_note_stats_compo',
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          _sectionLabel('APRÈS LE COUP DE SIFFLET'),
          const _NotePreview(),
          const SizedBox(height: 22),
          _sectionLabel('FEUILLE STATS'),
          const _StatsSheetFace(),
          const SizedBox(height: 22),
          _sectionLabel('COMPO · FICHE MATCH'),
          const _CompoPreview(),
        ],
      ),
      size: const Size(390, 1480),
    );
  });

  testWidgets('feuille admin stats + compo', (tester) async {
    if (!_enabled) return;
    await tester.runAsync(_loadFonts);
    await _shoot(
      tester,
      '01_feuille_stats_compo',
      const _AdminStatsCompoSheet(),
      size: const Size(390, 844),
      outPath: 'docs/mockups/admin_v2/01_feuille_stats_compo.png',
    );
  });
}

/// Feuille admin : coins hauts arrondis, onglet Compo dans la même feuille.
class _AdminStatsCompoSheet extends StatelessWidget {
  const _AdminStatsCompoSheet();

  static const _green = Color(0xFF0A4438);
  static const _ink = Color(0xFF173C31);
  static const _muted = Color(0xFF5C6862);
  static const _track = Color(0xFFE4DFD4);
  static const _scoreBg = Color(0xFFF3F0EA);

  @override
  Widget build(BuildContext context) {
    const homeXi = [
      '1  Leroy',
      '4  Bernard',
      '5  Morel',
      '2  Petit',
      '3  Robert',
      '6  Garcia',
    ];
    return ColoredBox(
      color: const Color(0xFF2C2C2C),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SizedBox(
            height: 700,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _track,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.bar_chart_rounded, size: 18, color: _green),
                      const SizedBox(width: 8),
                      Text(
                        'STATS EN DIRECT',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _green,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.close_rounded, size: 22, color: _muted),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'SEDAN ARD.',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _scoreBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _track),
                        ),
                        child: Text(
                          '0  –  0',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'REIMS S.',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _outline('Mode attente', _green, _green)),
                      const SizedBox(width: 8),
                      Expanded(child: _outline('Vider chiffres', _muted, _track)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: _scoreBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _track),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _seg('Stats', false)),
                        Expanded(child: _seg('Compo', true)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sedan au tap, adversaire : un nom + Entrée',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Afficher sur la carte match',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                      Icon(Icons.toggle_on_rounded, color: _green, size: 36),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'CS SEDAN',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _green,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(height: 2, color: _green),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'REIMS S.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'TITULAIRES  6/11',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final name in homeXi) _chip(name),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _green,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'ENREGISTRER',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _outline(String label, Color fg, Color border) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _seg(String label, bool on) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: on ? _green : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: on ? Colors.white : _muted,
        ),
      ),
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F0EA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _green.withAlpha(80)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
    );
  }
}
