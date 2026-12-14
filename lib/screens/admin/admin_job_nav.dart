import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'admin_jobs.dart';
import 'admin_palette.dart';

/// Sidebar web : six métiers, pages du métier actif seulement.
class AdminJobSidebarNav extends StatelessWidget {
  final List<AdminJob> jobs;
  final int currentTab;
  final bool collapsed;
  final ValueChanged<int> onTabSelected;

  const AdminJobSidebarNav({
    super.key,
    required this.jobs,
    required this.currentTab,
    required this.collapsed,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (collapsed) {
      return Column(
        children: [
          for (final job in jobs)
            _CollapsedJob(
              job: job,
              selected: job.containsTab(currentTab),
              onTap: () => onTabSelected(job.primaryTab),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final job in jobs) ...[
          _JobHeader(
            job: job,
            selected: job.containsTab(currentTab),
            onTap: () => onTabSelected(job.primaryTab),
          ),
          if (job.containsTab(currentTab) && job.pages.length > 1)
            for (final page in job.pages)
              _PageRow(
                label: page.label,
                selected: currentTab == page.tabIndex,
                onTap: () => onTabSelected(page.tabIndex),
              ),
        ],
      ],
    );
  }
}

class _JobHeader extends StatelessWidget {
  final AdminJob job;
  final bool selected;
  final VoidCallback onTap;

  const _JobHeader({
    required this.job,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? adminSidebarSelected : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: adminSidebarHover,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? adminGreen : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                job.icon,
                size: 18,
                color: selected ? adminGreen : adminGrey,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  job.label,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: selected ? adminInk : adminTextPrimary,
                    height: 1,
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

class _PageRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PageRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: adminSidebarHover,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(46, 7, 16, 7),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? adminGreen : adminGrey,
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapsedJob extends StatelessWidget {
  final AdminJob job;
  final bool selected;
  final VoidCallback onTap;

  const _CollapsedJob({
    required this.job,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: job.label,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 46,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected ? adminSidebarSelected : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                job.icon,
                size: 20,
                color: selected ? adminGreen : adminGrey,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barre téléphone : les métiers, en défilement horizontal.
class AdminJobMobileBar extends StatelessWidget {
  final List<AdminJob> jobs;
  final int currentTab;
  final ValueChanged<int> onTabSelected;

  const AdminJobMobileBar({
    super.key,
    required this.jobs,
    required this.currentTab,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: adminCard,
        border: Border(top: BorderSide(color: adminBorder)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            itemCount: jobs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 2),
            itemBuilder: (context, i) {
              final job = jobs[i];
              final selected = job.containsTab(currentTab);
              return InkWell(
                onTap: () => onTabSelected(job.primaryTab),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      Container(
                        height: 2,
                        color: selected ? adminGold : Colors.transparent,
                      ),
                      const SizedBox(height: 6),
                      Icon(
                        job.icon,
                        size: 20,
                        color: selected ? adminGreen : adminGrey,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        job.label,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: selected ? adminInk : adminGrey,
                          height: 1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Pages du métier actif — téléphone uniquement (la sidebar les montre déjà).
class AdminJobPageStrip extends StatelessWidget {
  final List<AdminJobPage> pages;
  final int currentTab;
  final ValueChanged<int> onTabSelected;

  const AdminJobPageStrip({
    super.key,
    required this.pages,
    required this.currentTab,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: adminCard,
        border: Border(bottom: BorderSide(color: adminHairline)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: pages.length,
        separatorBuilder: (_, __) => const SizedBox(width: 4),
        itemBuilder: (context, i) {
          final page = pages[i];
          final selected = currentTab == page.tabIndex;
          return Center(
            child: InkWell(
              onTap: () => onTabSelected(page.tabIndex),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? adminGold : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  page.label,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? adminGreen : adminGrey,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
