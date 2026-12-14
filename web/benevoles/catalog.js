/** Postes bénévoles — même catalogue que le back Antoine (skills.catalog.ts). */

const POLYVALENT_NAME = 'Technicien polyvalent';

const BENEVOLE_CATALOG = [
  {
    name: 'Polyvalent',
    skills: [{ name: POLYVALENT_NAME, slots: 1 }],
  },
  {
    name: 'Cadrage',
    skills: [
      { name: 'Cadreur plan large', slots: 1 },
      { name: 'Cadreur plan serré', slots: 1 },
      { name: 'Cadreur 16m stabi', slots: 1 },
      { name: 'Cadreur 16m', slots: 1 },
      { name: 'Cadreur bord terrain stabi', slots: 1 },
      { name: 'Cadreur bord terrain', slots: 1 },
    ],
  },
  {
    name: 'Réalisation',
    skills: [
      { name: 'Réalisateur', slots: 1 },
      { name: 'Responsable Post Prod', slots: 1 },
      { name: 'Ralenti', slots: 1 },
    ],
  },
  {
    name: 'Commentateur',
    skills: [
      { name: 'Commentateur match', slots: 2 },
      { name: 'Commentateur bord terrain', slots: 2 },
    ],
  },
  {
    name: 'Statistiques',
    skills: [{ name: 'Statisticien', slots: 2 }],
  },
  {
    name: 'Régisseur',
    skills: [
      { name: 'Chef régisseur', slots: 1 },
      { name: 'Régisseur tribune', slots: 1 },
      { name: 'Régisseur Edition', slots: 1 },
      { name: 'Régisseur pelouse', slots: 1 },
    ],
  },
  {
    name: 'Socials',
    skills: [{ name: 'Community Manager', slots: 2 }],
  },
];

function allPostNames() {
  const names = [];
  const seen = new Set();
  for (const cat of BENEVOLE_CATALOG) {
    for (const sk of cat.skills) {
      const name = String(sk.name || '').trim();
      if (!name || seen.has(name)) continue;
      seen.add(name);
      names.push(name);
    }
  }
  return names;
}

function catalogNameSet() {
  return new Set(allPostNames().map((n) => n.toLowerCase()));
}

const benevoleCatalogApi = {
  BENEVOLE_CATALOG,
  POLYVALENT_NAME,
  allPostNames,
  catalogNameSet,
};

if (typeof module !== 'undefined' && module.exports) {
  module.exports = benevoleCatalogApi;
}
if (typeof globalThis !== 'undefined') {
  globalThis.BenevoleCatalog = benevoleCatalogApi;
}
