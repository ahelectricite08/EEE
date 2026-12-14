/// Postes du catalogue bénévoles (repris du back Antoine, skills.catalog.ts).
class BenevoleSkill {
  final String category;
  final String name;
  final int slots;

  const BenevoleSkill(this.category, this.name, this.slots);
}

class BenevoleSkillCatalog {
  BenevoleSkillCatalog._();

  static const String polyvalentName = 'Technicien polyvalent';

  static const List<BenevoleSkill> all = [
    BenevoleSkill('Polyvalent', polyvalentName, 1),
    BenevoleSkill('Cadrage', 'Cadreur plan large', 1),
    BenevoleSkill('Cadrage', 'Cadreur plan serré', 1),
    BenevoleSkill('Cadrage', 'Cadreur 16m stabi', 1),
    BenevoleSkill('Cadrage', 'Cadreur 16m', 1),
    BenevoleSkill('Cadrage', 'Cadreur bord terrain stabi', 1),
    BenevoleSkill('Cadrage', 'Cadreur bord terrain', 1),
    BenevoleSkill('Réalisation', 'Réalisateur', 1),
    BenevoleSkill('Réalisation', 'Responsable Post Prod', 1),
    BenevoleSkill('Réalisation', 'Ralenti', 1),
    BenevoleSkill('Commentateur', 'Commentateur match', 2),
    BenevoleSkill('Commentateur', 'Commentateur bord terrain', 2),
    BenevoleSkill('Statistiques', 'Statisticien', 2),
    BenevoleSkill('Régisseur', 'Chef régisseur', 1),
    BenevoleSkill('Régisseur', 'Régisseur tribune', 1),
    BenevoleSkill('Régisseur', 'Régisseur Edition', 1),
    BenevoleSkill('Régisseur', 'Régisseur pelouse', 1),
    BenevoleSkill('Socials', 'Community Manager', 2),
  ];

  static List<String> get names =>
      all.map((skill) => skill.name).toList(growable: false);

  static List<String> categories() {
    final seen = <String>[];
    for (final skill in all) {
      if (!seen.contains(skill.category)) seen.add(skill.category);
    }
    return seen;
  }

  static List<BenevoleSkill> inCategory(String category) =>
      all.where((skill) => skill.category == category).toList(growable: false);
}
