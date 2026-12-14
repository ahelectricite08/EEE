// Aperçus Tribune (onglet Communauté, option B).
//
//   flutter test test/features/community/tribune_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/communaute_v2/B_tribune.png et B_tribune_jour_de_match.png.
import 'package:dvcr/features/community/domain/tribune_hub.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_chat_strip.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_hub_view.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_salon_skin.dart';
import 'package:dvcr/screens/chat/chat_design.dart';
import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/dvcr_mockup_kit.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _w = 390.0;
const _h = 844.0;
const _dpr = 3.0;

final _now = DateTime(2026, 12, 12, 17, 4);

TribunePoll get _poll => const TribunePoll(
      title: 'Meilleur vert du soir ?',
      subtitle: 'Émission Carton Rouge',
      options: [
        TribunePollOption(id: 'a', label: 'Diallo', votes: 62),
        TribunePollOption(id: 'b', label: 'Barry', votes: 28),
        TribunePollOption(id: 'c', label: 'Camara', votes: 10),
      ],
      total: 100,
      active: true,
    );

List<TribuneSupporter> get _supporters => const [
      TribuneSupporter(uid: '1', name: 'Léa M.', xp: 1280, isAdherent: true),
      TribuneSupporter(uid: '2', name: 'Tom B.', xp: 940),
      TribuneSupporter(uid: '3', name: 'Inès P.', xp: 710, isAdherent: true),
      TribuneSupporter(uid: '4', name: 'Hugo R.', xp: 460),
    ];

List<TribuneSalonSummary> _salons() => [
      TribuneSalonSummary(
        salon: const TribuneSalon(id: 'general', name: 'Général', order: 0),
        lastAuthor: 'Léa M.',
        lastText: 'Qui est au stade samedi ?',
        lastUid: '1',
        lastAt: _now.subtract(const Duration(minutes: 12)),
      ),
      TribuneSalonSummary(
        salon: const TribuneSalon(id: 'r1', name: 'Homiris', order: 1),
        lastAuthor: 'Tom B.',
        lastText: 'La compo est tombée.',
        lastUid: '2',
        lastAt: _now.subtract(const Duration(minutes: 40)),
      ),
      TribuneSalonSummary(
        salon: const TribuneSalon(id: 'coupe', name: 'Coupe', order: 2),
        lastAuthor: 'Inès P.',
        lastText: 'On se retrouve à 18 h devant le virage.',
        lastUid: '9',
        lastAt: _now.subtract(const Duration(days: 1, hours: 2)),
      ),
      TribuneSalonSummary(
        salon: const TribuneSalon(id: 'emi', name: 'Émission', order: 3),
        lastAuthor: 'Hugo R.',
        lastText: 'Le débrief est en ligne.',
        lastUid: '4',
        lastAt: _now.subtract(const Duration(hours: 5)),
      ),
      const TribuneSalonSummary(
        salon: TribuneSalon(
          id: 'adh',
          name: 'Adhérents',
          order: 4,
          adherentsOnly: true,
        ),
        lastText: 'ne pas afficher',
      ),
    ];

Widget _page({TribuneLive? live, List<TribuneTickerMessage> ticker = const []}) {
  return TribuneHubView(
    now: _now,
    live: live,
    activityLabel: live == null ? null : 'il y a 2 min',
    ticker: ticker,
    poll: _poll,
    votedOptionId: 'a',
    supporters: _supporters,
    salons: _salons(),
    myUid: 'me',
    seenAt: {'general': _now},
    bottomInset: 108,
    onVote: (_) {},
    onJoinLive: () {},
    onOpenSalon: (_) {},
    onAdhere: () {},
  );
}

TribuneLive get _matchLive => TribuneLive(
      kind: TribuneLiveKind.match,
      statusLabel: "67'",
      onAir: true,
      team1: 'CS Sedan Ardennes',
      team2: 'Charleville',
      scoreHome: 2,
      scoreAway: 1,
      competition: 'Régional 1',
      tone: HomeCompetitionTone.r1,
      lastEvent: 'But · Diallo 58′',
    );

