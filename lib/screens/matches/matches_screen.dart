import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/live_state_service.dart';
import '../../services/user_preferences_service.dart';
import '../calendar/v2/calendar_v2_feed.dart';
import '../calendar/v2/calendar_v2_firebase_hooks.dart';
import '../calendar/v2/calendar_v2_hooks.dart';
import '../calendar/v2/calendar_v2_logic.dart';
import '../calendar/v2/calendar_v2_screen.dart';

/// Onglet Calendrier de la navigation principale (vue mois / liste façon M8).
class MatchesScreen extends StatefulWidget {
  /// Ouvre la liste sur un sous-onglet (0 = à venir, 1 = passés,
  /// 2 = classement, 3 = récap). Null = À venir.
  final int? initialTabIndex;

  const MatchesScreen({super.key, this.initialTabIndex});

  @override
  MatchesScreenState createState() => MatchesScreenState();
}

class MatchesScreenState extends State<MatchesScreen> {
  static const int tabCount = 4;

  final _calendarKey = GlobalKey<CalendarV2ScreenState>();
  late final CalendarV2Hooks _hooks = firebaseCalendarV2Hooks();

  /// Sélectionne un sous-onglet (depuis la navigation principale).
  void selectTab(int index) => _calendarKey.currentState?.selectSubTab(index);

  /// Onglet bas Calendrier : liste À venir (Favoris ou Régional 1).
  void showListLanding() => _calendarKey.currentState?.showListLanding();

  @override
  void initState() {
    super.initState();
    unawaited(UserPreferencesService.instance.init());
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialTabIndex;
    final favorite = UserPreferencesService.instance.favoriteTeam?.trim();
    return StreamBuilder<LiveHubState>(
      stream: LiveStateService.watch(),
      initialData: LiveStateService.latest,
      builder: (context, snap) {
        return CalendarV2Screen(
          key: _calendarKey,
          source: const FirebaseCalendarV2Source(),
          hooks: _hooks,
          favoriteTeam: () => UserPreferencesService.instance.favoriteTeam,
          favoriteTeamChanged: UserPreferencesService.instance,
          onFavoriteTeamPicked: UserPreferencesService.instance.setFavoriteTeam,
          initialMonthView: false,
          initialCategory: (favorite != null && favorite.isNotEmpty)
              ? CalendarCat.favoris
              : CalendarCat.r1,
          initialSubTab:
              CalendarV2SubTab.values[(initial ?? 0).clamp(0, tabCount - 1)],
          liveHub: snap.data ?? LiveHubState.empty,
        );
      },
    );
  }
}
