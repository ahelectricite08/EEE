import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dvcr/features/community/data/tribune_repository.dart';
import 'package:dvcr/features/community/domain/tribune_hub.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_hub_view.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/navigation/app_store_safe_mode.dart';
import 'package:dvcr/navigation/main_shell_insets.dart';
import 'package:dvcr/screens/chat_screen.dart';
import 'package:dvcr/services/android_runtime_profile.dart';
import 'package:dvcr/services/calendar_events_service.dart';
import 'package:dvcr/services/emission_poll_service.dart';
import 'package:dvcr/services/helloasso_adhesion_service.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/services/match_controller.dart';
import 'package:dvcr/services/match_service.dart';
import 'package:dvcr/services/user_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Onglet Communauté : le hub Tribune. Le fil d’un salon s’ouvre en plein écran.
class TribunePage extends StatefulWidget {
  const TribunePage({super.key});

  @override
  State<TribunePage> createState() => _TribunePageState();
}

class _TribunePageState extends State<TribunePage> {
  LiveHubState _hub = LiveStateService.latest;
  List<MatchModel> _matches = const [];
  List<CalendarEvent> _events = const [];
  List<CalendarCategory> _categories = kDefaultCalendarCategories;
  Map<String, dynamic>? _emission;
  TribuneSnapshot _snap = TribuneSnapshot.empty;
  Map<String, DateTime> _seen = const {};
  List<TribuneTickerMessage> _ticker = const [];
  String _uid = '';
  bool _adherent = false;
  bool _staff = false;
  bool _ready = false;
  bool _voting = false;
  String? _myVote;
  String _voteSession = '';
  DateTime _now = DateTime.now();

  StreamSubscription<LiveHubState>? _hubSub;
  StreamSubscription<List<TribuneTickerMessage>>? _tickerSub;
  String? _tickerSalon;
  Timer? _boot;
  Timer? _clock;
  Future<void>? _inflight;

  @override
  void initState() {
    super.initState();
    _emission = LiveStateService.latestEmission?.data();
    _hubSub = LiveStateService.watch().listen((hub) {
      if (!mounted) return;
      final emission = LiveStateService.latestEmission?.data() ?? _emission;
      setState(() {
        _hub = hub;
        _emission = emission;
        _now = DateTime.now();
      });
      _syncSessionVote();
      _syncTicker();
      _syncClock();
    });
    _boot = Timer(AndroidRuntimeProfile.postFrameHeavyDelay, () {
      unawaited(_reload());
    });
  }

  @override
  void dispose() {
    _boot?.cancel();
    _clock?.cancel();
    _hubSub?.cancel();
    _tickerSub?.cancel();
    super.dispose();
  }

  TribuneLive? get _live => tribuneLiveFor(
        live: _hub,
        matches: _matches,
        events: _events,
        categories: _categories,
        now: _now,
      );

  List<TribuneSalon> get _salonModels =>
      [for (final s in _snap.salons) s.salon];

  Future<void> _reload({bool force = false}) {
    return _inflight ??= _reloadBody(force: force).whenComplete(() {
      _inflight = null;
    });
  }

  Future<void> _reloadBody({required bool force}) async {
    await Future.wait([
      _loadSalons(force: force),
      _loadMatches(),
      _loadCalendar(force: force),
      _loadUser(),
      _loadEmissionAndVote(),
    ]);
    if (!mounted) return;
    setState(() {
      _ready = true;
      _now = DateTime.now();
    });
    _syncTicker();
    _syncClock();
  }

  Future<void> _loadSalons({required bool force}) async {
    try {
      final snap = await TribuneRepository.instance.load(force: force);
      final seen = await TribuneRepository.seenAll(
        [for (final s in snap.salons) s.salon.id],
      );
      if (!mounted) return;
      setState(() {
        _snap = snap;
        _seen = seen;
      });
    } catch (e) {
      debugPrint('[Tribune] salons: $e');
    }
  }

