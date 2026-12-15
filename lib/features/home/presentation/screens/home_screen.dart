import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dvcr/features/auth/auth.dart';
import 'package:dvcr/features/home/data/adapters/home_articles_feed_adapter.dart';
import 'package:dvcr/features/home/data/adapters/home_live_hub_adapter.dart';
import 'package:dvcr/features/home/data/adapters/home_match_catalog_adapter.dart';
import 'package:dvcr/features/home/data/datasources/home_stadium_datasource.dart';
import 'package:dvcr/features/home/domain/entities/home_layout_hints.dart';
import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/domain/home_shelf.dart';
import 'package:dvcr/features/home/domain/home_week_sheet.dart';
import 'package:dvcr/features/home/presentation/home_providers.dart';
import 'package:dvcr/features/home/presentation/screens/home_videos_page.dart';
import 'package:dvcr/features/home/presentation/widgets/home_affiche_widgets.dart';
import 'package:dvcr/features/home/presentation/screens/home_podcasts_page.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/models/article_model.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/season_lifecycle_config.dart';import 'package:dvcr/models/video_model.dart';
import 'package:dvcr/navigation/app_store_safe_mode.dart';
import 'package:dvcr/navigation/main_shell_insets.dart';
import 'package:dvcr/navigation/prono_championship_rollout.dart';
import 'package:dvcr/screens/admin/tabs/matchs/match_editor.dart';
import 'package:dvcr/screens/admin/tabs/tv/calendar_events_admin_section.dart';
import 'package:dvcr/screens/articles_screen.dart';
import 'package:dvcr/screens/calendar/v2/calendar_v2_logic.dart';
import 'package:dvcr/features/auth/presentation/widgets/guest_connect_sheet.dart';
import 'package:dvcr/screens/global_search_screen.dart';
import 'package:dvcr/screens/match_detail_screen.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/screens/profile_screen.dart';
import 'package:dvcr/screens/social/social_links_catalog.dart';
import 'package:dvcr/screens/social/social_links_settings.dart';
import 'package:dvcr/screens/social_links_screen.dart';
import 'package:dvcr/screens/in_app_web_screen.dart';
import 'package:dvcr/screens/video_web_screen.dart';
import 'package:dvcr/services/app_settings_service.dart';
import 'package:dvcr/services/android_runtime_profile.dart';
import 'package:dvcr/services/calendar_events_service.dart';
import 'package:dvcr/services/favorites_service.dart';
import 'package:dvcr/services/feature_flags_service.dart';
import 'package:dvcr/services/helloasso_adhesion_service.dart';
import 'package:dvcr/services/match_service.dart';
import 'package:dvcr/services/notification_service.dart';
import 'package:dvcr/services/fff_sync_service.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/services/live_radio_service.dart';
import 'package:dvcr/services/match_ticketing_service.dart';
import 'package:dvcr/services/season_lifecycle_service.dart';
import 'package:dvcr/services/user_preferences_service.dart';
import 'package:dvcr/services/user_service.dart';
import 'package:dvcr/services/youtube_playlist_service.dart';
import 'package:dvcr/services/dvcr_share_service.dart';
import 'package:dvcr/features/prono/presentation/home/prono_xi_play_page.dart';
import 'package:dvcr/services/lineup_prediction_service.dart';
import 'package:dvcr/utils/match_competition.dart';
import 'package:dvcr/utils/open_prono_for_match.dart';
import 'package:dvcr/utils/remote_image_url.dart';
import 'package:dvcr/utils/share_helper.dart';
import 'package:dvcr/utils/youtube_parser.dart';
import 'package:dvcr/widgets/donation_banner.dart';
import 'package:dvcr/widgets/hub_hero_photo.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:dvcr/widgets/emission_poll_home_card.dart';
import 'package:dvcr/widgets/dugauguez_place_card.dart';
import 'package:dvcr/widgets/live_interaction_home_slot.dart';
import 'package:dvcr/widgets/media_resume_progress_bar.dart';
import 'package:dvcr/widgets/media_resume_rail.dart';
import 'package:dvcr/widgets/live_compo_sheet.dart';
import 'package:dvcr/widgets/live_public_stats_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/home_motion.dart';
import '../widgets/home_shell_widgets.dart';

part 'parts/home_screen_live_helpers.dart';
part 'parts/home_screen_body.dart';
part 'parts/home_screen_actions.dart';
part 'parts/home_screen_hero_app_bar.dart';
part 'parts/home_screen_hero_contents.dart';
part 'parts/home_screen_date_helpers.dart';
part 'parts/home_feed_match_logic.dart';
part 'parts/home_affiche_section.dart';
part 'parts/home_feed_prono_widgets.dart';
part 'parts/home_feed_articles.dart';
part 'parts/home_feed_results.dart';
part 'parts/home_feed_result_card.dart';
part 'parts/home_feed_result_parts.dart';
part 'parts/home_hero_chips.dart';
part 'parts/home_hero_toolbar.dart';
part 'parts/home_lower_shelves.dart';
part 'parts/home_media_tv_card.dart';

