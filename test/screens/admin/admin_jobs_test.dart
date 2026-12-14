import 'package:flutter_test/flutter_test.dart';

import 'package:dvcr/screens/admin/admin_jobs.dart';
import 'package:dvcr/screens/admin/admin_nav_model.dart';
import 'package:dvcr/screens/admin/admin_tab_registry.dart';

void main() {
  test('every admin tab belongs to exactly one job', () {
    final seen = <int>[];
    for (final job in AdminJobs.all) {
      for (final page in job.pages) {
        expect(seen.contains(page.tabIndex), isFalse, reason: page.label);
        seen.add(page.tabIndex);
      }
    }
    final registry = adminTabDefs.map((d) => d.index).toSet();
    expect(seen.toSet(), registry);
  });

  test('visible jobs keep only pages the role can open', () {
    final jobs = AdminJobs.visible({
      AdminTabIndex.articles,
      AdminTabIndex.tv,
    });
    expect(jobs, hasLength(1));
    expect(jobs.single.id, AdminJobId.contenu);
    expect(
      jobs.single.pages.map((p) => p.tabIndex).toList(),
      [AdminTabIndex.articles, AdminTabIndex.tv],
    );
    expect(jobs.single.primaryTab, AdminTabIndex.articles);
  });

  test('job titles stay short and French', () {
    expect(AdminJobs.all.map((j) => j.label).toList(), [
      'Matchs',
      'Direct',
      'Contenu',
      'Communauté',
      'Adhérents',
      'Réglages',
    ]);
    expect(AdminJobs.titleFor(AdminTabIndex.direct), 'Direct');
    expect(AdminJobs.titleFor(AdminTabIndex.stats), 'Stats');
  });
}
