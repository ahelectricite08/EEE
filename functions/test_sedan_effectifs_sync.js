'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const {
  parseEffectifsHtml,
  mergeSquadPlayers,
  titleCaseName,
  mapRoleToPosition,
} = require('./lib/sedan_effectifs_sync');

const FIXTURE = path.join(__dirname, 'test_fixtures', 'effectifs_sample.html');

describe('sedan_effectifs_sync', () => {
  it('titleCaseName gère apostrophes et tirets', () => {
    assert.equal(titleCaseName("N'FALY CAMARA"), "N'Faly Camara");
    assert.equal(titleCaseName('KALVIN LUMBOMBO-KALALA'), 'Kalvin Lumbombo-Kalala');
  });

  it('mapRoleToPosition', () => {
    assert.equal(mapRoleToPosition('Gardien'), 'GB');
    assert.equal(mapRoleToPosition('Défenseur'), 'DEF');
    assert.equal(mapRoleToPosition('Milieu'), 'MIL');
    assert.equal(mapRoleToPosition('Attaquant'), 'ATT');
  });

  it('isCoachRole détecte le staff', () => {
    const { isCoachRole } = require('./lib/sedan_effectifs_sync');
    assert.equal(isCoachRole('Entraîneur principal'), true);
    assert.equal(isCoachRole('Coach adjoint en charge de la vidéo'), true);
    assert.equal(isCoachRole('Gardien'), false);
  });

  it('parseEffectifsHtml lit R1 et R2 depuis la fixture club', () => {
    const html = fs.readFileSync(FIXTURE, 'utf8');
    const parsed = parseEffectifsHtml(html);
    assert.ok(parsed.r1.length >= 20, `r1=${parsed.r1.length}`);
    assert.ok(parsed.r2.length >= 10, `r2=${parsed.r2.length}`);
    const maronne = parsed.r1.find((p) => /maronne/i.test(p.name));
    assert.ok(maronne);
    assert.equal(maronne.number, 1);
    assert.equal(maronne.position, 'GB');
    assert.ok(maronne.sourcePhotoUrl.includes('r1-yanis-maronne'));
    const camaraR1 = parsed.r1.find((p) => /camara/i.test(p.name));
    assert.ok(camaraR1, 'N Faly listé aussi en R1');
    const camaraR2 = parsed.r2.find((p) => /camara/i.test(p.name));
    assert.ok(camaraR2);
    const coachesR1 = parsed.r1.filter((p) => p.role === 'coach');
    assert.ok(coachesR1.length >= 4, `coaches r1=${coachesR1.length}`);
    const phil = coachesR1.find((p) => /philippoteaux/i.test(p.name));
    assert.ok(phil);
    assert.ok(String(phil.sourcePhotoUrl).includes('/media/staff/'));
    assert.match(String(phil.position), /entra[iî]neur/i);
  });

  it('parseEffectifsHtml inclut a.sp-person is-link (Voir la fiche)', () => {
    const html = fs.readFileSync(FIXTURE, 'utf8');
    const parsed = parseEffectifsHtml(html);
    const ngbakoto = parsed.r1.find((p) => /ngbakoto/i.test(p.name));
    assert.ok(ngbakoto, 'Yeni Ngbakoto (carte lien fiche) doit être scrapé');
    assert.equal(ngbakoto.number, 23);
    assert.equal(ngbakoto.position, 'ATT');
    assert.equal(ngbakoto.sourceSlug, 'r1-yeni-ngbakoto');
    assert.ok(ngbakoto.sourcePhotoUrl.includes('r1-yeni-ngbakoto.webp'));
  });

  it('parseEffectifsHtml importe joueurs sans photo (placeholder staff ignoré)', () => {
    const html = fs.readFileSync(FIXTURE, 'utf8');
    const parsed = parseEffectifsHtml(html);
    const zeghdane = parsed.r2.find((p) => /zeghdane/i.test(p.name));
    assert.ok(zeghdane, 'Islem Zeghdane sans photo joueur doit être scrapé');
    assert.equal(zeghdane.position, 'MIL');
    assert.equal(zeghdane.sourcePhotoUrl, null);
    assert.equal(zeghdane.sourceSlug, null);
    assert.notEqual(zeghdane.role, 'coach');
    // Staff technique : importé avec role coach (pas confondu avec joueur).
    const phil = parsed.r1.find((p) => /philippoteaux/i.test(p.name));
    assert.ok(phil && phil.role === 'coach');
  });

  it('mergeSquadPlayers conserve manual et réutilise les ids', () => {
    const existing = [
      {
        id: 'old_maronne',
        name: 'Yanis Maronne',
        sourceSlug: 'r1-yanis-maronne',
        photoUrl: 'https://firebasestorage.googleapis.com/v0/b/x/o/a',
      },
      {
        id: 'guest_1',
        name: 'Joueur Test',
        manual: true,
        position: 'ATT',
      },
    ];
    const scraped = [
      {
        name: 'Yanis Maronne',
        number: 1,
        position: 'GB',
        sourceSlug: 'r1-yanis-maronne',
        photoUrl: 'https://new.example/m.webp',
      },
      {
        name: 'Nouveau Joueur',
        number: 99,
        position: 'ATT',
        sourceSlug: 'r1-nouveau-joueur',
      },
    ];
    const merged = mergeSquadPlayers(existing, scraped);
    const m = merged.find((p) => p.sourceSlug === 'r1-yanis-maronne');
    assert.equal(m.id, 'old_maronne');
    assert.equal(m.photoUrl, 'https://new.example/m.webp');
    assert.ok(merged.some((p) => p.id === 'guest_1' && p.manual === true));
    assert.ok(merged.some((p) => p.sourceSlug === 'r1-nouveau-joueur'));
  });
});
