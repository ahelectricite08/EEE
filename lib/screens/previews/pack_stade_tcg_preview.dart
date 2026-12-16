import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import 'pack_stade_tcg_chrome.dart';
import 'pack_stade_tcg_engine.dart';

/// Preview admin — parcours booster façon GentleMates, DA dark vert/rouge DVCR.
class PackStadeTcgPreviewScreen extends StatefulWidget {
  const PackStadeTcgPreviewScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const PackStadeTcgPreviewScreen(),
      ),
    );
  }

  @override
  State<PackStadeTcgPreviewScreen> createState() =>
      _PackStadeTcgPreviewScreenState();
}

enum _Tab { boosters, collection }

/// Flux ouverture plein écran (null = hub tabs).
enum _Flow { slide, reveal, summary }

enum _AlbumFilter { all, owned, missing }

class _PackStadeTcgPreviewScreenState extends State<PackStadeTcgPreviewScreen>
    with TickerProviderStateMixin {
  static const _previewMatchId = 'preview_home_match';

  final _engine = TcgDropEngine();
  TcgPlayerState _player = TcgPlayerState.fresh();
  DateTime _kickoff = DateTime.now().subtract(const Duration(minutes: 20));

  _Tab _tab = _Tab.boosters;
  _Flow? _flow;
  TcgPackResult? _packResult;
  int _revealIndex = 0;
  bool _faceUp = false;
  _AlbumFilter _filter = _AlbumFilter.all;
  double _slideDrag = 0;
  String _search = '';
  final _searchCtrl = TextEditingController();
  int _tearHapticTick = -1;
  /// Distance L→R pour tear complet (plus court = plus naturel).
  static const _tearMaxPx = 170.0;
  static const _tearCommit = 0.52;

  late final AnimationController _packCtrl;
  late final AnimationController _cardCtrl;
  late final AnimationController _burstCtrl;
  late final AnimationController _foilCtrl;
  late final AnimationController _tearSnapCtrl;
  double _tearSnapFrom = 0;

  final Set<String> _freshIds = {};

  @override
  void initState() {
    super.initState();
    _kickoff = DateTime.now().subtract(const Duration(minutes: 20));
    _player = TcgPlayerState.fresh();
    _packCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _cardCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _foilCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    _tearSnapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_tearSnapCtrl.value);
        setState(() => _slideDrag = _tearSnapFrom * (1 - t));
      });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _packCtrl.dispose();
    _cardCtrl.dispose();
    _burstCtrl.dispose();
    _foilCtrl.dispose();
    _tearSnapCtrl.dispose();
    super.dispose();
  }

  void _onTearDragUpdate(double next) {
    _tearSnapCtrl.stop();
    final clamped = next.clamp(0.0, _tearMaxPx);
    final tick = (clamped / _tearMaxPx * 10).floor();
    if (tick != _tearHapticTick && tick > 0) {
      _tearHapticTick = tick;
      HapticFeedback.selectionClick();
    }
    setState(() => _slideDrag = clamped);
  }

  void _onTearDragEnd(DragEndDetails details) {
    final progress = (_slideDrag / _tearMaxPx).clamp(0.0, 1.0);
    final velocity = details.primaryVelocity ?? 0;
    // Commit si assez loin OU fling rapide vers la droite.
    if (progress >= _tearCommit || velocity > 700) {
      _tearHapticTick = -1;
      HapticFeedback.mediumImpact();
      _commitOpen();
      return;
    }
    _tearSnapFrom = _slideDrag;
    _tearHapticTick = -1;
    _tearSnapCtrl.forward(from: 0);
  }

  bool get _windowOpen =>
      tcgPackWindowOpen(kickoff: _kickoff, now: DateTime.now());

  bool get _alreadyOpened =>
      _player.openedMatchIds.contains(_previewMatchId);

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: kTcgSurface,
      ),
    );
  }

  void _startOpen() {
    if (!_windowOpen) {
      _toast('Fenêtre fermée — dispo H-1h30 → H+2h');
      return;
    }
    if (_alreadyOpened) {
      _toast('Booster déjà ouvert pour ce match');
      return;
    }
    setState(() {
      _flow = _Flow.slide;
      _slideDrag = 0;
      _faceUp = false;
    });
  }

  Future<void> _commitOpen() async {
    HapticFeedback.mediumImpact();
    await _packCtrl.forward(from: 0);
    if (!mounted) return;
    try {
      final opened = _engine.openPack(
        state: _player,
        matchId: _previewMatchId,
      );
      HapticFeedback.heavyImpact();
      for (final p in opened.result.pulls) {
        if (p.isNew) _freshIds.add(p.def.id);
      }
      setState(() {
        _player = opened.state;
        _packResult = opened.result;
        _flow = _Flow.reveal;
        _revealIndex = 0;
        _faceUp = false;
      });
      await Future<void>.delayed(const Duration(milliseconds: 280));
      if (!mounted) return;
      await _flipCurrent();
    } on StateError catch (e) {
      setState(() => _flow = null);
      _toast(e.message.isEmpty ? 'Ouverture impossible' : e.message);
    }
  }

  Future<void> _flipCurrent() async {
    final pulls = _packResult?.pulls ?? const <TcgCardPull>[];
    if (pulls.isEmpty) return;
    final pull = pulls[_revealIndex];
    setState(() => _faceUp = true);
    if (pull.def.rarity.index >= TcgRarity.rare.index) {
      _burstCtrl.forward(from: 0);
    }
    await _cardCtrl.forward(from: 0);
    if (pull.def.rarity.index >= TcgRarity.epic.index) {
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _nextReveal() async {
    final pulls = _packResult?.pulls ?? const <TcgCardPull>[];
    if (_revealIndex >= pulls.length - 1) {
      setState(() => _flow = _Flow.summary);
      return;
    }
    setState(() {
      _revealIndex++;
      _faceUp = false;
    });
    HapticFeedback.selectionClick();
    _cardCtrl.reset();
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    await _flipCurrent();
  }

  Future<void> _revealAll() async {
    final pulls = _packResult?.pulls ?? const <TcgCardPull>[];
    while (_revealIndex < pulls.length - 1) {
      setState(() {
        _revealIndex++;
        _faceUp = true;
      });
      await _cardCtrl.forward(from: 0);
    }
    if (!mounted) return;
    setState(() => _flow = _Flow.summary);
  }

  void _closeSummary() {
    setState(() {
      _flow = null;
      _tab = _Tab.collection;
      _packCtrl.reset();
      _cardCtrl.reset();
      _burstCtrl.reset();
    });
  }

  void _shiftKickoff(Duration d) {
    setState(() => _kickoff = _kickoff.add(d));
  }

  void _resetAll() {
    _packCtrl.reset();
    _cardCtrl.reset();
    _burstCtrl.reset();
    setState(() {
      _player = TcgPlayerState.fresh();
      _kickoff = DateTime.now().subtract(const Duration(minutes: 20));
      _flow = null;
      _tab = _Tab.boosters;
      _packResult = null;
      _revealIndex = 0;
      _faceUp = false;
      _filter = _AlbumFilter.all;
      _freshIds.clear();
      _slideDrag = 0;
      _search = '';
      _searchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final inFlow = _flow != null;
    return Scaffold(
      backgroundColor: kTcgBg,
      body: ColoredBox(
        color: kTcgBg,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top chrome GM-style
              if (!inFlow) ...[
                Stack(
                  children: [
                    const TcgAtmosphereHeader(height: 108),
                    Positioned(
                      top: 4,
                      left: 4,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: kTcgIvory),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: TextButton(
                        onPressed: _resetAll,
                        child: Text(
                          'Reset',
                          style: GoogleFonts.inter(
                            color: kTcgMuted,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: _GmTabBar(
                    tab: _tab,
                    onChanged: (t) => setState(() => _tab = t),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: _FragmentsPill(dust: _player.dust),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => setState(() {
                          _flow = null;
                          _slideDrag = 0;
                        }),
                        icon: const Icon(Icons.close_rounded, color: kTcgIvory),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: switch (_flow) {
                    _Flow.slide => _SlideOpenPhase(
                        key: const ValueKey('slide'),
                        drag: _slideDrag,
                        tearMax: _tearMaxPx,
                        onDragUpdate: _onTearDragUpdate,
                        onDragEnd: _onTearDragEnd,
                        onTapOpen: _commitOpen,
                        onLater: () {
                          _tearSnapCtrl.stop();
                          setState(() {
                            _flow = null;
                            _slideDrag = 0;
                            _tearHapticTick = -1;
                          });
                        },
                        animation: _packCtrl,
                      ),
                    _Flow.reveal => _RevealPhase(
                        key: ValueKey('reveal-$_revealIndex-$_faceUp'),
                        pull: _packResult!.pulls[_revealIndex],
                        index: _revealIndex,
                        total: _packResult!.pulls.length,
                        faceUp: _faceUp,
                        cardAnim: _cardCtrl,
                        burstAnim: _burstCtrl,
                        foilAnim: _foilCtrl,
                        onNext: _nextReveal,
                        onRevealAll: _revealAll,
                        onFlip: _flipCurrent,
                      ),
                    _Flow.summary => _SummaryPhase(
                        key: const ValueKey('summary'),
                        result: _packResult!,
                        onClose: _closeSummary,
                      ),
                    null => _tab == _Tab.boosters
                        ? _BoostersHub(
                            key: const ValueKey('hub'),
                            windowOpen: _windowOpen,
                            alreadyOpened: _alreadyOpened,
                            windowLabel: tcgPackWindowLabel(
                              kickoff: _kickoff,
                              now: DateTime.now(),
                            ),
                            kickoff: _kickoff,
                            pityHint: _player.packsSinceRare + 1 >=
                                    TcgDropEngine.hardPityAt
                                ? 'Hard pity : rare garantie'
                                : (_player.packsSinceRare >=
                                        TcgDropEngine.softPityStart
                                    ? 'Soft pity actif'
                                    : null),
                            onOpen: _startOpen,
                            onShiftKickoff: _shiftKickoff,
                          )
                        : _CollectionPhase(
                            key: const ValueKey('col'),
                            player: _player,
                            freshIds: _freshIds,
                            filter: _filter,
                            search: _search,
                            searchCtrl: _searchCtrl,
                            onSearch: (s) => setState(() => _search = s),
                            onFilter: (f) => setState(() => _filter = f),
                            foilAnim: _foilCtrl,
                          ),
                  },
                ),
              ),
              if (!inFlow)
                _GmBottomNav(
                  tab: _tab,
                  onBoosters: () => setState(() => _tab = _Tab.boosters),
                  onCollection: () => setState(() => _tab = _Tab.collection),
                  onClose: () => Navigator.pop(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tabs : BOOSTERS / COLLECTION (+ icons).
class _GmTabBar extends StatelessWidget {
  final _Tab tab;
  final ValueChanged<_Tab> onChanged;

  const _GmTabBar({required this.tab, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _GmTabPill(
                    label: 'BOOSTERS',
                    selected: tab == _Tab.boosters,
                    onTap: () => onChanged(_Tab.boosters),
                  ),
                ),
                Expanded(
                  child: _GmTabPill(
                    label: 'COLLECTION',
                    selected: tab == _Tab.collection,
                    onTap: () => onChanged(_Tab.collection),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GmTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GmTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? kTcgIvory : Colors.transparent,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: selected ? Colors.black : kTcgMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _FragmentsPill extends StatelessWidget {
  final int dust;
  const _FragmentsPill({required this.dust});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF141816),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: kTcgAccent.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_rounded, size: 16, color: kTcgAccent),
            const SizedBox(width: 6),
            Text(
              '$dust POUSSIÈRE',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: kTcgIvory,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '· bientôt disponible',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: kTcgMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom nav façon GM (preview).
class _GmBottomNav extends StatelessWidget {
  final _Tab tab;
  final VoidCallback onBoosters;
  final VoidCallback onCollection;
  final VoidCallback onClose;

  const _GmBottomNav({
    required this.tab,
    required this.onBoosters,
    required this.onCollection,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final cardsSelected = tab == _Tab.collection;
    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        10,
        8,
        10 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.82),
        border: Border(
          top: BorderSide(color: kTcgIvory.withValues(alpha: 0.06)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon: Icons.home_outlined,
            selected: false,
            onTap: onClose,
          ),
          _NavItem(
            icon: Icons.sports_soccer_outlined,
            selected: tab == _Tab.boosters,
            onTap: onBoosters,
          ),
          _NavItem(
            icon: Icons.star_outline_rounded,
            selected: false,
            onTap: onBoosters,
          ),
          _NavItem(
            icon: Icons.style_rounded,
            selected: cardsSelected,
            onTap: onCollection,
          ),
          _NavItem(
            icon: Icons.checkroom_outlined,
            selected: false,
            onTap: () {},
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: selected ? kTcgIvory : kTcgMuted,
            ),
            const SizedBox(height: 4),
            Container(
              width: 18,
              height: 2,
              color: selected ? kTcgIvory : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoostersHub extends StatelessWidget {
  final bool windowOpen;
  final bool alreadyOpened;
  final String windowLabel;
  final DateTime kickoff;
  final String? pityHint;
  final VoidCallback onOpen;
  final ValueChanged<Duration> onShiftKickoff;

  const _BoostersHub({
    super.key,
    required this.windowOpen,
    required this.alreadyOpened,
    required this.windowLabel,
    required this.kickoff,
    required this.pityHint,
    required this.onOpen,
    required this.onShiftKickoff,
  });

  @override
  Widget build(BuildContext context) {
    final canOpen = windowOpen && !alreadyOpened;
    return Column(
      children: [
        const SizedBox(height: 4),
        Text(
          'CHOISIS TON BOOSTER',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: kTcgIvory.withValues(alpha: 0.85),
          ),
        ),
        Expanded(
          child: Center(
            child: Opacity(
              opacity: canOpen ? 1 : 0.42,
              child: TcgPackVisual(width: 340, hero: true),
            )
                .animate()
                .fadeIn(duration: 420.ms)
                .slideY(begin: 0.06, curve: Curves.easeOutCubic, duration: 480.ms),
          ),
        ),
        AnimatedSmoothIndicator(
          activeIndex: 0,
          count: 3,
          effect: const ExpandingDotsEffect(
            dotHeight: 6,
            dotWidth: 6,
            expansionFactor: 3,
            activeDotColor: kTcgAccent,
            dotColor: Color(0xFF3A433E),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          child: Column(
            children: [
              if (pityHint != null) ...[
                Text(pityHint!, style: tcgKicker()),
                const SizedBox(height: 8),
              ],
              Text(
                alreadyOpened
                    ? 'BOOSTER DU JOUR DÉJÀ OUVERT'
                    : (windowOpen
                        ? '1 BOOSTER DOMICILE DISPONIBLE'
                        : 'HORS FENÊTRE MATCH'),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: alreadyOpened ? kTcgMuted : kTcgIvory,
                ),
              ),
              const SizedBox(height: 14),
              TcgSlantCta(
                label: alreadyOpened
                    ? 'DÉJÀ OUVERT'
                    : 'OUVRIR MON BOOSTER',
                onPressed: canOpen ? onOpen : null,
                color: kTcgGreen,
              ),
              const SizedBox(height: 10),
              TcgSlantCta(
                label: 'BOOSTER DE 3 CARTES',
                onPressed: null,
                primary: false,
              ),
              const SizedBox(height: 8),
              PopupMenuButton<String>(
                tooltip: 'Debug fenêtre',
                color: kTcgSurface,
                onSelected: (v) {
                  switch (v) {
                    case '-1':
                      onShiftKickoff(const Duration(hours: -1));
                    case '+1':
                      onShiftKickoff(const Duration(hours: 1));
                    case 'open':
                      final now = DateTime.now();
                      onShiftKickoff(
                        now
                            .subtract(const Duration(minutes: 20))
                            .difference(kickoff),
                      );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: '-1', child: Text('−1h kickoff')),
                  PopupMenuItem(value: '+1', child: Text('+1h kickoff')),
                  PopupMenuItem(value: 'open', child: Text('Ouvrir fenêtre')),
                ],
                child: Text(
                  '$windowLabel · KO ${DateFormat('HH:mm').format(kickoff)}',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: kTcgMuted.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SlideOpenPhase extends StatelessWidget {
  final double drag;
  final double tearMax;
  final ValueChanged<double> onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final VoidCallback onTapOpen;
  final VoidCallback onLater;
  final Animation<double> animation;

  const _SlideOpenPhase({
    super.key,
    required this.drag,
    required this.tearMax,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onTapOpen,
    required this.onLater,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final tear = (drag / tearMax).clamp(0.0, 1.0);
    final shownTear = animation.isAnimating
        ? math.max(tear, Curves.easeIn.transform(animation.value))
        : tear;
    final ready = shownTear >= 0.52;

    void applyDelta(double dx) {
      // Gain un peu amplifié pour que le rip suive mieux le doigt.
      onDragUpdate(drag + dx * 1.15);
    }

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            children: [
              Text(
                'DÉCHIRE LE BOOSTER',
                style: tcgDisplay(size: 28, color: kTcgIvory),
              ),
              const SizedBox(height: 10),
              TcgSwipeTearHint(tear: shownTear)
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .fade(
                    begin: shownTear > 0.08 ? 1 : 0.55,
                    end: 1,
                    duration: 900.ms,
                  ),
              const Spacer(),
              // Grande zone de geste (pack + marge) — plus fiable au doigt.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) {
                  HapticFeedback.selectionClick();
                },
                onHorizontalDragUpdate: (d) {
                  if (d.delta.dx < 0 && drag <= 0) return;
                  applyDelta(d.delta.dx);
                },
                onHorizontalDragEnd: onDragEnd,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  child: TcgPackVisual(
                    pulse: animation.isAnimating ? animation : null,
                    width: 340,
                    hero: true,
                    tearProgress: shownTear,
                    onTap: null,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Rail interactif (même geste)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) {
                  if (d.delta.dx < 0 && drag <= 0) return;
                  applyDelta(d.delta.dx);
                },
                onHorizontalDragEnd: onDragEnd,
                onTapDown: (details) {
                  // Tap sur le rail = avance proportionnelle.
                  final box = context.findRenderObject() as RenderBox?;
                  // Fallback: avance d’un cran.
                  if (box == null) {
                    onDragUpdate((drag + tearMax * 0.2).clamp(0.0, tearMax));
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final railW = c.maxWidth;
                      final thumbX = (shownTear * (railW - 28)).clamp(0.0, railW - 28);
                      return SizedBox(
                        height: 28,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1C221E),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            Container(
                              width: (thumbX + 14).clamp(8.0, railW),
                              height: 8,
                              decoration: BoxDecoration(
                                color: kTcgAccent,
                                borderRadius: BorderRadius.circular(99),
                                boxShadow: [
                                  BoxShadow(
                                    color: kTcgAccent.withValues(alpha: 0.45),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: thumbX,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: kTcgIvory,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ready ? kTcgAccent : kTcgMuted,
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.35),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.swipe_right_alt_rounded,
                                  size: 16,
                                  color: ready ? const Color(0xFF0A1C18) : Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ready
                    ? 'Lâche pour ouvrir'
                    : 'Glisse le booster de gauche à droite →',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: ready ? kTcgAccent : kTcgMuted,
                ),
              ),
              TextButton(
                onPressed: animation.isAnimating ? null : onTapOpen,
                child: Text(
                  'Ouvrir d’un tap (preview)',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: kTcgMuted.withValues(alpha: 0.55),
                  ),
                ),
              ),
              const Spacer(),
              TcgGhostCta(label: 'OUVRIR PLUS TARD', onPressed: onLater),
            ],
          ),
        ),
        Positioned.fill(child: TcgOpenFlash(animation: animation)),
      ],
    );
  }
}

class _RevealPhase extends StatelessWidget {
  final TcgCardPull pull;
  final int index;
  final int total;
  final bool faceUp;
  final Animation<double> cardAnim;
  final Animation<double> burstAnim;
  final Animation<double> foilAnim;
  final VoidCallback onNext;
  final VoidCallback onRevealAll;
  final VoidCallback onFlip;

  const _RevealPhase({
    super.key,
    required this.pull,
    required this.index,
    required this.total,
    required this.faceUp,
    required this.cardAnim,
    required this.burstAnim,
    required this.foilAnim,
    required this.onNext,
    required this.onRevealAll,
    required this.onFlip,
  });

  @override
  Widget build(BuildContext context) {
    final color = TcgChrome.rarityColor(pull.def.rarity);
    final wow = pull.def.rarity.index >= TcgRarity.rare.index;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${index + 1}/$total',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: kTcgMuted,
                ),
              ),
              const Spacer(),
              if (pull.isNew && faceUp)
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.skewX(-0.2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    color: kTcgAccent,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.skewX(0.2),
                      child: Text(
                        'NOUVELLE',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (wow && faceUp)
                  IgnorePointer(
                    child: TcgRevealBurst(animation: burstAnim, color: color),
                  ),
                GestureDetector(
                  onTap: faceUp ? null : onFlip,
                  child: AnimatedBuilder(
                    animation: cardAnim,
                    builder: (context, _) {
                      final t = faceUp
                          ? Curves.easeOutBack
                              .transform(cardAnim.value.clamp(0.0, 1.0))
                          : 0.0;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0014)
                          ..rotateY(faceUp ? (1 - t) * 1.4 : 0)
                          ..scaleByDouble(
                            faceUp ? 0.7 + t * 0.3 : 1,
                            faceUp ? 0.7 + t * 0.3 : 1,
                            1,
                            1,
                          ),
                        child: faceUp
                            ? TcgCardVisual(
                                def: pull.def,
                                large: true,
                                isNew: pull.isNew,
                                dust: pull.dustGained,
                                foilAnim: foilAnim,
                                holo: true,
                              )
                                .animate()
                                .fadeIn(duration: 280.ms)
                                .scale(
                                  begin: const Offset(0.88, 0.88),
                                  curve: Curves.easeOutBack,
                                  duration: 480.ms,
                                )
                            : const TcgCardBackStack()
                                .animate()
                                .shimmer(
                                  duration: 1800.ms,
                                  color: kTcgIvory.withValues(alpha: 0.1),
                                ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (faceUp) ...[
            TcgRaritySignature(
              rarity: pull.def.rarity,
              large: true,
            ),
            if (pull.isNew) ...[
              const SizedBox(height: 6),
              Text(
                pull.def.title,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: kTcgIvory,
                ),
              ),
            ] else ...[
              const SizedBox(height: 6),
              Text(
                'Doublon · +${pull.dustGained} poussière',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kTcgMuted,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TcgSlantCta(
                    label: 'CARTE SUIVANTE',
                    onPressed: onNext,
                    color: kTcgAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TcgSlantCta(
                    label: 'TOUT RÉVÉLER',
                    onPressed: onRevealAll,
                    primary: false,
                  ),
                ),
              ],
            ),
          ] else
            Text(
              'Tape pour retourner',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kTcgMuted,
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .fade(begin: 0.4, end: 1, duration: 800.ms),
        ],
      ),
    );
  }
}

class _SummaryPhase extends StatelessWidget {
  final TcgPackResult result;
  final VoidCallback onClose;

  const _SummaryPhase({
    super.key,
    required this.result,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final news = result.pulls.where((p) => p.isNew).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        children: [
          Text('TON OUVERTURE', style: tcgDisplay(size: 32)),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.62,
              ),
              itemCount: result.pulls.length,
              itemBuilder: (context, i) {
                final p = result.pulls[i];
                return TcgCardVisual(
                  def: p.def,
                  isNew: p.isNew,
                  compact: true,
                  holo: p.def.rarity.index >= TcgRarity.rare.index,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'POUSSIÈRE GAGNÉE',
            style: tcgKicker(color: kTcgMuted),
          ),
          Text(
            '+${result.dustGained}',
            style: tcgDisplay(size: 40, color: kTcgGold),
          ),
          Text(
            '$news NOUVELLE(S) CARTE(S)',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: kTcgIvory,
            ),
          ),
          const SizedBox(height: 16),
          TcgPrimaryCta(label: 'VOIR LA COLLECTION', onPressed: onClose),
        ],
      ),
    );
  }
}

class _CollectionPhase extends StatelessWidget {
  final TcgPlayerState player;
  final Set<String> freshIds;
  final _AlbumFilter filter;
  final String search;
  final TextEditingController searchCtrl;
  final ValueChanged<String> onSearch;
  final ValueChanged<_AlbumFilter> onFilter;
  final Animation<double> foilAnim;

  const _CollectionPhase({
    super.key,
    required this.player,
    required this.freshIds,
    required this.filter,
    required this.search,
    required this.searchCtrl,
    required this.onSearch,
    required this.onFilter,
    required this.foilAnim,
  });

  List<(TcgCardDef def, TcgOwnedCard? owned)> _rows() {
    final q = search.trim().toLowerCase();
    final rows = <(TcgCardDef, TcgOwnedCard?)>[
      for (final def in tcgCatalog) (def, player.owned[def.id]),
    ];
    switch (filter) {
      case _AlbumFilter.all:
        break;
      case _AlbumFilter.owned:
        rows.removeWhere((r) => r.$2 == null);
        break;
      case _AlbumFilter.missing:
        rows.removeWhere((r) => r.$2 != null);
        break;
    }
    if (q.isNotEmpty) {
      rows.removeWhere(
        (r) =>
            !r.$1.title.toLowerCase().contains(q) &&
            !r.$1.subtitle.toLowerCase().contains(q),
      );
    }
    rows.sort((a, b) {
      final r = b.$1.rarity.index.compareTo(a.$1.rarity.index);
      if (r != 0) return r;
      return a.$1.title.compareTo(b.$1.title);
    });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    final pct = player.setTotalCount == 0
        ? 0
        : ((player.setOwnedCount / player.setTotalCount) * 100).round();
    final missingCount = player.setTotalCount - player.setOwnedCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Text('MA PROGRESSION', style: tcgKicker(color: kTcgMuted)),
        const SizedBox(height: 4),
        Text(
          '${player.setOwnedCount} / ${player.setTotalCount}  -  $pct%',
          style: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: kTcgIvory,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: player.setTotalCount == 0
                ? 0
                : player.setOwnedCount / player.setTotalCount,
            minHeight: 5,
            backgroundColor: const Color(0xFF1C221E),
            color: kTcgAccent,
          ),
        ),
        const SizedBox(height: 12),
        // Achievement banner GM-style
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: kTcgGreen.withValues(alpha: 0.85)),
          ),
          child: Text(
            missingCount == 0
                ? 'SET COMPLET — LÉGENDE DU STADE'
                : 'TU ES À $missingCount CARTE${missingCount > 1 ? 'S' : ''} DE COMPLÉTER LE SET « SAISON 2026-2027 »',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kTcgIvory.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Search
        TextField(
          controller: searchCtrl,
          onChanged: onSearch,
          style: GoogleFonts.inter(
            color: kTcgIvory,
            fontWeight: FontWeight.w600,
          ),
          cursorColor: kTcgAccent,
          decoration: InputDecoration(
            hintText: 'Rechercher une carte',
            hintStyle: GoogleFonts.inter(color: kTcgMuted),
            prefixIcon: const Icon(Icons.search, color: kTcgMuted),
            filled: true,
            fillColor: const Color(0xFF141816),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _FilterChip(
              label: 'TOUTES',
              selected: filter == _AlbumFilter.all,
              onTap: () => onFilter(_AlbumFilter.all),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'POSSÉDÉES',
              selected: filter == _AlbumFilter.owned,
              onTap: () => onFilter(_AlbumFilter.owned),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'MANQUANTES',
              selected: filter == _AlbumFilter.missing,
              onTap: () => onFilter(_AlbumFilter.missing),
            ),
            const Spacer(),
            Text(
              '${player.setOwnedCount} / ${player.setTotalCount} CARTES',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: kTcgMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.68,
          ),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final (def, owned) = rows[i];
            final locked = owned == null;
            return TcgCardVisual(
              def: def,
              locked: locked,
              isNew: freshIds.contains(def.id),
              count: owned?.count,
              foilAnim: foilAnim,
              holo: !locked && def.rarity.index >= TcgRarity.epic.index,
            );
          },
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? kTcgIvory : const Color(0xFF141816),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: selected ? Colors.black : kTcgMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class PackStadeTcgPreviewPlate extends StatelessWidget {
  const PackStadeTcgPreviewPlate({super.key});

  @override
  Widget build(BuildContext context) {
    // Fond Sedan + accents néon.
    return Material(
      color: kTcgSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => PackStadeTcgPreviewScreen.open(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kTcgAccent.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: kTcgAccent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kTcgAccent.withValues(alpha: 0.55)),
                ),
                child: const Icon(Icons.style_rounded, color: kTcgAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SAISON 2026-2027 · TCG',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: kTcgIvory,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Boosters · collection · preview',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kTcgMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: kTcgAccent),
            ],
          ),
        ),
      ),
    );
  }
}
