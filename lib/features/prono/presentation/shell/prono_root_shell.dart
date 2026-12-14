import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../models/best_scorer_challenge_config.dart';
import '../../../../screens/login_screen.dart';
import '../../../../screens/prono/prono_screen.dart';
import '../../../../services/app_settings_service.dart';
import '../../../../services/best_scorer_challenge_service.dart';
import '../../../../services/fff_sync_service.dart';
import '../../../../models/profile_avatars.dart';
import '../../../../services/prono_social_service.dart';
import '../../../../services/user_service.dart';
import '../../../../utils/remote_image_url.dart';
import '../../../../widgets/dvcr_network_image.dart';
import '../../data/firestore_prono_repository.dart';
import '../home/best_scorer_challenge_welcome.dart';
import '../home/mes_pronos_full_page.dart';
import '../home/prono_home_page.dart';
import '../social/prono_social_hub_page.dart';
import '../matches/prono_matches_feed_page.dart';
import '../progress/prono_progress_page.dart';
import '../theme/prono_theme.dart';
import '../theme/prono_tokens.dart';
import '../theme/prono_type.dart';
import '../widgets/prono_ui.dart';
import 'prono_v2_chrome.dart';

/// Racine onglet Pronos — remplace l’ancienne arène + hub monolithique.
class PronoRootShell extends StatefulWidget {
  const PronoRootShell({super.key});

  static void Function(int index)? _selectTabHandler;
  static int? _pendingTab;

  /// 0 accueil · 1 matchs · 2 progression · 3 mes pronos · 4 ligues.
  static void selectTab(int index) {
    if (_selectTabHandler != null) {
      _selectTabHandler!(index);
    } else {
      _pendingTab = index;
    }
  }

  static GlobalKey<NavigatorState>? _activeNestedNav;

  /// Retour système Android : dépile une page Pronos (ligue, duel…) si ouverte.
  static bool maybePopNested() {
    final nav = _activeNestedNav?.currentState;
    if (nav == null || !nav.canPop()) return false;
    nav.pop();
    return true;
  }

  @override
  State<PronoRootShell> createState() => _PronoRootShellState();
}

class _PronoRootShellState extends State<PronoRootShell> {
  final ValueNotifier<int> _index = ValueNotifier<int>(0);
  final Set<int> _seenTabs = {0, 1, 2};
  String _displayName = 'Membre';
  bool _loading = true;
  final _repo = FirestorePronoRepository();
  final GlobalKey<NavigatorState> _pronoNestedNavKey =
      GlobalKey<NavigatorState>();
  StreamSubscription<PronoBannersSettings>? _bannerWarmSub;
  final ValueNotifier<GlobalLeaderboardView?> _board =
      ValueNotifier<GlobalLeaderboardView?>(null);
  StreamSubscription<GlobalLeaderboardView>? _boardSub;
  String? _boardUid;

