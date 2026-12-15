import 'package:flutter/material.dart';

import '../features/prono/domain/prono_lock.dart';
import '../features/prono/presentation/home/prono_xi_play_page.dart';
import '../models/match_model.dart';
import '../navigation/prono_championship_rollout.dart';
import '../services/lineup_prediction_service.dart';
import '../widgets/dvcr_toast.dart';

/// Ouvre le jeu XI seulement dans `[kickoff − 7j, kickoff − 1j)`.
/// Trop tôt → toast papier « Compo dans X » sans navigation.
Future<void> openCompoForMatch(
  BuildContext context,
  MatchModel match, {
  DateTime? now,
}) async {
  if (!PronoChampionshipRollout.isHubVisible) {
    if (context.mounted) {
      showDvcrInfoToast(
        context,
        'Les compos championnat arrivent très bientôt — reste connecté.',
      );
    }
    return;
  }

  final t = now ?? DateTime.now();
  // Avant J-7 : jamais de navigation vers le sélecteur.
  if (LineupPredictionService.showsCompoComingSoon(match, now: t) ||
      LineupPredictionService.isPredictionTooEarly(match, now: t)) {
    if (context.mounted) {
      showDvcrInfoToast(context, compoOpensInLabel(match.date, now: t));
    }
    return;
  }

  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => PronoXiPlayPage(match: match),
    ),
  );
}
