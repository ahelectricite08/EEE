import 'package:flutter/material.dart';

import '../notifs/notifs_tab.dart';

/// Un seul écran d’envoi (cinq intentions + historique).
class DiffusionTab extends StatelessWidget {
  const DiffusionTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const NotifsTab();
  }
}
