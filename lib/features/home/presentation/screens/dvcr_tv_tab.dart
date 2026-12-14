import 'package:dvcr/services/app_settings_service.dart';
import 'package:dvcr/widgets/donation_banner.dart';
import 'package:dvcr/widgets/quiz_raffle_live_card.dart';
import 'package:flutter/material.dart';

import 'home_videos_page.dart';

/// Onglet « DVCR TV » de la barre du bas : la page vidéos en mode onglet,
/// avec le quiz-tombola en direct (s’il y en a un) et l’encart partenaire
/// dans la liste, après la 2ᵉ vidéo.
class DvcrTvTab extends StatelessWidget {
  const DvcrTvTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeVideosPage(
      embedded: true,
      topSlot: QuizRaffleLiveSlot(),
      footer: DonationBanner(slot: SoutenezDvcrBannerSlot.live),
    );
  }
}
