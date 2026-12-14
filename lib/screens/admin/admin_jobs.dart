import 'package:flutter/material.dart';

import 'admin_nav_model.dart';

/// Métier admin — un seul niveau de navigation, pages secondaires dessous.
enum AdminJobId {
  matchs,
  direct,
  contenu,
  communaute,
  adherents,
  reglages,
}

class AdminJobPage {
  final int tabIndex;
  final String label;

  const AdminJobPage(this.tabIndex, this.label);
}

class AdminJob {
  final AdminJobId id;
  final String label;
  final IconData icon;
  final List<AdminJobPage> pages;

  const AdminJob({
    required this.id,
    required this.label,
    required this.icon,
    required this.pages,
  });

  int get primaryTab => pages.first.tabIndex;

  bool containsTab(int tab) => pages.any((p) => p.tabIndex == tab);
}

/// Navigation par métier. Les [AdminTabIndex] restent stables pour les URL.
abstract final class AdminJobs {
  static const List<AdminJob> all = [
    AdminJob(
      id: AdminJobId.matchs,
      label: 'Matchs',
      icon: Icons.sports_soccer_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.matchs, 'Matchs'),
        AdminJobPage(AdminTabIndex.stats, 'Stats'),
        AdminJobPage(AdminTabIndex.stades, 'Équipes'),
      ],
    ),
    AdminJob(
      id: AdminJobId.direct,
      label: 'Direct',
      icon: Icons.sensors_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.direct, 'Direct'),
      ],
    ),
    AdminJob(
      id: AdminJobId.contenu,
      label: 'Contenu',
      icon: Icons.live_tv_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.articles, 'Actus'),
        AdminJobPage(AdminTabIndex.tv, 'TV'),
        AdminJobPage(AdminTabIndex.visuels, 'Photos'),
      ],
    ),
    AdminJob(
      id: AdminJobId.communaute,
      label: 'Communauté',
      icon: Icons.groups_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.communaute, 'Chat'),
        AdminJobPage(AdminTabIndex.benevoles, 'Bénévoles'),
        AdminJobPage(AdminTabIndex.pronos, 'Pronos'),
        AdminJobPage(AdminTabIndex.reward, 'Quiz'),
      ],
    ),
    AdminJob(
      id: AdminJobId.adherents,
      label: 'Adhérents',
      icon: Icons.handshake_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.adherents, 'Adhérents'),
      ],
    ),
    AdminJob(
      id: AdminJobId.reglages,
      label: 'Réglages',
      icon: Icons.tune_rounded,
      pages: [
        AdminJobPage(AdminTabIndex.settings, 'Application'),
        AdminJobPage(AdminTabIndex.notifs, 'Notifications'),
        AdminJobPage(AdminTabIndex.users, 'Membres'),
        AdminJobPage(AdminTabIndex.xp, 'XP'),
        AdminJobPage(AdminTabIndex.staff, 'Staff'),
        AdminJobPage(AdminTabIndex.logs, 'Journal'),
        AdminJobPage(AdminTabIndex.dashboard, 'Aperçu'),
      ],
    ),
  ];

  static List<AdminJob> visible(Set<int> allowed) {
    final out = <AdminJob>[];
    for (final job in all) {
      final pages = [
        for (final page in job.pages)
          if (allowed.contains(page.tabIndex)) page,
      ];
      if (pages.isEmpty) continue;
      out.add(
        AdminJob(
          id: job.id,
          label: job.label,
          icon: job.icon,
          pages: pages,
        ),
      );
    }
    return out;
  }

  static String titleFor(int tab) {
    for (final job in all) {
      for (final page in job.pages) {
        if (page.tabIndex == tab) return page.label;
      }
    }
    return 'Admin';
  }
}
