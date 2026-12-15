import 'package:flutter/material.dart';

import '../../../models/match_model.dart';
import '../../matches/matches_helpers.dart' show teamInitials;
import 'calendar_v2_logic.dart';
import '../theme/calendar_theme.dart';
import '../theme/calendar_type.dart';

typedef CalendarCrestBuilder = Widget Function(
  BuildContext context,
  String? url,
  String team,
  double size,
);

typedef CalendarMatchWidgetBuilder = Widget? Function(
  BuildContext context,
  MatchModel match,
);

/// Branchements de l’écran (navigation, Firebase, onglets réutilisés).
/// La prod passe par `firebaseCalendarV2Hooks()` ; tests et aperçus PNG
/// fournissent des versions locales.
class CalendarV2Hooks {
  final void Function(BuildContext context, MatchModel match) openMatch;

  /// Replay : `replayVideoId` dans l’app, sinon lien YouTube.
  final void Function(BuildContext context, MatchModel match) openReplay;

  final void Function(BuildContext context, String url) openUrl;

  final CalendarCrestBuilder crest;

  /// Clubs R1 de la saison en cours (classement FFF), feuille favorite.
  final Future<List<CalendarTeamOption>> Function()? teamDirectory;

  /// Cloche « Rappel » — appelée seulement pour un match CSSA à venir,
  /// jamais en direct (voir `calendarMatchActions`).
  final CalendarMatchWidgetBuilder? reminder;

  /// Lien prono (« Faire mon prono » / « Mon prono : 2-1 ») — appelé seulement
  /// sur un match éligible. [canStart] est faux hors fenêtre J-7→kickoff,
  /// après le coup d’envoi, ou dès que le direct est lancé.
  final Widget? Function(BuildContext context, MatchModel match, bool canStart)?
      prono;

  /// « Faire ma compo » — seulement si [CalendarMatchActions.compo].
  final CalendarMatchWidgetBuilder? compo;

  /// Action staff sur un résultat sans replay.
  final CalendarMatchWidgetBuilder? adminReplay;

  /// Onglet Classement (tableau FFF existant). [r2] = onglet R2 actif.
  final Widget Function(BuildContext context, bool r2) classement;

  /// Onglet Récap (notes + Hommes du match). [tab] = catégorie calendrier
  /// (`CalendarCat.r1` / `r2` / `coupe` / …) pour caler le périmètre.
  final Widget Function(BuildContext context, String tab) recap;

  /// Onglet Effectif (R1 / R2) — à côté de Récap.
  final Widget Function(BuildContext context, String tab) effectif;

  /// Tirer pour rafraîchir (synchro FFF douce).
  final Future<void> Function()? onRefresh;

  const CalendarV2Hooks({
    required this.openMatch,
    required this.openReplay,
    required this.openUrl,
    required this.classement,
    required this.recap,
    required this.effectif,
    this.crest = calendarDefaultCrest,
    this.reminder,
    this.prono,
    this.compo,
    this.adminReplay,
    this.onRefresh,
    this.teamDirectory,
  });
}

/// Écusson sans réseau : initiales sur papier.
Widget calendarDefaultCrest(
  BuildContext context,
  String? url,
  String team,
  double size,
) =>
    CalendarCrestFallback(team: team, size: size);

class CalendarCrestFallback extends StatelessWidget {
  final String team;
  final double size;

  const CalendarCrestFallback({
    super.key,
    required this.team,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CalendarTheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: CalendarTheme.hairline),
      ),
      child: Text(
        teamInitials(team),
        style: CalendarType.kicker.copyWith(
          fontSize: size < 26 ? 7.5 : 9,
          letterSpacing: 0.4,
          color: CalendarTheme.textMuted,
        ),
      ),
    );
  }
}
