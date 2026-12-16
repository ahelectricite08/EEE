import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/auth/presentation/widgets/guest_connect_sheet.dart';
import '../models/profile_avatars.dart';
import '../navigation/app_store_safe_mode.dart';
import '../services/app_settings_service.dart';
import '../services/benevole_desk_link.dart';
import '../services/benevole_space_service.dart';
import '../services/helloasso_adhesion_service.dart';
import '../services/user_preferences_service.dart';
import '../services/user_service.dart';
import '../services/xp_service.dart';
import '../widgets/donation_banner.dart';
import '../widgets/favorite_team_picker_sheet.dart';
import '../widgets/live_match_quick_panel.dart';
import '../widgets/powered_by_partner_image.dart';
import 'admin/tabs/direct/direct_poste_desk.dart';
import 'admin_web_screen.dart';
import 'previews/pack_stade_tcg_preview.dart';
import 'benevole/benevole_space_screen.dart';
import 'notifications/notifications_center_screen.dart';
import 'profile/favorite_team_calendar_row.dart';
import 'profile/match_rating_social_plate.dart';
import 'profile/match_sheet_share_plate.dart';
import 'profile/motm_pitch_pickup_plate.dart';
import 'profile/profile_account_screen.dart';
import 'profile/profile_avatar_screen.dart';
import 'profile/profile_favorites_screen.dart';
import 'profile/profile_hub_view.dart';
import 'profile/profile_palette.dart';
import 'profile/profile_send_notif_sheet.dart';
import 'profile/profile_shell_widgets.dart';
import 'profile/profile_type.dart';

String _roleLabel(UserRole r) {
  switch (r) {
    case UserRole.admin:
      return 'Admin';
    case UserRole.communityManager:
      return 'CM';
    case UserRole.commentateur:
      return 'Commentateur';
    case UserRole.editor:
      return 'Éditeur';
    case UserRole.statisticien:
      return 'Stats';
    case UserRole.partenaire:
    case UserRole.donateur:
    case UserRole.supporter:
      return 'Supporter';
    case UserRole.teamDvcr:
      return UserRole.teamDvcr.displayName;
  }
}

class ProfileScreen extends StatefulWidget {
  /// Même signature que l’accueil : bascule un onglet du `MainNavigation`.
  final void Function(int tabIndex, {int? matchesSubTab})? onSwitchMainTab;

