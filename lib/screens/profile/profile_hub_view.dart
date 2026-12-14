import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/auth/presentation/widgets/auth_canvas.dart';
import '../../models/user_role.dart';
import '../../widgets/dvcr_member_role_badge.dart';
import '../../widgets/profile_catalog_avatar.dart';
import 'profile_membership_stamps.dart';
import 'profile_palette.dart';
import 'profile_type.dart';

const double _hubRadius = 14;

/// Lien d’une section du hub Profil.
class ProfileHubLink {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color? tone;
  final bool chevron;

  const ProfileHubLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.tone,
    this.chevron = true,
  });
}

String profileXpGrouped(int xp) {
  final negative = xp < 0;
  final raw = xp.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) out.write(' ');
    out.write(raw[i]);
  }
  return negative ? '-$out' : out.toString();
}

BoxDecoration _hubPaper({Color? edge}) {
  return BoxDecoration(
    color: profileSurface,
    borderRadius: BorderRadius.circular(_hubRadius),
    border: Border.all(color: edge ?? profileHairline),
    boxShadow: const [
      BoxShadow(
        color: Color(0x0F0A1C18),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );
}

/// Onglet Profil — écusson, carte identité, une section par usage.
class ProfileHubView extends StatelessWidget {
  const ProfileHubView({
    super.key,
    this.loading = false,
    this.onBack,
    this.scrollController,
    this.name = '',
    this.initials = '?',
    this.avatarUrl,
    this.roles = const {},
    this.adherent = false,
    this.xp = 0,
    this.xpLevels,
    this.onAvatar,
    this.onFavorites,
    this.onAccount,
    this.onNotifications,
    this.favoriteTeamLabel,
    this.onFavoriteTeam,
    this.favoriteExtra,
    this.onAdhesion,
    this.onHelp,
    this.staffTitle,
    this.adminSubtitle = '',
    this.onAdmin,
    this.benevoleSubtitle = '',
    this.onBenevole,
    this.benevoleDeskSubtitle = '',
    this.onBenevoleDesk,
    this.staffExtra,
    this.footer,
    this.compteBanner,
    this.notificationsBanner,
    this.onLogout,
  });

  final bool loading;
  final VoidCallback? onBack;
  final ScrollController? scrollController;
  final String name;
  final String initials;
  final String? avatarUrl;
  final Set<UserRole> roles;
  final bool adherent;
  final int xp;
  final List<Map<String, dynamic>>? xpLevels;
  final VoidCallback? onAvatar;
  final VoidCallback? onFavorites;
  final VoidCallback? onAccount;
  final VoidCallback? onNotifications;
  final String? favoriteTeamLabel;
  final VoidCallback? onFavoriteTeam;
  final Widget? favoriteExtra;
  final VoidCallback? onAdhesion;
  final VoidCallback? onHelp;
  final String? staffTitle;
  final String adminSubtitle;
  final VoidCallback? onAdmin;
  final String benevoleSubtitle;
  final VoidCallback? onBenevole;
  final String benevoleDeskSubtitle;
  final VoidCallback? onBenevoleDesk;
  final Widget? staffExtra;
  final Widget? footer;

  /// Encart partenaire (même widget que l’accueil). Rien si la config est vide.
  final Widget? compteBanner;
  final Widget? notificationsBanner;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom + 28;
    return ColoredBox(
      color: profileBg,
      child: Column(
        children: [
          AuthHeroBand(
            height: top + 100,
            foreground: onBack == null
                ? null
                : Positioned(
                    top: top + 8,
                    left: 12,
                    child: ProfileHubBackButton(onPressed: onBack!),
                  ),
          ),
          const ColoredBox(
            color: profileGreenBright,
            child: SizedBox(height: 2, width: double.infinity),
          ),
          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: profileGreen,
                      strokeWidth: 2,
                    ),
                  )
                : ListView(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.only(top: 14, bottom: bottom),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _lockup(),
                            const SizedBox(height: 16),
                            _identityCard(),
                            const SizedBox(height: 8),
                            _section(
                              'Compte',
                              [
                                ProfileHubLink(
                                  icon: Icons.face_retouching_natural_rounded,
                                  title: 'Choisir mon avatar',
                                  subtitle: 'Visage du catalogue DVCR.',
                                  onTap: onAvatar,
                                ),
                                ProfileHubLink(
                                  icon: Icons.bookmark_added_rounded,
                                  title: 'Mes favoris',
                                  subtitle: 'Articles, matchs et replays.',
                                  onTap: onFavorites,
                                ),
                                ProfileHubLink(
                                  icon: Icons.manage_accounts_outlined,
                                  title: 'E-mail et mot de passe',
                                  subtitle:
                                      'Notifications push, parrainage, suppression.',
                                  onTap: onAccount,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (compteBanner != null) compteBanner!,
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _section(
                          'Notifications',
                          [
                            ProfileHubLink(
                              icon: Icons.notifications_active_rounded,
                              title: 'Mes alertes',
                              subtitle: 'Live, actus, scores et mentions.',
                              onTap: onNotifications,
                            ),
                          ],
                        ),
                      ),
                      if (notificationsBanner != null) notificationsBanner!,
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _section(
                              'Équipe favorite',
                              [
                                ProfileHubLink(
                                  icon: Icons.star_rounded,
                                  title: _teamTitle(),
                                  subtitle: _teamSubtitle(),
                                  onTap: onFavoriteTeam,
                                ),
                              ],
                              extra: favoriteExtra,
                            ),
                            _section(
                              'Adhésion',
                              [
                                ProfileHubLink(
                                  icon: Icons.workspace_premium_outlined,
                                  title: adherent
                                      ? 'Adhérent DVCR'
                                      : 'Adhésion',
                                  subtitle: adherent
                                      ? 'Ton adhésion est active.'
                                      : 'Rejoindre l’association sur HelloAsso.',
                                  onTap: onAdhesion,
                                  tone: adherent ? profileGreen : null,
                                ),
                              ],
                            ),
                            _section(
                              'Aide',
                              [
                                ProfileHubLink(
                                  icon: Icons.school_outlined,
                                  title: 'Revoir le tuto',
                                  subtitle: 'La présentation de l’appli.',
                                  onTap: onHelp,
                                ),
                              ],
                            ),
                            if (_staffLinks.isNotEmpty || staffExtra != null)
                              _section(
                                staffTitle ?? 'Admin',
                                _staffLinks,
                                extra: staffExtra,
                              ),
                          ],
                        ),
                      ),
                      if (footer != null) ...[
                        const SizedBox(height: 18),
                        footer!,
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: _section(
                          'Déconnexion',
                          [
                            ProfileHubLink(
                              icon: Icons.logout_rounded,
                              title: 'Se déconnecter',
                              subtitle: 'Fermer la session sur cet appareil.',
                              onTap: onLogout,
                              tone: profileRed,
                              chevron: false,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<ProfileHubLink> get _staffLinks {
    return [
      if (onAdmin != null)
        ProfileHubLink(
          icon: Icons.admin_panel_settings_rounded,
          title: 'Back-office',
          subtitle: adminSubtitle,
          onTap: onAdmin,
        ),
      if (onBenevole != null)
        ProfileHubLink(
          icon: Icons.volunteer_activism_rounded,
          title: 'Bénévoles',
          subtitle: benevoleSubtitle,
          onTap: onBenevole,
        ),
      if (onBenevoleDesk != null)
        ProfileHubLink(
          icon: Icons.event_available_rounded,
          title: 'Bureau des dispos',
          subtitle: benevoleDeskSubtitle,
          onTap: onBenevoleDesk,
        ),
    ];
  }

  String _teamTitle() {
    final team = favoriteTeamLabel?.trim() ?? '';
    if (team.isEmpty) return 'Choisir mon équipe';
    return team.toUpperCase();
  }

  String _teamSubtitle() {
    final team = favoriteTeamLabel?.trim() ?? '';
    if (team.isEmpty) return 'Pour l’accueil et le calendrier.';
    return 'Toucher pour changer.';
  }

  Widget _lockup() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AuthCrestMark(size: 42),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'DRAPEAU VERT CARTON ROUGE',
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        color: profileGreenBright,
                      ),
                    ),
                  ),
                  Text(
                    'MON PROFIL',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      height: 0.92,
                      letterSpacing: 0.2,
                      color: profileInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Compte, alertes, équipe et adhésion.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: 1.35,
            color: profileMutedText,
          ),
        ),
      ],
    );
  }

  Widget _identityCard() {
    final shown = name.trim().isEmpty ? 'Membre DVCR' : name.trim();
    final emailLike = shown.contains('@');
    return DecoratedBox(
      decoration: _hubPaper(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_hubRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: adherent ? profileGold : profileGreenBright,
              child: const SizedBox(height: 3),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: onAvatar,
                    child: DvcrAvatarRoleFrame(
                      roles: roles,
                      innerDiameter: 68,
                      frameThickness: 5,
                      child: ProfileCatalogAvatar(
                        url: avatarUrl,
                        initials: initials,
                        size: 68,
                        showRing: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shown,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: emailLike
                              ? ProfileType.label
                              : GoogleFonts.barlowCondensed(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  height: 0.95,
                                  color: profileInk,
                                ),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: profileXpGrouped(xp),
                                style: GoogleFonts.barlowCondensed(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  height: 1,
                                  color: profileGreen,
                                ),
                              ),
                              TextSpan(
                                text: ' XP',
                                style: GoogleFonts.barlowCondensed(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: profileGoldDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ProfileMembershipStampRow(
                          roles: roles,
                          isAdherentActive: adherent,
                          xp: xp,
                          xpLevels: xpLevels,
                          alignment: WrapAlignment.start,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    String title,
    List<ProfileHubLink> links, {
    Widget? extra,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Row(
            children: [
              Container(width: 18, height: 2, color: profileGreenBright),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ProfileType.title.copyWith(color: profileInk),
                ),
              ),
            ],
          ),
        ),
        if (links.isNotEmpty)
          DecoratedBox(
            decoration: _hubPaper(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_hubRadius),
              child: Column(
                children: [
                  for (var i = 0; i < links.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.only(left: 50),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: profileHairline,
                        ),
                      ),
                    _HubRow(link: links[i]),
                  ],
                ],
              ),
            ),
          ),
        if (extra != null) ...[
          const SizedBox(height: 10),
          extra,
        ],
      ],
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({required this.link});

  final ProfileHubLink link;

  @override
  Widget build(BuildContext context) {
    final tone = link.tone ?? profileGreen;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: link.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
          child: Row(
            children: [
              Icon(link.icon, size: 22, color: tone),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ProfileType.label.copyWith(
                        color: link.tone ?? profileText,
                      ),
                    ),
                    if (link.subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        link.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProfileType.caption,
                      ),
                    ],
                  ],
                ),
              ),
              if (link.chevron)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: profileGreen,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileHubBackButton extends StatelessWidget {
  const ProfileHubBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(26),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withAlpha(70)),
          ),
          child: const Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
