import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/app_settings_service.dart';
import '../../services/role_permissions_service.dart';
import '../../services/user_service.dart';
import '../../features/admin/presentation/routing/admin_browser_history.dart';
import '../../features/admin/presentation/routing/admin_routes.dart';
import 'admin_actions.dart';
import 'admin_nav_model.dart';
import 'admin_palette.dart';
import 'tabs/direct/direct_poste_desk.dart';
import 'workflows/admin_workflow_model.dart';

/// Brouillon pour ouvrir l’écran Notifications sur une intention.
class AdminNotifDraft {
  final String intent;
  final String matchId;
  final String articleId;
  final String title;
  final String body;
  final String season;
  final List<String> userIds;
  final bool sendToAll;

  const AdminNotifDraft({
    this.intent = 'club',
    this.matchId = '',
    this.articleId = '',
    this.title = '',
    this.body = '',
    this.season = '',
    this.userIds = const [],
    this.sendToAll = true,
  });
}

/// État central du panel admin.
class AdminController extends ChangeNotifier {
  int _tab = 0;
  int _diffusionSubTab = 0;
  int _pronosSubTab = AdminTabIndex.pronosSubChampionnat;
  AdminWorkflowId _workflow = AdminWorkflowId.live;
  AdminNavSurface _navSurface = AdminNavSurface.tab;
  bool _toolsExpanded = false;
  bool _roleLandingApplied = false;
  AdminNotifDraft? _pendingNotif;
  Set<UserRole> _userRoles = {};
  Map<String, List<String>> _permissionsConfig =
      RolePermissionsService.defaultPermissions;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _rolesSub;
  StreamSubscription<Map<String, List<String>>>? _permissionsSub;

  // ── Getters ────────────────────────────────────────────────────────────────
  int get tab => _tab;
  int get diffusionSubTab => _diffusionSubTab;
  int get pronosSubTab => _pronosSubTab;
  AdminWorkflowId get workflow => _workflow;
  AdminNavSurface get navSurface => _navSurface;
  bool get toolsExpanded => _toolsExpanded;
  bool get showingWorkflowHub =>
      _navSurface == AdminNavSurface.workflowHub &&
      _workflow != AdminWorkflowId.live;
  Set<UserRole> get userRoles => _userRoles;
  Map<String, List<String>> get permissionsConfig => _permissionsConfig;

  List<int> get allowedIndices =>
      allowedTabIndices(_userRoles, _permissionsConfig);

  bool can(String permission) => RolePermissionsService.hasPermission(
        _userRoles,
        permission,
        _permissionsConfig,
      );

  /// Outils Direct filtrés par poste (CM, commentateur, statisticien, admin).
  DirectPosteDesk get liveDesk => DirectPosteDesk.of(_userRoles);

  /// Statisticien : pas de régie score / START, mais stats utilisables.
  bool get isDirectReadOnly =>
      can(RolePermissionsService.adminDirect) &&
      _userRoles.contains(UserRole.statisticien) &&
      !_userRoles.contains(UserRole.admin) &&
      !_userRoles.contains(UserRole.communityManager);

  /// Commentateur : studio / radio, pas Start/Stop ni score.
  bool get isDirectStudioOnly =>
      can(RolePermissionsService.adminDirect) &&
      _userRoles.contains(UserRole.commentateur) &&
      !_userRoles.contains(UserRole.admin) &&
      !_userRoles.contains(UserRole.communityManager);

  bool canAction(AdminAction action) {
    switch (action) {
      case AdminAction.assignStaffRoles:
      case AdminAction.deleteFirebaseUser:
      case AdminAction.manualXpAdjust:
      case AdminAction.editRbacMatrix:
        return _userRoles.contains(UserRole.admin);
      case AdminAction.assignCommunityRoles:
        return _userRoles.contains(UserRole.admin) ||
            _userRoles.contains(UserRole.communityManager);
      case AdminAction.pilotLive:
        return can(RolePermissionsService.adminDirect) &&
            !isDirectReadOnly &&
            !isDirectStudioOnly;
      case AdminAction.benevoleNotifs:
        return can(RolePermissionsService.adminBenevolesNotifs);
    }
  }

  AdminUniverse get currentUniverse => universeForTab(_tab);

  static AdminController? maybeOf(BuildContext context) =>
      AdminControllerProvider.maybeOf(context);