Widget _nav() {
  const tabs = [
    (Icons.home_rounded, 'ACCUEIL', false),
    (Icons.live_tv_rounded, 'TV', false),
    (Icons.emoji_events_rounded, 'CALENDRIER', false),
    (Icons.article_rounded, 'ACTUS', false),
    (Icons.people_rounded, 'CHAT', true),
    (Icons.stadium_rounded, 'PRONOS', false),
  ];
  return Container(
    height: 58,
    decoration: BoxDecoration(
      color: const Color(0xF4F8F6F2),
      borderRadius: BorderRadius.circular(36),
      border: Border.all(color: Colors.white),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.12),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Row(
      children: [
        for (final t in tabs)
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  t.$1,
                  size: 20,
                  color: t.$3 ? homeGreen : homeMutedText,
                ),
                const SizedBox(height: 2),
                Text(
                  t.$2,
                  style: GoogleFonts.inter(
                    fontSize: 8,
                    fontWeight: t.$3 ? FontWeight.w800 : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: t.$3 ? homeGreen : homeMutedText,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

Widget _frame(Widget page) {
  return ColoredBox(
    color: homeBg,
    child: Stack(
      fit: StackFit.expand,
      children: [
        page,
        const Positioned(left: 14, right: 14, bottom: 12, child: _NavSlot()),
      ],
    ),
  );
}

class _NavSlot extends StatelessWidget {
  const _NavSlot();

  @override
  Widget build(BuildContext context) => _nav();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('B_tribune.png', (tester) async {
    await tester.runAsync(loadMockupFonts);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 47 * _dpr, bottom: 34 * _dpr);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: _w,
            height: _h,
            child: _frame(_page()),
          ),
        ),
      ),
    );
    await settleMockupImages(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/communaute_v2/B_tribune.png',
      pixelRatio: _dpr,
    );
  }, skip: !_enabled);

  testWidgets('B_tribune_jour_de_match.png', (tester) async {
    await tester.runAsync(loadMockupFonts);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 47 * _dpr, bottom: 34 * _dpr);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: _w,
            height: _h,
            child: _frame(
              _page(
                live: _matchLive,
                ticker: const [
                  TribuneTickerMessage(
                    author: 'Léa M.',
                    text: 'Allez les verts !',
                  ),
                  TribuneTickerMessage(
                    author: 'Tom B.',
                    text: 'Quel but de Diallo.',
                  ),
                  TribuneTickerMessage(
                    author: 'Inès P.',
                    text: 'On tient le score.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await settleMockupImages(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/communaute_v2/B_tribune_jour_de_match.png',
      pixelRatio: _dpr,
    );
  }, skip: !_enabled);

  testWidgets('B_salon_score.png', (tester) async {
    await tester.runAsync(loadMockupFonts);
    final key = GlobalKey();
    const w = 390.0;
    const h = 88.0;
    tester.view.physicalSize = const Size(w, h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: const ColoredBox(
            color: Color(0xFFF4F0E6),
            child: SizedBox(
              width: w,
              height: h,
              child: Align(
                alignment: Alignment.center,
                child: TribuneChatStripBar(
                  strip: TribuneChatStrip(
                    phase: TribuneChatStripPhase.live,
                    statusLabel: 'LIVE',
                    team1: 'CS Sedan Ardennes',
                    team2: 'EEEEEEEEE',
                    scoreHome: 0,
                    scoreAway: 0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settleMockupImages(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/communaute_v2/B_salon_score.png',
      pixelRatio: _dpr,
    );
  }, skip: !_enabled);

  testWidgets('B_salon_chat.png', (tester) async {
    await tester.runAsync(loadMockupFonts);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(_w, _h) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 47 * _dpr, bottom: 34 * _dpr);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: const SizedBox(
            width: _w,
            height: _h,
            child: _RoomPreview(),
          ),
        ),
      ),
    );
    await settleMockupImages(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await writeMockupPng(
      tester,
      key,
      'docs/mockups/communaute_v2/B_salon_chat.png',
      pixelRatio: _dpr,
    );
  }, skip: !_enabled);
}

class _RoomPreview extends StatelessWidget {
  const _RoomPreview();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: ChatDesign.ivory,
      child: Column(
        children: [
          TribuneRoomBar(
            roomName: 'Tribune DVCR',
            topPad: top,
            onBack: () {},
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
              children: const [
                _RoomDaySeparator(label: "AUJOURD'HUI"),
                _RoomBubble(
                  initials: 'LM',
                  name: 'Léa M.',
                  badge: 'Supporter',
                  text: 'Qui est au stade samedi ?',
                  time: '21:04',
                ),
                _RoomBubble(
                  mine: true,
                  initials: 'AH',
                  name: 'Toi',
                  badge: 'ADH',
                  text: 'J’y serai, virage nord.',
                  time: '21:06',
                ),
                _RoomBubble(
                  initials: 'TB',
                  name: 'Tom B.',
                  badge: 'Supporter',
                  text: 'La compo est tombée.',
                  time: '21:08',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Léa M. écrit un message…',
                style: ChatDesign.meta,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.paddingOf(context).bottom),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 44,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: ChatDesign.paper,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: ChatDesign.hairline),
                    ),
                    child: Text('Écrire… @', style: ChatDesign.body.copyWith(color: ChatDesign.muted)),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: ChatDesign.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomDaySeparator extends StatelessWidget {
  final String label;
  const _RoomDaySeparator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
      child: Row(
        children: [
          const Expanded(child: Divider(color: ChatDesign.hairline, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: GoogleFonts.barlowCondensed(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
                color: ChatDesign.muted,
              ),
            ),
          ),
          const Expanded(child: Divider(color: ChatDesign.hairline, height: 1)),
        ],
      ),
    );
  }
}

class _RoomBubble extends StatelessWidget {
  final bool mine;
  final String initials;
  final String name;
  final String badge;
  final String text;
  final String time;

  const _RoomBubble({
    this.mine = false,
    required this.initials,
    required this.name,
    required this.badge,
    required this.text,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    final plate = Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: ChatDesign.plateBox(mine: mine),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChatDesign.byline.copyWith(
                    color: mine ? ChatDesign.green : ChatDesign.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: ChatDesign.ivory,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: ChatDesign.green,
                  ),
                ),
              ),
              const Spacer(),
              Text(time, style: ChatDesign.meta),
            ],
          ),
          const SizedBox(height: 4),
          Text(text, style: ChatDesign.body),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(mine ? 56 : 12, 8, mine ? 12 : 40, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!mine) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: ChatDesign.green,
              child: Text(
                initials,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: plate),
        ],
      ),
    );
  }
}
