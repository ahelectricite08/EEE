part of '../home_screen.dart';

Stream<String?> _watchHomeStadiumHero(String teamName) =>
    HomeStadiumDatasource().watchStadiumImageUrl(teamName);

Color _catColor(String cat) {
  switch (cat.toUpperCase()) {
    case 'RÉSULTATS':
      return const Color(0xFF2F8F6B);
    case 'AVANT-MATCH':
      return const Color(0xFFB87333);
    case 'CHRONIQUES SEDANAISES':
      return const Color(0xFF2B6CB0);
    case 'ANALYSE':
      return const Color(0xFF7A5AF8);
    case 'COULISSES':
      return const Color(0xFF9A6B39);
    case 'CLUB':
      return _kRed;
    case ArticleModel.kUncategorizedToutOnly:
      return _kGrey;
    default:
      return _kGrey;
  }
}

bool _isSedanMatch(MatchModel match) {
  final team1 = match.team1.toUpperCase();
  final team2 = match.team2.toUpperCase();
  return team1.contains('SEDAN') ||
      team1.contains('CSSA') ||
      team2.contains('SEDAN') ||
      team2.contains('CSSA');
}

/// Victoire / défaite / nul du point de vue du CSSA (team1 = domicile, team2 = extérieur).
String _cssaResultLabel(MatchModel match) {
  if (match.score1 == null || match.score2 == null) return 'EN ATTENTE';
  final s1 = match.score1!;
  final s2 = match.score2!;
  final t1 = match.team1.toUpperCase();
  final t2 = match.team2.toUpperCase();
  final sedan1 = t1.contains('SEDAN') || t1.contains('CSSA');
  final sedan2 = t2.contains('SEDAN') || t2.contains('CSSA');
  if (!sedan1 && !sedan2) {
    if (s1 == s2) return 'MATCH NUL';
    return s1 > s2 ? 'VICTOIRE' : 'DÉFAITE';
  }
  final cssaGoals = sedan1 ? s1 : s2;
  final oppGoals = sedan1 ? s2 : s1;
  if (cssaGoals == oppGoals) return 'MATCH NUL';
  return cssaGoals > oppGoals ? 'VICTOIRE' : 'DÉFAITE';
}

/// Couleur du pastille résultat (vert / or nul / rouge / gris).
Color _cssaResultAccent(MatchModel match) {
  switch (_cssaResultLabel(match)) {
    case 'VICTOIRE':
      return _kGreen;
    case 'DÉFAITE':
      return _kRed;
    case 'MATCH NUL':
      return _kGrey;
    default:
      return _kGrey;
  }
}

bool _looseTeamName(String a, String b) {
  final at = a.trim().toUpperCase();
  final bt = b.trim().toUpperCase();
  if (at.isEmpty || bt.isEmpty) return false;
  final aw = at
      .split(RegExp(r'\s+'))
      .firstWhere((s) => s.isNotEmpty, orElse: () => at);
  final bw = bt
      .split(RegExp(r'\s+'))
      .firstWhere((s) => s.isNotEmpty, orElse: () => bt);
  return at.contains(bw) || bt.contains(aw);
}