  static AdminController of(BuildContext context) =>
      AdminControllerProvider.of(context);

  // ── Initialisation ─────────────────────────────────────────────────────────
  void init() {
    RolePermissionsService.ensureDefaults();
    unawaited(AppSettingsService.migrateLegacyTeamDvcrBadgeLabel());
    _listenRoles();
    _listenPermissions();
  }

  // ── Navigation ─────────────────────────────────────────────────────────────
  void navigateTo(int index, {bool syncBrowserUrl = true}) {
    if (_tab == index && _navSurface == AdminNavSurface.tab) return;
    _tab = index;
    _navSurface = AdminNavSurface.tab;
    _workflow = AdminWorkflows.inferFromTab(index);
    if (syncBrowserUrl && kIsWeb) {
      final seg = AdminRoutes.segmentForTab(index);
      if (seg != null) {
        syncAdminBrowserPath('#${AdminRoutes.basePath}/$seg');
      }
    }
    notifyListeners();
  }

  /// Ancien flux « jour de match » : ouvre la page du métier, plus le hub.
  void selectWorkflow(AdminWorkflowId id, {bool syncBrowserUrl = true}) {
    final preferred = switch (id) {
      AdminWorkflowId.live => AdminTabIndex.direct,
      AdminWorkflowId.preparation => AdminTabIndex.matchs,
      AdminWorkflowId.apresMatch => AdminTabIndex.stats,
      AdminWorkflowId.administration => AdminTabIndex.settings,
    };
    if (allowedIndices.contains(preferred)) {
      navigateTo(preferred, syncBrowserUrl: syncBrowserUrl);
      return;
    }
    if (allowedIndices.isEmpty) {
      notifyListeners();
      return;
    }
    navigateTo(allowedIndices.first, syncBrowserUrl: syncBrowserUrl);
  }

  /// Raccourci hub → onglet registry (conserve le flux actif).
  void openToolFromHub(
    int tabIndex, {
    int? diffusionSubTab,
    bool syncBrowserUrl = true,
  }) {
    if (diffusionSubTab != null) {
      _diffusionSubTab = diffusionSubTab.clamp(0, 1);
    }
    _tab = tabIndex;
    _navSurface = AdminNavSurface.tab;
    if (syncBrowserUrl && kIsWeb) {
      final seg = AdminRoutes.segmentForTab(tabIndex);
      if (seg != null) {
        syncAdminBrowserPath('#${AdminRoutes.basePath}/$seg');
      }
    }
    notifyListeners();
  }

  void toggleToolsExpanded() {
    _toolsExpanded = !_toolsExpanded;
    notifyListeners();
  }

  void setToolsExpanded(bool value) {
    if (_toolsExpanded == value) return;
    _toolsExpanded = value;
    notifyListeners();
  }

  void navigateToDiffusion({int subTab = 0, bool syncBrowserUrl = true}) {
    _diffusionSubTab = subTab.clamp(0, 1);
    navigateTo(AdminTabIndex.notifs, syncBrowserUrl: syncBrowserUrl);
  }

  /// Ouvre Notifications. [draft] est lu une fois par l’écran Envoyer.
  void openNotif(AdminNotifDraft draft, {bool syncBrowserUrl = true}) {
    _pendingNotif = draft;
    navigateToDiffusion(subTab: 0, syncBrowserUrl: syncBrowserUrl);
  }

  AdminNotifDraft? takePendingNotif() {
    final draft = _pendingNotif;
    _pendingNotif = null;
    return draft;
  }

  void navigateToPronos({
    int subTab = AdminTabIndex.pronosSubChampionnat,
    bool syncBrowserUrl = true,
  }) {
    _pronosSubTab = subTab.clamp(
      AdminTabIndex.pronosSubChampionnat,
      AdminTabIndex.pronosSubVisibilite,
    );
    navigateTo(AdminTabIndex.pronos, syncBrowserUrl: syncBrowserUrl);
  }

  void setDiffusionSubTab(int index) {
    final v = index.clamp(0, 1);
    if (_diffusionSubTab == v) return;
    _diffusionSubTab = v;
    notifyListeners();
  }