const _kRed = homeRed;
const _kGreen = homeGreen;
const _kGrey = homeMutedText;

/// Navigation vers un onglet principal. [matchesSubTab] : 0 à venir, 1 résultats, 2 classement.
typedef HomeMainTabSwitch =
    void Function(int tabIndex, {int? matchesSubTab});

class HomeScreen extends ConsumerStatefulWidget {
  final HomeMainTabSwitch? onSwitchTab;
  final VoidCallback? onOpenGlobalSearch;

  const HomeScreen({super.key, this.onSwitchTab, this.onOpenGlobalSearch});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

/// Accueil state fields — mixins attach behavior (avoids recursive self-mixin).
abstract class _HomeScreenController extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  UserRole? _userRole;
  Set<UserRole> _roles = const <UserRole>{};

  // Live : le bandeau ne garde que l’état (badge, photo, lien) — score, minute
  // et faits de jeu vivent dans la carte « À l’affiche ».
  bool _isLive = false;
  String? _liveUrl;
  bool _matchStreamBroadcast = true;
  String _liveTeam1 = '';
  String _liveTeam2 = '';
  String _liveMatchId = '';
  StreamSubscription<LiveHubState>? _liveHubSub;
  HomeLayoutHints _layoutHints = HomeLayoutHints.defaults;

  // Photo bannière home (null = asset par défaut) — via homeBannerPhotoUrlProvider
  String? _homeBannerUrl;

  // Émission DVCR live (rempli via [LiveStateService])
  bool _isEmissionLive = false;
  String? _emissionUrl;
  String _emissionTitle = '';
  int _emissionViewers = 0;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulse;

  // Cross-mixin API (sibling mixins cannot see each other without these).
  void _switchMain(int tab, {int? matchesSubTab}) {
    widget.onSwitchTab?.call(tab, matchesSubTab: matchesSubTab);
  }

  void _showLiveStats(BuildContext context);
  Future<void> _loadRole();
  Future<void> _openLiveMatch(BuildContext ctx, {int initialTab = 1});
  Future<void> _openPodcastRendezVousEditor(DateTime? initialDate);
  SliverAppBar _buildAppBarWithHero();
  Widget _buildDefaultHeroContent();
  Widget _buildEmissionHeroContent();
}

class _HomeScreenState extends _HomeScreenController
    with
        _HomeScreenLiveHelpersMixin,
        _HomeScreenBodyMixin,
        _HomeScreenActionsMixin,
        _HomeScreenHeroAppBarMixin,
        _HomeScreenHeroContentsMixin {
  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut);
    _loadRole();
    _liveHubSub = ref.read(homeLiveHubAdapterProvider).watch().listen((hub) {
      if (!mounted) return;
      if (!hub.radioLive && LiveRadioService.instance.isListening) {
        LiveRadioService.instance.stop();
      }
      // Score / minute ne concernent plus le bandeau : pas de rebuild de tout
      // l’Accueil à chaque but ou seconde de chrono.
      final unchanged = _isLive == hub.isMatchLive &&
          _isEmissionLive == hub.isEmissionLive &&
          _liveUrl == hub.matchStreamUrl &&
          _matchStreamBroadcast == hub.matchStreamBroadcast &&
          _emissionUrl == hub.emissionStreamUrl &&
          _emissionTitle == hub.emissionTitle &&
          _emissionViewers == hub.emissionViewers &&
          _liveTeam1 == hub.matchTeam1 &&
          _liveTeam2 == hub.matchTeam2 &&
          _liveMatchId == hub.liveMatchId;
      if (unchanged) return;
      setState(() {
        _isLive = hub.isMatchLive;
        _isEmissionLive = hub.isEmissionLive;
        _liveUrl = hub.matchStreamUrl;
        _matchStreamBroadcast = hub.matchStreamBroadcast;
        _emissionUrl = hub.emissionStreamUrl;
        _emissionTitle = hub.emissionTitle;
        _emissionViewers = hub.emissionViewers;
        _liveTeam1 = hub.matchTeam1;
        _liveTeam2 = hub.matchTeam2;
        _liveMatchId = hub.liveMatchId;
      });
    }, onError: (Object e, StackTrace st) {
      debugPrint('DVCR: live hub: $e\n$st');
    });
  }

  @override
  void dispose() {
    _liveHubSub?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }
}
