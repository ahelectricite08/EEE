import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/app_settings_service.dart';
import '../../services/live_banner_format.dart';
import '../../services/live_match_phase.dart';
import '../../services/live_radio_service.dart';
import '../../models/match_model.dart';
import '../../widgets/hub_hero_photo.dart';
import '../../widgets/dvcr_network_image.dart';
import '../../utils/remote_image_url.dart';
import 'match_detail_theme.dart';
import 'match_detail_type.dart';
import 'match_detail_ui.dart';
import 'match_fiche_chrome.dart';
import 'match_fiche_logic.dart';

/// Photo hero de la fiche. Pas de [FlexibleSpaceBar] : il tue l’opacité
/// au repli et laisse un rectangle vert. Ici la photo reste peinte.
class MatchDetailHeroFlexibleSpace extends StatelessWidget {
  final MatchModel match;
  final double lockupBottom;

  const MatchDetailHeroFlexibleSpace({
    super.key,
    required this.match,
    this.lockupBottom = 16,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final settings = context
            .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
        final maxExtent = settings?.maxExtent ?? constraints.maxHeight;
        final minExtent = settings?.minExtent ?? constraints.maxHeight;
        final current = settings?.currentExtent ?? constraints.maxHeight;
        final delta = maxExtent - minExtent;
        final t = delta <= 0
            ? 0.0
            : (1 - (current - minExtent) / delta).clamp(0.0, 1.0);

        final alignment = Alignment.lerp(
          const Alignment(0, 0.45),
          const Alignment(0, -0.35),
          t,
        )!;

        final veilTop = 0.28 + 0.30 * t;
        final veilMid = 0.10 + 0.40 * t;
        final veilLow = 0.58 + 0.20 * t;
        const veilBottom = 0.86;
        final lockupOpacity = (1 - t * 1.55).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: ColoredBox(color: Color(0xFF151515)),
            ),
            Positioned.fill(
              child: _MatchStadiumPhoto(match: match, alignment: alignment),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: veilTop),
                      Colors.black.withValues(alpha: veilMid),
                      Colors.black.withValues(alpha: veilLow),
                      Colors.black.withValues(alpha: veilBottom),
                    ],
                    stops: const [0.0, 0.32, 0.76, 1.0],
                  ),
                ),
              ),
            ),
            if (lockupOpacity > 0)
              Positioned(
                left: 16,
                right: 16,
                bottom: lockupBottom,
                child: Opacity(
                  opacity: lockupOpacity,
                  child: _MatchHeroLockup(match: match),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MatchStadiumPhoto extends StatelessWidget {
  final MatchModel match;
  final Alignment alignment;

  const _MatchStadiumPhoto({
    required this.match,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    final cacheW = matchDetailHeroCacheWidth(context);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('teams')
          .where('name', isEqualTo: match.team1)
          .limit(1)
          .snapshots(),
      builder: (context, snap) {
        final url = snap.hasData && snap.data!.docs.isNotEmpty
            ? (snap.data!.docs.first.data()
                    as Map<String, dynamic>)['stadiumImageUrl']
                ?.toString()
                .trim()
            : null;
        final effectiveUrl =
            (url == null || url.isEmpty) ? match.stadiumImageUrl : url;
        if (effectiveUrl != null &&
            effectiveUrl.isNotEmpty &&
            !shouldSkipNetworkImageUrl(effectiveUrl)) {
          return DvcrNetworkImage(
            effectiveUrl,
            key: ValueKey(effectiveUrl),
            fit: BoxFit.cover,
            alignment: alignment,
            gaplessPlayback: false,
            cacheWidth: cacheW,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => HubHeroPhoto(
              slot: HubHeroSlot.matchDetail,
              alignment: alignment,
              fallbackAsset:
                  'assets/images/deee5e84-aacd-4f95-9c55-ed6b9e26841d.jpg',
              cacheWidth: cacheW,
              filterQuality: FilterQuality.low,
            ),
          );
        }
        return HubHeroPhoto(
          slot: HubHeroSlot.matchDetail,
          alignment: alignment,
          fallbackAsset: 'assets/images/deee5e84-aacd-4f95-9c55-ed6b9e26841d.jpg',
          cacheWidth: cacheW,
          filterQuality: FilterQuality.low,
        );
      },
    );
  }
}

class _MatchHeroLockup extends StatelessWidget {
  final MatchModel match;

  const _MatchHeroLockup({required this.match});

  @override
  Widget build(BuildContext context) {
    final isLive = match.status == MatchStatus.live;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('live').doc('current').snapshots(),
      builder: (context, snap) {
        final liveData = snap.data?.data();
        final liveMatchId = (liveData?['matchId'] as String? ?? '').trim();
        final linked = liveMatchId.isNotEmpty &&
            liveMatchId == match.id.trim() &&
            snap.data?.exists == true;
        final showAsLive = isLive || linked;

        final now = DateTime.now();
        final liveHome =
            linked ? MatchModel.parseScoreField(liveData?['scoreHome']) : null;
        final liveAway =
            linked ? MatchModel.parseScoreField(liveData?['scoreAway']) : null;
        var liveEnded = false;
        var liveHalftime = false;
        var minute = '';
        if (linked && liveData != null) {
          final livePhase =
              LiveMatchPhase((liveData['lastEvent'] ?? '').toString());
          liveEnded = livePhase.isMatchEnded;
          liveHalftime = livePhase.isHalftime || livePhase.isExtraHalftime;
          minute = LiveBannerFormat.minuteLabelFromMap(liveData);
        }
        final phase = fichePhase(
          status: match.status,
          kickoff: match.date,
          now: now,
          liveLinked: showAsLive,
          liveEnded: liveEnded,
        );
        final score = ficheScoreLabel(
          status: match.status,
          score1: liveHome ?? match.score1,
          score2: liveAway ?? match.score2,
          earlyPublish: match.earlyPublish,
          kickoff: match.date,
          now: now,
          liveLinked: showAsLive,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FicheHeroLockup(
              team1: match.team1,
              team2: match.team2,
              logo1: match.logo1,
              logo2: match.logo2,
              hour: ficheKickoffLabel(match.date),
              score: score,
              chip: ficheStatusChip(
                phase: phase,
                kickoff: match.date,
                now: now,
                minute: showAsLive && !liveEnded ? minute : '',
                halftime: liveHalftime,
              ),
              phase: phase,
              caption: phase == FichePhase.live
                  ? null
                  : ficheDateCaption(match.date),
              scoreGapNote: ficheScoreGapNote(phase: phase, score: score),
            ),
            if (linked && liveData != null && liveData['radioLive'] == true) ...[
              const SizedBox(height: 12),
              const _HeroRadioButton(),
            ],
          ],
        );
      },
    );
  }
}

class _HeroRadioButton extends StatelessWidget {
  const _HeroRadioButton();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LiveRadioService.instance,
      builder: (context, _) {
        final radio = LiveRadioService.instance;
        final listening = radio.isListening;
        final connecting = radio.isConnecting;
        return Center(
          child: GestureDetector(
            onTap: connecting
                ? null
                : () async {
                    try {
                      if (listening) {
                        await radio.stop();
                      } else {
                        await radio.startListening();
                      }
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            LiveRadioService.userFacingMessage(e),
                            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                          ),
                          backgroundColor: MatchDetailTheme.red,
                        ),
                      );
                    }
                  },
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: listening
                    ? MatchDetailTheme.red
                    : Colors.white.withValues(alpha: 0.12),
                border: Border.all(
                  color: listening
                      ? MatchDetailTheme.red
                      : Colors.white.withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      connecting
                          ? Icons.hourglass_top_rounded
                          : listening
                              ? Icons.stop_rounded
                              : Icons.headphones_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      connecting
                          ? 'CONNEXION…'
                          : listening
                              ? 'EN DIRECT — AUDIO'
                              : 'ÉCOUTER EN AUDIO',
                      style: MatchDetailType.kicker.copyWith(
                        color: Colors.white,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
