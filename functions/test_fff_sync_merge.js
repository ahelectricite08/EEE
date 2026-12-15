'use strict';

/**
 * Run: node test_fff_sync_merge.js
 */
const assert = require('assert');
const {
  fffIsWafBlock,
  parseFffKickoffMs,
  deriveFffMatchStatus,
  mergeFffMatchFields,
  sameFixtureTeams,
  FFF_FINISHED_GRACE_MS,
} = require('./lib/fff_sync_helpers');

// ── Heure Europe/Paris (hiver UTC+1, été UTC+2) ──────────────────────────────
assert.strictEqual(
  new Date(parseFffKickoffMs('2027-01-16T00:00:00+00:00', '18H30')).toISOString(),
  '2027-01-16T17:30:00.000Z',
);
assert.strictEqual(
  new Date(parseFffKickoffMs('2026-08-23', '16H00')).toISOString(),
  '2026-08-23T14:00:00.000Z',
);
// Lendemain du passage à l’heure d’été.
assert.strictEqual(
  new Date(parseFffKickoffMs('2027-03-28', '15H00')).toISOString(),
  '2027-03-28T13:00:00.000Z',
);
// Sans heure : 15h Paris.
assert.strictEqual(
  new Date(parseFffKickoffMs('2027-02-06', null)).toISOString(),
  '2027-02-06T14:00:00.000Z',
);
assert.strictEqual(parseFffKickoffMs(null, '15H00'), null);
assert.strictEqual(parseFffKickoffMs('', ''), null);

// ── WAF ──────────────────────────────────────────────────────────────────────
assert.strictEqual(fffIsWafBlock(403, '<!doctype html><html lang=fr>'), true);
assert.strictEqual(fffIsWafBlock(403, '{"error":"x"}'), false);
assert.strictEqual(fffIsWafBlock(500, '<html>'), false);

// ── Statut ───────────────────────────────────────────────────────────────────
const now = Date.UTC(2026, 11, 14, 12);
assert.strictEqual(deriveFffMatchStatus({ apiScored: true, dateMs: now + 1e9, nowMs: now }), 'finished');
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, prevStatus: 'live', dateMs: now - 1e7, nowMs: now }), 'live');
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, prevScored: true, prevStatus: 'finished', dateMs: now + 1e9, nowMs: now }), 'finished');
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, dateMs: now + 3600000, nowMs: now }), 'upcoming');
// Coup d’envoi passé mais dans la marge : pas encore « terminé ».
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, dateMs: now - 3600000, nowMs: now }), 'upcoming');
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, dateMs: now - FFF_FINISHED_GRACE_MS - 1, nowMs: now }), 'finished');
// Report sans nouvelle date : on garde l’état connu.
assert.strictEqual(deriveFffMatchStatus({ apiScored: false, prevStatus: 'upcoming', dateMs: null, nowMs: now }), 'upcoming');

// ── Fusion : jamais de score remis à null, date conservée si FFF la retire ──
const prev = {
  team1: 'SEDAN ARDENNES CS', team2: 'STADE DE REIMS', logo1: 'a', logo2: 'b',
  score1: 2, score2: 1, dateMs: now - 7 * 86400000, competition: 'Régional 1',
  status: 'finished', fffId: '1', fffSeason: '2026-2027', lieu: 'Dugauguez', ville: 'Sedan', journee: 13,
};
const apiNoScore = {
  team1: 'SEDAN ARDENNES CS', team2: 'STADE DE REIMS', logo1: null, logo2: null,
  score1: null, score2: null, dateMs: prev.dateMs, competition: 'Régional 1',
  fffId: '1', fffSeason: '2026-2027', lieu: '', ville: '', journee: 13,
};
let m = mergeFffMatchFields(prev, apiNoScore, now);
assert.strictEqual(m.score1, 2);
assert.strictEqual(m.score2, 1);
assert.strictEqual(m.status, 'finished');
assert.strictEqual(m.logo1, 'a');
assert.strictEqual(m.lieu, 'Dugauguez');

// Logo admin / existant prioritaire sur une nouvelle URL FFF.
m = mergeFffMatchFields(
  prev,
  { ...apiNoScore, logo1: 'https://cdn-fff.example/new.jpg', logo2: 'https://cdn-fff.example/new2.jpg' },
  now,
);
assert.strictEqual(m.logo1, 'a');
assert.strictEqual(m.logo2, 'b');
// Trou : la FFF remplit seulement si la fiche n’a pas de logo.
m = mergeFffMatchFields(
  { ...prev, logo1: null, logo2: '' },
  { ...apiNoScore, logo1: 'https://cdn-fff.example/fill.jpg', logo2: 'https://cdn-fff.example/fill2.jpg' },
  now,
);
assert.strictEqual(m.logo1, 'https://cdn-fff.example/fill.jpg');
assert.strictEqual(m.logo2, 'https://cdn-fff.example/fill2.jpg');

m = mergeFffMatchFields(prev, { ...apiNoScore, dateMs: null }, now);
assert.strictEqual(m.dateMs, prev.dateMs);
assert.strictEqual(m.dateTbd, true);

// Report : nouvelle date FFF appliquée, match pas scoré repasse « à venir ».
const prevPast = { ...prev, score1: null, score2: null, status: 'finished' };
const moved = now + 30 * 86400000;
m = mergeFffMatchFields(prevPast, { ...apiNoScore, dateMs: moved }, now);
assert.strictEqual(m.dateMs, moved);
assert.strictEqual(m.status, 'upcoming');

// Score FFF publié → écrit.
m = mergeFffMatchFields(prevPast, { ...apiNoScore, score1: 3, score2: 0 }, now);
assert.strictEqual(m.score1, 3);
assert.strictEqual(m.status, 'finished');

// Nouvelle fiche.
m = mergeFffMatchFields(null, { ...apiNoScore, dateMs: moved }, now);
assert.strictEqual(m.score1, null);
assert.strictEqual(m.status, 'upcoming');

// ── Doublons manuels (libellés différents) ───────────────────────────────────
assert.strictEqual(sameFixtureTeams('FC HAYBES', 'SEDAN ARDENNES CS', 'F.C. DE HAYBES', 'SEDAN ARDENNES CS'), true);
assert.strictEqual(sameFixtureTeams('UCS COSNE SUR LOIRE', 'CS SEDAN ARDENNES', 'COSNE UCS FOOTBALL', 'SEDAN ARDENNES CS'), true);
assert.strictEqual(sameFixtureTeams('SEDAN ARDENNES CS', 'MEIX DEVANT VIRTON', 'SEDAN ARDENNES CS', 'MEIX VIRTON'), true);
assert.strictEqual(sameFixtureTeams('SEDAN ARDENNES CS', 'Reims Christo', 'SEDAN ARDENNES CS', 'REIMS CHRISTO FC'), true);
// Domicile / extérieur inversés.
assert.strictEqual(sameFixtureTeams('SEDAN ARDENNES CS', 'FC HAGONDANGE', 'HAGONDANGE FC', 'SEDAN ARDENNES CS'), true);
assert.strictEqual(sameFixtureTeams('SEDAN ARDENNES CS', 'ONHAYE', 'SEDAN ARDENNES CS', 'SV OTTENAU'), false);
assert.strictEqual(sameFixtureTeams('BOGNY FC', 'AMNEVILLE CSO', 'SEDAN ARDENNES CS', 'AMNEVILLE CSO'), false);

console.log('test_fff_sync_merge OK');