  void setPronosSubTab(int index) {
    final v = index.clamp(
      AdminTabIndex.pronosSubChampionnat,
      AdminTabIndex.pronosSubVisibilite,
    );
    if (_pronosSubTab == v) return;
    _pronosSubTab = v;
    notifyListeners();
  }

  void _maybeApplyRoleLanding() {
    if (_roleLandingApplied) return;
    final allowed = allowedIndices;
    if (allowed.isEmpty) return;

    if (kIsWeb) {
      final deep = AdminRoutes.tabIndexFromLocation(Uri.base.toString());
      if (deep != null) {
        if (deep == AdminTabIndex.matchReminder) {
          _tab = AdminTabIndex.notifs;
          _diffusionSubTab = 1;
          _navSurface = AdminNavSurface.tab;
          _workflow = AdminWorkflowId.preparation;
          _roleLandingApplied = true;
          return;
        }
        if (deep == AdminTabIndex.estiDvcr ||
            deep == AdminTabIndex.tournament) {
          if (allowed.contains(AdminTabIndex.pronos)) {
            _tab = AdminTabIndex.pronos;
            _pronosSubTab = AdminTabIndex.pronosSubChampionnat;
            _navSurface = AdminNavSurface.tab;
            _workflow = AdminWorkflows.inferFromTab(_tab);
            _roleLandingApplied = true;
            return;
          }
        }
        if (deep == AdminTabIndex.badges) {
          if (allowed.contains(AdminTabIndex.staff)) {
            _tab = AdminTabIndex.staff;
            _navSurface = AdminNavSurface.tab;
            _workflow = AdminWorkflowId.administration;
            _roleLandingApplied = true;
            return;
          }
        }
        if (allowed.contains(deep)) {
          _tab = deep;
          _navSurface = AdminNavSurface.tab;
          _workflow = AdminWorkflows.inferFromTab(_tab);
          _roleLandingApplied = true;
          return;
        }
      }
    }

    int? target;
    if (_userRoles.contains(UserRole.admin) &&
        allowed.contains(AdminTabIndex.matchs)) {
      target = AdminTabIndex.matchs;
    } else if (_userRoles.contains(UserRole.statisticien) &&
        allowed.contains(AdminTabIndex.stats)) {
      target = AdminTabIndex.stats;
    } else if (_userRoles.contains(UserRole.editor) &&
        allowed.contains(AdminTabIndex.articles)) {
      target = AdminTabIndex.articles;
    } else if (_userRoles.contains(UserRole.commentateur) &&
        allowed.contains(AdminTabIndex.direct)) {
      target = AdminTabIndex.direct;
    } else if (_userRoles.contains(UserRole.communityManager) &&
        allowed.contains(AdminTabIndex.direct)) {
      target = AdminTabIndex.direct;
    }

    if (target != null && allowed.contains(target)) {
      _tab = target;
    } else {
      _tab = allowed.first;
    }
    _navSurface = AdminNavSurface.tab;
    _workflow = AdminWorkflows.inferFromTab(_tab);
    _roleLandingApplied = true;
  }

  // ── Streams internes ───────────────────────────────────────────────────────
  void _listenRoles() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _rolesSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snap) {
          final roles = UserService.parseRolesFromData(snap.data());
          _userRoles = roles;
          if (!allowedIndices.contains(_tab)) {
            _tab = allowedIndices.isNotEmpty ? allowedIndices.first : 0;
          }
          _maybeApplyRoleLanding();
          notifyListeners();
        });
  }

  void _listenPermissions() {
    _permissionsSub?.cancel();
    _permissionsSub = RolePermissionsService.stream().listen((config) {
      _permissionsConfig = config;
      if (!allowedIndices.contains(_tab)) {
        _tab = allowedIndices.isNotEmpty ? allowedIndices.first : 0;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _rolesSub?.cancel();
    _permissionsSub?.cancel();
    super.dispose();
  }
}

/// InheritedNotifier pour accès facile dans l'arbre.
class AdminControllerProvider extends InheritedNotifier<AdminController> {
  const AdminControllerProvider({
    super.key,
    required AdminController controller,
    required super.child,
  }) : super(notifier: controller);

  static AdminController of(BuildContext context) {
    final ctrl = maybeOf(context);
    assert(ctrl != null, 'AdminControllerProvider introuvable');
    return ctrl!;
  }

  static AdminController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AdminControllerProvider>()
        ?.notifier;
  }
}
