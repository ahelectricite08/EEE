/// Fermeture des pronos (score 1N2 **et** 1er buteur) : `matches.date`.
///
/// Avant le coup d’envoi → ouvert. À l’heure pile et après → verrouillé.
/// Le statut live ne change pas cette horloge (barème, « en cours ») :
/// le CTA « Faire mon prono » passe par [isMatchPronoClosedByLive].
bool isMatchPronoLocked(DateTime matchDate, {DateTime? now}) {
  return !(now ?? DateTime.now()).isBefore(matchDate);
}

/// Plus de nouveau prono dès que le match est en direct, même avant l’heure.
///
/// `status == live`, ou ce `matchId` est celui de `live/current`.
/// Un autre match du calendrier reste jouable.
bool isMatchPronoClosedByLive({
  required String status,
  required String matchId,
  bool hubLive = false,
  String hubMatchId = '',
}) {
  if (status.trim().toLowerCase() == 'live') return true;
  final id = hubMatchId.trim();
  final mine = matchId.trim();
  return hubLive && id.isNotEmpty && mine.isNotEmpty && id == mine;
}

/// Ouverture prono / compo : exactement 7 jours avant le coup d’envoi.
const Duration pronoOpenBeforeKickoff = Duration(days: 7);

DateTime matchPronoOpenAt(DateTime matchDate) =>
    matchDate.subtract(pronoOpenBeforeKickoff);

/// Avant l’ouverture J-7 (le bloc reste visible avec un countdown).
bool isMatchPronoTooEarly(DateTime matchDate, {DateTime? now}) {
  final t = now ?? DateTime.now();
  return t.isBefore(matchPronoOpenAt(matchDate));
}

/// Fenêtre prono ouverte : `now ∈ [kickoff − 7j, kickoff)`.
bool isMatchPronoWindowOpen(DateTime matchDate, {DateTime? now}) {
  final t = now ?? DateTime.now();
  return !t.isBefore(matchPronoOpenAt(matchDate)) &&
      !isMatchPronoLocked(matchDate, now: t);
}

/// Feuille visible (poser ou relire un prono) : dès J-7, y compris match en cours.
bool isMatchPronoViewable(DateTime matchDate, {DateTime? now}) {
  final t = now ?? DateTime.now();
  return !t.isBefore(matchPronoOpenAt(matchDate));
}

/// Durée relative FR jusqu’à une échéance (`26 j`, `3 h`, `12 min`).
String formatRelativeOpenIn(Duration left) {
  if (left <= Duration.zero) return '0 min';
  if (left.inDays >= 1) {
    final d = left.inDays;
    return d == 1 ? '1 j' : '$d j';
  }
  if (left.inHours >= 1) {
    final h = left.inHours;
    return h == 1 ? '1 h' : '$h h';
  }
  final m = left.inMinutes < 1 ? 1 : left.inMinutes;
  return m == 1 ? '1 min' : '$m min';
}

Duration? _timeUntilOpen(DateTime matchDate, DateTime now) {
  final openAt = matchPronoOpenAt(matchDate);
  if (!now.isBefore(openAt)) return null;
  return openAt.difference(now);
}

/// Compact (fiche, calendrier, liste) : `Prono dans 26 j`.
String pronoOpensInLabel(DateTime matchDate, {DateTime? now}) {
  final left = _timeUntilOpen(matchDate, now ?? DateTime.now());
  if (left == null) return 'Faire mon prono';
  return 'Prono dans ${formatRelativeOpenIn(left)}';
}

/// Long (écran prédiction) : `Prono ouvert dans 26 j`.
String pronoOpensInLongLabel(DateTime matchDate, {DateTime? now}) {
  final left = _timeUntilOpen(matchDate, now ?? DateTime.now());
  if (left == null) return 'Faire mon prono';
  return 'Prono ouvert dans ${formatRelativeOpenIn(left)}';
}

/// Compact compo : `Compo dans 26 j` (même horloge d’ouverture J-7).
String compoOpensInLabel(DateTime matchDate, {DateTime? now}) {
  final left = _timeUntilOpen(matchDate, now ?? DateTime.now());
  if (left == null) return 'Faire ma compo';
  return 'Compo dans ${formatRelativeOpenIn(left)}';
}

bool isMatchPronoSettled({
  required String status,
  int? score1,
  int? score2,
}) {
  if (score1 == null || score2 == null) return false;
  return status.trim().toLowerCase() == 'finished';
}

/// Coup d’envoi passé, score officiel pas encore posé.
bool isMatchPronoInPlay(
  DateTime matchDate, {
  required String status,
  int? score1,
  int? score2,
  DateTime? now,
}) {
  return isMatchPronoLocked(matchDate, now: now) &&
      !isMatchPronoSettled(
        status: status,
        score1: score1,
        score2: score2,
      );
}

/// Libellé CTA / tampon. [compact] pour la gouttière du calendrier Pronos.
String pronoCtaLabel({
  required DateTime matchDate,
  required bool hasPred,
  String status = 'upcoming',
  int? score1,
  int? score2,
  DateTime? now,
  bool compact = false,
}) {
  final t = now ?? DateTime.now();
  if (!isMatchPronoLocked(matchDate, now: t)) {
    if (!isMatchPronoWindowOpen(matchDate, now: t)) {
      return compact
          ? pronoOpensInLabel(matchDate, now: t)
          : pronoOpensInLongLabel(matchDate, now: t);
    }
    if (hasPred) {
      return compact ? 'Modifier' : 'Modifier mon prono';
    }
    return compact ? 'Jouer' : 'Pronostiquer';
  }
  if (isMatchPronoInPlay(
    matchDate,
    status: status,
    score1: score1,
    score2: score2,
    now: t,
  )) {
    return compact ? 'Verrouillé' : 'Prono verrouillé · match en cours';
  }
  return compact ? 'Résultat' : 'Prono verrouillé';
}

/// Au-delà, le match sort du tableau Pronos — il reste dans « Mes pronos ».
const Duration pronoBoardLookback = Duration(days: 2);

String pronoScorePair(int home, int away) => '$home–$away';

/// Ligne calendrier : uniquement le score posé (le résultat est déjà en gros).
String pronoPostedLine({
  required int predHome,
  required int predAway,
  int? points,
}) {
  final pred = 'Ton prono ${pronoScorePair(predHome, predAway)}';
  if (points == null) return pred;
  if (points > 0) return '$pred  ·  +$points';
  return '$pred  ·  0 pt';
}

/// Ligne « ton prono vs score ». [live] = score encore en cours.
String pronoVersusResultLine({
  required int predHome,
  required int predAway,
  int? resHome,
  int? resAway,
  bool live = false,
  int? points,
}) {
  final pred = pronoScorePair(predHome, predAway);
  if (resHome == null || resAway == null) {
    return pronoPostedLine(
      predHome: predHome,
      predAway: predAway,
      points: points,
    );
  }
  final res = pronoScorePair(resHome, resAway);
  final vs = live ? 'Ton prono $pred  ·  live $res' : 'Ton prono $pred  ·  $res';
  if (points == null) return vs;
  if (points > 0) return '$vs  ·  +$points';
  return '$vs  ·  0 pt';
}