  @override
  void initState() {
    super.initState();
    PronoRootShell._activeNestedNav = _pronoNestedNavKey;
    PronoRootShell._selectTabHandler = _selectTab;
    final pending = PronoRootShell._pendingTab;
    if (pending != null) {
      PronoRootShell._pendingTab = null;
      _selectTab(pending);
    }
    FirebaseAuth.instance.authStateChanges().listen((_) {
      if (mounted) _loadUser();
    });
    _loadUser();
    unawaited(FffSyncService.instance.refreshOnCalendarOpen());
    _bannerWarmSub = AppSettingsService.pronoBannersStream().listen((banners) {
      for (final slot in PronoBannerSlot.values) {
        final raw = banners.urlForSlot(slot).trim();
        if (raw.isEmpty) continue;
        unawaited(
          DvcrNetworkImage.warm(
            cacheBustedImageUrl(raw, banners.revisionMillis),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    if (identical(PronoRootShell._activeNestedNav, _pronoNestedNavKey)) {
      PronoRootShell._activeNestedNav = null;
    }
    if (PronoRootShell._selectTabHandler == _selectTab) {
      PronoRootShell._selectTabHandler = null;
    }
    _bannerWarmSub?.cancel();
    _boardSub?.cancel();
    _board.dispose();
    _index.dispose();
    super.dispose();
  }

  void _bindBoard(String uid) {
    if (_boardUid == uid && _boardSub != null) return;
    _boardUid = uid;
    _boardSub?.cancel();
    _board.value = null;
    _boardSub = PronoSocialService.watchGlobalLeaderboardWindow(uid).listen(
      (view) {
        _board.value = view;
      },
    );
  }

  Future<void> _loadUser() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      _boardSub?.cancel();
      _boardSub = null;
      _boardUid = null;
      _board.value = null;
      if (mounted) setState(() => _loading = false);
      return;
    }
    _bindBoard(u.uid);
    final data = await UserService.getUserDataByUid(u.uid);
    final resolved = PronoSocialService.resolveDisplayName(
      data: data,
      email: u.email,
    );
    await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
      if ((data?['email'] ?? '').toString().trim().isEmpty &&
          (u.email ?? '').isNotEmpty)
        'email': u.email,
      if ((data?['displayName'] ?? '').toString().trim().isEmpty)
        'displayName': resolved,
      'pronoProfile': {
        'displayName': resolved,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
    try {
      await PronoSocialService.ensureSearchablePronoProfile(
        uid: u.uid,
        displayName: resolved,
        avatarId: profileAvatarIdFromData(data),
        avatarUrl: profileAvatarUrlFromData(data),
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _displayName = resolved;
      _loading = false;
    });
  }

  void _selectTab(int i) {
    final next = i.clamp(0, 4);
    if (_index.value == next) {
      _pronoNestedNavKey.currentState?.popUntil((route) => route.isFirst);
      return;
    }
    _index.value = next;
    _pronoNestedNavKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (_loading) {
      return const _PronoShellCanvas(child: _PronoShellLoading());
    }

    if (user == null) {
      return _PronoShellCanvas(
        child: Column(
          children: [
            const SafeArea(bottom: false, child: PronoV2Masthead()),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('ACCÈS PRONOS', style: PronoType.kicker),
                      const SizedBox(height: 14),
                      Text(
                        'Connecte-toi pour accéder aux pronos',
                        style: PronoType.headline,
                      ),
                      const SizedBox(height: 16),
                      PronoArenaTheme.goldRule(width: 44),
                      const SizedBox(height: 16),
                      Text(
                        'Équipe première : scores, XI et classement.',
                        style: PronoType.caption,
                      ),
                      const SizedBox(height: 26),
                      PronoInkCta(
                        label: 'Se connecter',
                        icon: Icons.login_rounded,
                        onTap: () async {
                          await Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const LoginScreen(),
                            ),
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final uid = user.uid;

    // Portail défi : tant que pas picked|ignored, aucun contenu Prono.
    return StreamBuilder<BestScorerChallengeConfig>(
      stream: BestScorerChallengeService.watchConfig(),
      builder: (context, cfgSnap) {
        // permission-denied / stream cassé : ne pas bloquer tout l’onglet.
        if (cfgSnap.hasError) {
          return _buildPronoShell(uid: uid);
        }
        if (!cfgSnap.hasData &&
            cfgSnap.connectionState == ConnectionState.waiting) {
          return const _PronoShellCanvas(child: _PronoShellLoading());
        }
        final config = cfgSnap.data ?? BestScorerChallengeConfig.defaults;
        return StreamBuilder<BestScorerPick?>(
          stream: BestScorerChallengeService.watchPick(uid),
          builder: (context, pickSnap) {
            if (pickSnap.hasError) {
              return _buildPronoShell(uid: uid);
            }
            if (config.isGateActive &&
                !pickSnap.hasData &&
                pickSnap.connectionState == ConnectionState.waiting) {
              return const _PronoShellCanvas(child: _PronoShellLoading());
            }
            final gated = BestScorerChallengeService.mustGateAccess(
              config: config,
              pick: pickSnap.data,
            );
            if (gated) {
              return BestScorerChallengeGatePage(uid: uid, config: config);
            }
            return _buildPronoShell(uid: uid);
          },
        );
      },
    );
  }

  Widget _buildPronoShell({required String uid}) {
    void openGlobalRanking() {
      _pronoNestedNavKey.currentState?.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PronoThemeScope(
            pageAccent: PronoPageAccent.social,
            child: DecoratedBox(
              decoration: PronoTokens.scaffoldDecoration(),
              child: PronoLeaderboardPage(currentUid: uid),
            ),
          ),
        ),
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: _index,
      builder: (context, index, _) {
        final pageAccent = PronoPageAccent.forTabIndex(index);
        return PronoThemeScope(
          pageAccent: pageAccent,
          child: DecoratedBox(
            decoration: PronoTokens.scaffoldDecoration(),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Navigator(
                key: _pronoNestedNavKey,
                onGenerateRoute: (RouteSettings settings) {
                  if (settings.name == '/' ||
                      settings.name == Navigator.defaultRouteName) {
                    return MaterialPageRoute<void>(
                      settings: settings,
                      builder: (context) => ValueListenableBuilder<int>(
                        valueListenable: _index,
                        builder: (context, tabIndex, _) {
                          final i = tabIndex.clamp(0, 4);
                          if (i >= 3) _seenTabs.add(i);
                          return PronoV2Frame(
                            index: i,
                            onChanged: _selectTab,
                            body: IndexedStack(
                              index: i,
                              sizing: StackFit.expand,
                              children: [
                                PronoHomePage(
                                  key: const ValueKey('prono-tab-home'),
                                  uid: uid,
                                  repo: _repo,
                                  board: _board,
                                  onOpenMatches: () => _selectTab(1),
                                ),
                                PronoMatchesFeedPage(
                                  key: const ValueKey('prono-tab-matches'),
                                  uid: uid,
                                  repo: _repo,
                                ),
                                PronoProgressPage(
                                  key: const ValueKey('prono-tab-progress'),
                                  uid: uid,
                                  repo: _repo,
                                  board: _board,
                                  onOpenGlobalRanking: openGlobalRanking,
                                ),
                                _seenTabs.contains(3)
                                    ? MesPronosFullPage(
                                        key: const ValueKey('prono-tab-mine'),
                                        uid: uid,
                                        embedded: true,
                                      )
                                    : const SizedBox.shrink(),
                                _seenTabs.contains(4)
                                    ? PronoSocialHubPage(
                                        key: const ValueKey('prono-tab-leagues'),
                                        uid: uid,
                                        displayName: _displayName,
                                        embedded: true,
                                      )
                                    : const SizedBox.shrink(),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                  }
                  return null;
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Canvas ivoire des états hors contenu (chargement, portail, déconnecté).
class _PronoShellCanvas extends StatelessWidget {
  final Widget child;

  const _PronoShellCanvas({required this.child});

  @override
  Widget build(BuildContext context) {
    return PronoThemeScope(
      child: DecoratedBox(
        decoration: PronoTokens.scaffoldDecoration(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: child,
        ),
      ),
    );
  }
}

/// Attente calme — un filet qui tourne, pas un spinner de framework.
class _PronoShellLoading extends StatelessWidget {
  const _PronoShellLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          color: PronoArenaTheme.textSoft,
          strokeWidth: 2,
        ),
      ),
    );
  }
}