  const ProfileScreen({super.key, this.onSwitchMainTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _userData;
  UserRole _role = UserRole.supporter;
  Set<UserRole> _roles = {UserRole.supporter};
  List<Map<String, dynamic>> _xpLevels = XpService.parseLevels(null);
  bool _benevoleEnabled = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (FirebaseAuth.instance.currentUser != null) {
      _load();
    } else {
      _loading = false;
    }
  }

  Future<List<Map<String, dynamic>>> _readXpLevels() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('app_settings')
          .doc('xp_levels')
          .get()
          .timeout(const Duration(seconds: 8));
      return XpService.parseLevels(snap.data());
    } catch (_) {
      return XpService.parseLevels(null);
    }
  }

  Future<bool> _readBenevoleEnabled() async {
    try {
      final cfg = await BenevoleSpaceService.instance
          .getConfig()
          .timeout(const Duration(seconds: 8));
      return cfg.enabled;
    } catch (_) {
      return true;
    }
  }

  Future<void> _load() async {
    try {
      final dataFuture = UserService.getUserData().timeout(
        const Duration(seconds: 15),
      );
      final levelsFuture = _readXpLevels();
      final data = await dataFuture;
      final roles = UserService.parseRolesFromData(data);
      final role = UserService.primaryRole(roles);
      final mayBenevole =
          roles.contains(UserRole.teamDvcr) || roles.contains(UserRole.admin);
      final benevoleFuture =
          mayBenevole ? _readBenevoleEnabled() : Future<bool>.value(false);
      final levels = await levelsFuture;
      final benevole = await benevoleFuture;
      if (!mounted) return;
      setState(() {
        _userData = data;
        _roles = roles;
        _role = role;
        _xpLevels = levels;
        _benevoleEnabled = benevole;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pop(context);
  }

  void _openNotifications() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const NotificationsCenterScreen(),
      ),
    );
  }

  void _openFavorites() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProfileFavoritesScreen(
          onSwitchMainTab: widget.onSwitchMainTab,
        ),
      ),
    );
  }

  void _openAccount() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ProfileAccountScreen(),
      ),
    );
  }

  Future<void> _openAvatar() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ProfileAvatarScreen(),
      ),
    );
    if (mounted) await _load();
  }

  void _openBenevole() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const BenevoleSpaceScreen(),
      ),
    );
  }

  Future<void> _openBenevoleDesk() async {
    final uri = Uri.parse(BenevoleDeskLink.manageUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openAdmin() {
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const AdminWebScreen(),
      ),
    );
  }

  void _openSendNotif() {
    unawaited(showProfileSendNotifSheet(context));
  }

  Future<void> _pickFavoriteTeam() async {
    if (FirebaseAuth.instance.currentUser == null) return;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: profileSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FavoriteTeamPickerSheet(
        current: UserPreferencesService.instance.favoriteTeam,
      ),
    );
    if (!mounted || picked == null) return;
    final v = picked.trim();
    await UserPreferencesService.instance.setFavoriteTeam(v.isEmpty ? null : v);
  }

  Future<void> _openAdhesion() async {
    HelloAssoAdhesionConfig config;
    try {
      config = await HelloAssoAdhesionService.instance
          .loadConfig()
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      config = HelloAssoAdhesionService.instance.lastKnownConfig;
    }
    final url = config.buildBannerTrackedUrl();
    if (url.isEmpty) {
      _snack('L’adhésion n’est pas disponible pour le moment.');
      return;
    }
    await HelloAssoAdhesionService.instance.logBannerClick(slot: 'profile');
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _snack('Impossible d’ouvrir la page d’adhésion.');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const _ProfileGuestPage();

    return Scaffold(
      backgroundColor: profileBg,
      body: _loading
          ? ProfileHubView(
              loading: true,
              onBack: () => Navigator.pop(context),
            )
          : ListenableBuilder(
              listenable: UserPreferencesService.instance,
              builder: (context, _) => _hub(user),
            ),
    );
  }

  Widget _hub(User user) {
    final firstName = (_userData?['firstName'] ?? '') as String;
    final lastName = (_userData?['lastName'] ?? '') as String;
    final fullName = '$firstName $lastName'.trim();
    final initials = (firstName.isNotEmpty ? firstName[0] : '') +
        (lastName.isNotEmpty ? lastName[0] : '');
    final team = UserPreferencesService.instance.favoriteTeam?.trim();
    final hasTeam = team != null && team.isNotEmpty;
    final liveDesk = DirectPosteDesk.of(_roles);
    final showAdmin = UserService.canOpenAdminFromProfile(_roles);
    final showSendNotif = UserService.canSendManualNotifsFromProfile(_roles);
    final isTeamDvcr = _roles.contains(UserRole.teamDvcr);
    final isDvcrAdmin =
        _roles.contains(UserRole.admin) || _role == UserRole.admin;
    final showBenevole = _benevoleEnabled && (isTeamDvcr || isDvcrAdmin);
    final showBenevoleDesk = canManageBenevoleDesk(_roles);
    final staffTools = _staffTools(liveDesk, isDvcrAdmin: isDvcrAdmin);
    String? staffTitle;
    if (showAdmin ||
        showSendNotif ||
        showBenevole ||
        showBenevoleDesk ||
        staffTools != null) {
      staffTitle = showAdmin || showSendNotif ? 'Admin' : liveDesk.posteLabel;
      if (staffTitle.trim().isEmpty) staffTitle = _roleLabel(_role);
    }

    return ProfileHubView(
      onBack: () => Navigator.pop(context),
      name: fullName.isEmpty ? (user.email ?? '') : fullName,
      initials: initials.isEmpty ? '?' : initials.toUpperCase(),
      avatarUrl: profileAvatarUrlFromData(_userData),
      roles: _roles,
      adherent: HelloAssoAdhesionService.isAdherentActive(_userData),
      xp: XpService.displayXp(_userData),
      xpLevels: _xpLevels,
      onAvatar: () => unawaited(_openAvatar()),
      onFavorites: _openFavorites,
      onAccount: _openAccount,
      onNotifications: _openNotifications,
      favoriteTeamLabel: hasTeam ? team : null,
      onFavoriteTeam: () => unawaited(_pickFavoriteTeam()),
      favoriteExtra: hasTeam && !kIsWeb ? const FavoriteTeamCalendarRow() : null,
      onAdhesion: () => unawaited(_openAdhesion()),
      staffTitle: staffTitle,
      adminSubtitle: _roles.contains(UserRole.admin)
          ? 'Toutes les pages, membres, réglages.'
          : 'Tes pages selon ton poste (CM, éditeur).',
      onAdmin: showAdmin ? _openAdmin : null,
      onSendNotif: showSendNotif ? _openSendNotif : null,
      benevoleSubtitle: isDvcrAdmin && !isTeamDvcr
          ? 'Dispos, PDF et planning — même vue que les bénévoles (aperçu admin).'
          : 'Dispos, documents PDF et planning — réservé Team DVCR.',
      onBenevole: showBenevole ? _openBenevole : null,
      benevoleDeskSubtitle:
          'Créer les événements, voir qui est là, affecter les postes.',
      onBenevoleDesk: showBenevoleDesk ? () => unawaited(_openBenevoleDesk()) : null,
      staffExtra: staffTools,
      compteBanner: const DonationBanner(
        slot: SoutenezDvcrBannerSlot.profile,
      ),
      notificationsBanner: const DonationBanner(
        slot: SoutenezDvcrBannerSlot.profile,
      ),
      footer: const AppStoreMonetizationGate(
        child: _PoweredByFooter(
          poweredBy: PoweredByPartnerSettings.defaults,
        ),
      ),
      onLogout: () => unawaited(_logout()),
    );
  }

  Widget? _staffTools(
    DirectPosteDesk liveDesk, {
    required bool isDvcrAdmin,
  }) {
    final children = <Widget>[
      if (UserService.canSeeMatchSheetShare(_roles))
        const MatchSheetSharePlate(),
      if (UserService.canSeeMatchRatingSocialPlate(_roles))
        const MatchRatingSocialPlate(),
      if (UserService.canSeeMotmPitchPickup(_roles)) const MotmPitchPickupPlate(),
      if (liveDesk.showsProfileLivePanel)
        LiveMatchQuickPanel(
          canPilot: liveDesk.profileCanPilot,
          canEditLiveStats: liveDesk.allows(DirectLivePart.stats),
          canLaunchMotm: liveDesk.allows(DirectLivePart.votes),
          showRadio: liveDesk.allows(DirectLivePart.radio),
          showStoryKit: liveDesk.allows(DirectLivePart.stories),
        ),
      if (_role == UserRole.admin) const _ReportsSection(),
      // Preview TCG — tous les comptes avec rôle admin.
      if (isDvcrAdmin || _roles.contains(UserRole.admin))
        const PackStadeTcgPreviewPlate(),
    ];
    if (children.isEmpty) return null;
    return Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          children[i],
        ],
      ],
    );
  }
}