  Future<void> _loadMatches() async {
    final now = DateTime.now();
    try {
      final list = await MatchService.fetchInDateRange(
        startInclusive: now.subtract(const Duration(hours: 4)),
        endExclusive: now.add(const Duration(hours: 4)),
        includeR2: true,
      );
      if (!mounted) return;
      setState(() => _matches = list);
    } catch (e) {
      debugPrint('[Tribune] matchs: $e');
      if (!mounted) return;
      final cached = MatchController.instance;
      setState(() => _matches = [...cached.upcoming, ...cached.results]);
    }
  }

  Future<void> _loadCalendar({required bool force}) async {
    await CalendarEventsService.instance.ensureLoaded(force: force);
    if (!mounted) return;
    setState(() {
      _events = CalendarEventsService.instance.events;
      _categories = CalendarEventsService.instance.categories;
    });
  }

  Future<void> _loadUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data();
      final roles = UserService.parseRolesFromData(data);
      if (!mounted) return;
      setState(() {
        _uid = user.uid;
        _adherent = HelloAssoAdhesionService.isAdherentActive(data);
        _staff = roles.contains(UserRole.admin) ||
            roles.contains(UserRole.communityManager) ||
            roles.contains(UserRole.teamDvcr);
      });
    } catch (e) {
      debugPrint('[Tribune] profil: $e');
    }
  }

  Future<void> _loadEmissionAndVote() async {
    try {
      final snap = LiveStateService.latestEmission ??
          await FirebaseFirestore.instance.collection('live').doc('emission').get();
      if (!mounted) return;
      setState(() => _emission = snap.data());
      await _loadMyVote();
    } catch (e) {
      debugPrint('[Tribune] sondage: $e');
    }
  }

  Future<void> _loadMyVote() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final poll = tribunePollFrom(_emission);
    if (uid == null || poll == null) return;
    try {
      final vote = await FirebaseFirestore.instance
          .collection('live')
          .doc('emission')
          .collection('pollVotes')
          .doc(uid)
          .get();
      final data = vote.data();
      final session = (data?['sessionId'] as String? ?? '').trim();
      if (!mounted) return;
      setState(() {
        _voteSession = poll.sessionId;
        _myVote = session == poll.sessionId
            ? (data?['optionId'] as String? ?? '').trim()
            : null;
        if (_myVote != null && _myVote!.isEmpty) _myVote = null;
      });
    } catch (e) {
      debugPrint('[Tribune] vote: $e');
    }
  }

  void _syncSessionVote() {
    final poll = tribunePollFrom(_emission);
    if (poll == null || poll.sessionId == _voteSession) return;
    _voteSession = poll.sessionId;
    _myVote = null;
    unawaited(_loadMyVote());
  }

  void _syncClock() {
    final show = _live != null;
    if (!show) {
      _clock?.cancel();
      _clock = null;
      return;
    }
    _clock ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  void _syncTicker() {
    final live = _live;
    if (live == null) {
      _tickerSub?.cancel();
      _tickerSub = null;
      _tickerSalon = null;
      if (_ticker.isNotEmpty && mounted) {
        setState(() => _ticker = const []);
      }
      return;
    }
    final id = tribuneLiveSalonId(live, _salonModels);
    if (_tickerSalon == id && _tickerSub != null) return;
    _tickerSub?.cancel();
    _tickerSalon = id;
    _tickerSub = TribuneRepository.instance.watchTicker(id).listen(
      (msgs) {
        if (!mounted) return;
        setState(() => _ticker = msgs);
      },
      onError: (Object e) => debugPrint('[Tribune] fil: $e'),
    );
  }

  DateTime? get _latestTickerAt {
    DateTime? best;
    for (final m in _ticker) {
      final at = m.at;
      if (at == null) continue;
      if (best == null || at.isAfter(best)) best = at;
    }
    return best;
  }

  String? _activity(TribuneLive? live) {
    if (live == null) return null;
    return tribuneActivityLabel(
      viewers: live.kind == TribuneLiveKind.emission ? live.viewers : 0,
      lastMessageAt: _latestTickerAt,
      messageCount: _ticker.length,
      now: _now,
    );
  }

  Future<void> _openRoom(TribuneSalon salon) async {
    final access = tribuneSalonAccess(
      salon,
      isAdherent: _adherent,
      isStaff: _staff,
    );
    if (access == TribuneSalonAccess.adherentsOnly) {
      await _adhere();
      return;
    }
    HapticFeedback.selectionClick();
    TribuneRepository.instance.noteOpenRoom(salon.id);
    await TribuneRepository.markSeen(salon.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          initialSalonId: salon.id,
          initialSalonName: salon.name,
        ),
      ),
    );
    if (!mounted) return;
    final left = TribuneRepository.instance.lastRoomId ?? salon.id;
    await TribuneRepository.markSeen(left);
    final ids = {salon.id, left};
    for (final id in ids) {
      TribuneSalon? target;
      for (final s in _snap.salons) {
        if (s.salon.id == id) target = s.salon;
      }
      if (target != null) {
        await TribuneRepository.instance.refreshSalon(target);
      }
    }
    final cache = TribuneRepository.instance.cached;
    final source = cache ?? _snap;
    final seen = await TribuneRepository.seenAll(
      [for (final s in source.salons) s.salon.id],
    );
    if (!mounted) return;
    setState(() {
      if (cache != null) _snap = cache;
      _seen = seen;
    });
  }

  Future<void> _joinLive() async {
    final live = _live;
    if (live == null) return;
    final id = tribuneLiveSalonId(live, _salonModels);
    TribuneSalon salon = TribuneSalon(
      id: id,
      name: id == 'general' ? 'Général' : id,
    );
    for (final s in _snap.salons) {
      if (s.salon.id == id) salon = s.salon;
    }
    await _openRoom(salon);
  }

  Future<void> _vote(String optionId) async {
    if (_voting) return;
    final previous = _myVote;
    setState(() {
      _voting = true;
      _myVote = optionId;
    });
    try {
      await EmissionPollService.castVote(optionId: optionId);
      final snap =
          await FirebaseFirestore.instance.collection('live').doc('emission').get();
      if (!mounted) return;
      setState(() => _emission = snap.data());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ton vote a bien été enregistré.')),
      );
    } on StateError catch (e) {
      if (!mounted) return;
      setState(() => _myVote = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _myVote = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vote impossible pour le moment.')),
      );
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  Future<void> _adhere() async {
    if (AppStoreSafeMode.isHidingNow) return;
    HapticFeedback.selectionClick();
    try {
      final config = await HelloAssoAdhesionService.instance.loadConfig();
      final url = config.buildBannerTrackedUrl();
      if (url.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le lien d’adhésion n’est pas disponible.')),
        );
        return;
      }
      await HelloAssoAdhesionService.instance.logBannerClick(slot: 'tribune');
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[Tribune] adhésion: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = _live;
    return Scaffold(
      backgroundColor: homeBg,
      body: RefreshIndicator(
        color: homeGreen,
        onRefresh: () => _reload(force: true),
        child: TribuneHubView(
          now: _now,
          ready: _ready,
          live: live,
          activityLabel: _activity(live),
          ticker: _ticker,
          poll: tribunePollFrom(_emission),
          votedOptionId: _myVote,
          voting: _voting,
          onVote: _vote,
          supporters: _snap.supporters,
          salons: _snap.salons,
          myUid: _uid,
          seenAt: _seen,
          isAdherent: _adherent,
          isStaff: _staff,
          bottomInset: MainShellInsets.tabScrollTail(context),
          showAdhereCta: !AppStoreSafeMode.isHidingNow,
          onJoinLive: _joinLive,
          onOpenSalon: (salon) => unawaited(_openRoom(salon)),
          onAdhere: () => unawaited(_adhere()),
        ),
      ),
    );
  }
}
