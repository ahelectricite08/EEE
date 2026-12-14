const test = require('node:test');
const assert = require('node:assert');
const { allPostNames } = require('./lib/benevole_catalog');
const {
  proposeAffectations,
  visibleToVolunteer,
} = require('./lib/benevole_assign');

test('catalogue : 18 postes uniques', () => {
  const names = allPostNames();
  assert.strictEqual(names.length, 18);
  assert.strictEqual(new Set(names).size, 18);
  assert.ok(names.includes('Réalisateur'));
  assert.ok(names.includes('Commentateur match'));
  assert.ok(names.includes('Technicien polyvalent'));
});

test('1er vœu départage deux présents', () => {
  const slots = [
    { postName: 'Réalisateur', slotIndex: 0, priority: 1 },
    { postName: 'Ralenti', slotIndex: 0, priority: 1 },
  ];
  const candidates = [
    {
      userId: 'a',
      displayName: 'Alice',
      status: 'PRESENT',
      postes: ['Réalisateur', 'Ralenti'],
      wishes: ['Réalisateur', 'Ralenti'],
      pastAssignments: 0,
    },
    {
      userId: 'b',
      displayName: 'Bob',
      status: 'PRESENT',
      postes: ['Réalisateur', 'Ralenti'],
      wishes: ['Ralenti', 'Réalisateur'],
      pastAssignments: 0,
    },
  ];
  const out = proposeAffectations(slots, candidates);
  const real = out.find((s) => s.postName === 'Réalisateur');
  const ral = out.find((s) => s.postName === 'Ralenti');
  assert.strictEqual(real.userId, 'a');
  assert.strictEqual(ral.userId, 'b');
});

test('une personne ne prend pas deux postes', () => {
  const slots = [
    { postName: 'Réalisateur', slotIndex: 0, priority: 1 },
    { postName: 'Ralenti', slotIndex: 0, priority: 1 },
  ];
  const out = proposeAffectations(slots, [
    {
      userId: 'a',
      displayName: 'Alice',
      status: 'PRESENT',
      postes: [],
      wishes: ['Réalisateur'],
    },
  ]);
  const filled = out.filter((s) => s.userId);
  assert.strictEqual(filled.length, 1);
  assert.strictEqual(filled[0].postName, 'Réalisateur');
});

test('profil renseigné : pas de poste hors compétences', () => {
  const out = proposeAffectations(
    [{ postName: 'Réalisateur', slotIndex: 0, priority: 1 }],
    [
      {
        userId: 'd',
        displayName: 'Dana',
        status: 'PRESENT',
        postes: ['Statisticien'],
        wishes: ['Réalisateur'],
      },
    ],
  );
  assert.strictEqual(out[0].userId, '');
});

test('absent exclu, poste multi prioritaire', () => {
  const out = proposeAffectations(
    [
      { postName: 'Commentateur match', slotIndex: 0, priority: 0 },
      { postName: 'Ralenti', slotIndex: 0, priority: 1 },
    ],
    [
      {
        userId: 'a',
        displayName: 'Alice',
        status: 'PRESENT',
        postes: [],
        wishes: ['Ralenti'],
      },
      {
        userId: 'c',
        displayName: 'Chloé',
        status: 'ABSENT',
        postes: [],
        wishes: ['Commentateur match'],
      },
    ],
  );
  const com = out.find((s) => s.postName === 'Commentateur match');
  const ral = out.find((s) => s.postName === 'Ralenti');
  assert.strictEqual(com.userId, 'a');
  assert.strictEqual(ral.userId, '');
});

test('technicien polyvalent est un poste comme les autres', () => {
  const out = proposeAffectations(
    [
      { postName: 'Technicien polyvalent', slotIndex: 0, priority: 1 },
      { postName: 'Réalisateur', slotIndex: 0, priority: 1 },
    ],
    [
      {
        userId: 'p',
        displayName: 'Paul',
        status: 'PRESENT',
        postes: ['Technicien polyvalent'],
        wishes: ['Technicien polyvalent'],
      },
      {
        userId: 'a',
        displayName: 'Alice',
        status: 'PRESENT',
        postes: ['Réalisateur'],
        wishes: ['Réalisateur'],
      },
    ],
  );
  const poly = out.find((slot) => slot.postName === 'Technicien polyvalent');
  const real = out.find((slot) => slot.postName === 'Réalisateur');
  assert.strictEqual(poly.userId, 'p');
  assert.strictEqual(real.userId, 'a');
  assert.strictEqual(poly.fullChain, undefined);
});

test('événement visible seulement s’il est publié, ouvert, récent', () => {
  const now = Date.parse('2026-12-14T12:00:00Z');
  assert.strictEqual(
    visibleToVolunteer(
      { published: true, open: true, kickoffAt: '2026-12-14T15:00:00Z' },
      now,
    ),
    true,
  );
  assert.strictEqual(
    visibleToVolunteer(
      { published: true, open: false, kickoffAt: '2026-12-14T15:00:00Z' },
      now,
    ),
    false,
  );
  assert.strictEqual(
    visibleToVolunteer(
      { published: false, open: true, kickoffAt: null },
      now,
    ),
    false,
  );
  assert.strictEqual(
    visibleToVolunteer(
      { published: true, open: true, kickoffAt: '2026-12-10T15:00:00Z' },
      now,
    ),
    false,
  );
});