class _ProfileGuestPage extends StatelessWidget {
  const _ProfileGuestPage();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: profileBg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 12,
            ),
            children: [
              GuestConnectCard(
                kicker: 'PROFIL',
                title: 'Connecte-toi',
                body:
                    'Ton profil, tes alertes, ton équipe favorite et l’adhésion au club.',
                primaryLabel: 'CRÉER UN COMPTE',
                onPrimary: () => Navigator.of(context).pushNamed('/register'),
                secondaryLabel: 'SE CONNECTER',
                onSecondary: () => Navigator.of(context).pushNamed('/login'),
                footnote: 'Les actus restent lisibles sans compte.',
              ),
            ],
          ),
          Positioned(
            top: top + 8,
            left: 12,
            child: ProfileHubBackButton(
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _PoweredByFooter extends StatelessWidget {
  const _PoweredByFooter({required this.poweredBy});

  final PoweredByPartnerSettings poweredBy;

  @override
  Widget build(BuildContext context) {
    final photoW = MediaQuery.sizeOf(context).width - 40;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: DecoratedBox(
        decoration: profilePaper(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('PARTENAIRE OFFICIEL', style: ProfileType.kicker),
              const SizedBox(height: 6),
              Text(
                'PROPULSÉE PAR',
                style: ProfileType.title.copyWith(fontSize: 26),
              ),
              const SizedBox(height: 4),
              Text(
                poweredBy.tagline,
                textAlign: TextAlign.center,
                style: ProfileType.caption,
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: AspectRatio(
                  aspectRatio: 3 / 2,
                  child: PoweredByPartnerImage(
                    settings: poweredBy,
                    fit: BoxFit.cover,
                    width: photoW,
                    alignment: Alignment.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportsSection extends StatelessWidget {
  const _ReportsSection();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (ctx, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ProfileInlineSectionTitle(
              title: 'Signalements',
              icon: Icons.flag_outlined,
              accent: profileRed,
            ),
            const SizedBox(height: 10),
            ...docs.map((doc) {
              final d = doc.data() as Map<String, dynamic>;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DecoratedBox(
                  decoration: profilePaper(
                    edge: profileRed.withValues(alpha: 0.28),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d['reportedName'] ?? 'Membre',
                          style: ProfileType.label,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '"${d['messageText'] ?? ''}"',
                          style: ProfileType.caption.copyWith(
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () async {
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(d['reportedUid'] as String)
                                    .update({
                                  'chatBannedUntil': Timestamp.fromDate(
                                    DateTime.now()
                                        .add(const Duration(hours: 24)),
                                  ),
                                });
                                await doc.reference.update({'status': 'banned'});
                              },
                              child: Text(
                                'Bannir 24h',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: profileRed,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            GestureDetector(
                              onTap: () =>
                                  doc.reference.update({'status': 'ignored'}),
                              child: Text(
                                'Ignorer',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: profileMutedText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
