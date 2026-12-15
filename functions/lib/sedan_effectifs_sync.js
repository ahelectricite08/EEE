'use strict';

/**
 * Sync effectifs CSSA depuis https://cs-sedan.fr/effectifs (#panel-r1 / #panel-r2).
 * Joueurs (`/media/players/`) + staff technique (`/media/staff/`).
 * Logique pure + helpers Storage — testable sans Firebase.
 */

const EFFECTIFS_URL = 'https://cs-sedan.fr/effectifs';
const SOURCE = 'cs_sedan_effectifs';

const ROLE_TO_POS = {
  gardien: 'GB',
  gardiens: 'GB',
  défenseur: 'DEF',
  defenseur: 'DEF',
  défenseurs: 'DEF',
  defenseurs: 'DEF',
  milieu: 'MIL',
  milieux: 'MIL',
  attaquant: 'ATT',
  attaquants: 'ATT',
};

function _decodeEntities(s) {
  return String(s || '')
    .replace(/&#x27;|&apos;/gi, "'")
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCharCode(parseInt(h, 16)));
}

function titleCaseName(raw) {
  const s = _decodeEntities(raw).trim().replace(/\s+/g, ' ');
  if (!s) return '';
  return s
    .toLowerCase()
    .split(' ')
    .map((part) => {
      if (!part) return part;
      return part
        .split('-')
        .map((seg) => {
          if (!seg) return seg;
          if (seg.includes("'")) {
            return seg
              .split("'")
              .map((bit, i) =>
                i === 0
                  ? bit
                  : bit.charAt(0).toUpperCase() + bit.slice(1),
              )
              .join("'")
              .replace(/^([a-z])/, (c) => c.toUpperCase());
          }
          return seg.charAt(0).toUpperCase() + seg.slice(1);
        })
        .join('-');
    })
    .join(' ');
}

function normalizeNameKey(raw) {
  return _decodeEntities(raw)
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

function _normalizeRoleKey(role) {
  return _decodeEntities(role)
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

function mapRoleToPosition(role) {
  const key = _normalizeRoleKey(role);
  return ROLE_TO_POS[key] || ROLE_TO_POS[key.replace(/s$/, '')] || null;
}

/** Entraîneur / coach / staff technique (hors postes joueur). */
function isCoachRole(role) {
  const key = _normalizeRoleKey(role);
  if (!key) return false;
  if (mapRoleToPosition(role)) return false;
  return /entraineur|coach|preparateur|kine|dirigeant|staff|team\s*manager|logistique|recrutement/.test(
    key,
  );
}

function absolutePhotoUrl(src) {
  const s = String(src || '').trim();
  if (!s) return '';
  if (/^https?:\/\//i.test(s)) return s;
  if (s.startsWith('//')) return `https:${s}`;
  if (s.startsWith('/')) return `https://cs-sedan.fr${s}`;
  return `https://cs-sedan.fr/${s}`;
}

/**
 * Parse HTML SSR de /effectifs → { r1: Player[], r2: Player[] }.
 * Cartes : <article class="sp-person"> ou <a class="sp-person is-link">
 * (« Voir la fiche »). Photo /media/players/ optionnelle.
 * Placeholder /media/staff/ sur un poste joueur → import sans photo.
 * Staff technique → role coach + photo staff.
 * Skip uniquement si pas de nom.
 */
function parseEffectifsHtml(html) {
  const cheerio = require('cheerio');
  const $ = cheerio.load(String(html || ''));

  function parsePanel(panelId, team) {
    const root = $(`#${panelId}`);
    if (!root.length) return [];
    const out = [];
    const seen = new Set();
    // article.sp-person + a.sp-person.is-link (« Voir la fiche »).
    root.find('article.sp-person, a.sp-person').each((_, el) => {
      const $el = $(el);
      const nameRaw = $el.find('strong').first().text();
      const name = titleCaseName(nameRaw);
      if (!name) return;
      const key = normalizeNameKey(name);
      if (!key || seen.has(key)) return;

      const imgPlayers = $el.find('img[src*="/media/players/"]').first();
      const imgStaff = $el.find('img[src*="/media/staff/"]').first();
      const role = $el.find('.sp-person-role').first().text().trim();
      const playerPos = mapRoleToPosition(role);
      const coachRole = isCoachRole(role);

      let src = '';
      let slug = null;
      let coach = false;
      let sourcePhotoUrl = null;

      if (imgPlayers.length) {
        src = String(imgPlayers.attr('src') || '').trim();
        const slugMatch = src.match(
          /\/media\/players\/([^/?#]+)\.(webp|jpg|jpeg|png)/i,
        );
        slug = slugMatch ? slugMatch[1] : null;
        sourcePhotoUrl = absolutePhotoUrl(src) || null;
        coach = coachRole;
      } else if (playerPos) {
        // Poste joueur sans /media/players/ (souvent placeholder staff) → sans photo.
        coach = false;
        sourcePhotoUrl = null;
        slug = null;
      } else if (imgStaff.length && coachRole) {
        src = String(imgStaff.attr('src') || '').trim();
        const slugMatch = src.match(
          /\/media\/staff\/([^/?#]+)\.(webp|jpg|jpeg|png)/i,
        );
        slug = slugMatch ? slugMatch[1] : null;
        sourcePhotoUrl = absolutePhotoUrl(src) || null;
        coach = true;
      } else if (imgStaff.length) {
        src = String(imgStaff.attr('src') || '').trim();
        const slugMatch = src.match(
          /\/media\/staff\/([^/?#]+)\.(webp|jpg|jpeg|png)/i,
        );
        slug = slugMatch ? slugMatch[1] : null;
        sourcePhotoUrl = absolutePhotoUrl(src) || null;
        coach = true;
      } else if (coachRole) {
        coach = true;
        sourcePhotoUrl = null;
        slug = null;
      }
      // sinon : nom seul → joueur sans photo / poste

      seen.add(key);
      const numText = $el.find('.sp-person-number').first().text().trim();
      const number = Number.parseInt(numText, 10);

      const row = {
        team,
        name,
        number: Number.isFinite(number) && number > 0 ? number : null,
        position: coach
          ? role
            ? _decodeEntities(role).trim()
            : 'Entraîneur'
          : playerPos,
        sourceSlug: slug,
        sourcePhotoUrl,
      };
      if (coach) row.role = 'coach';
      out.push(row);
    });
    return out;
  }

  return {
    r1: parsePanel('panel-r1', 'r1'),
    r2: parsePanel('panel-r2', 'r2'),
    sourceUrl: EFFECTIFS_URL,
    source: SOURCE,
  };
}

function _playerIdFromSlugOrName(slug, name) {
  const fromSlug = String(slug || '')
    .toLowerCase()
    .replace(/[^a-z0-9_-]+/g, '_')
    .replace(/^_|_$/g, '');
  if (fromSlug) return fromSlug;
  const fromName = normalizeNameKey(name).replace(/\s+/g, '_');
  return fromName || `player_${Date.now().toString(36)}`;
}

/**
 * Fusionne la liste site avec l’effectif Firestore existant.
 * - Conserve les ids / photos Storage déjà en place
 * - Conserve les joueurs `manual: true` absents du site
 */
function mergeSquadPlayers(existingPlayers, scrapedPlayers) {
  const existing = Array.isArray(existingPlayers) ? existingPlayers : [];
  const scraped = Array.isArray(scrapedPlayers) ? scrapedPlayers : [];

  const bySlug = new Map();
  const byName = new Map();
  for (const p of existing) {
    if (!p || typeof p !== 'object') continue;
    const slug = String(p.sourceSlug || '').trim().toLowerCase();
    if (slug) bySlug.set(slug, p);
    const nk = normalizeNameKey(p.name);
    if (nk) byName.set(nk, p);
  }

  const usedIds = new Set();
  const merged = [];
  for (const s of scraped) {
    const slug = String(s.sourceSlug || '').trim().toLowerCase();
    const nk = normalizeNameKey(s.name);
    const prev = (slug && bySlug.get(slug)) || (nk && byName.get(nk)) || null;
    let id = prev && prev.id ? String(prev.id) : _playerIdFromSlugOrName(slug, s.name);
    if (usedIds.has(id)) {
      id = `${id}_${Date.now().toString(36)}`;
    }
    usedIds.add(id);
    const photoUrl =
      (s.photoUrl && String(s.photoUrl).trim()) ||
      (prev && prev.photoUrl && String(prev.photoUrl).trim()) ||
      '';
    const row = {
      id,
      name: s.name,
      manual: false,
    };
    if (s.number != null) row.number = s.number;
    if (s.position) row.position = s.position;
    if (photoUrl) row.photoUrl = photoUrl;
    if (slug) row.sourceSlug = slug;
    if (s.role === 'coach') row.role = 'coach';
    merged.push(row);
  }

  for (const p of existing) {
    if (!p || p.manual !== true) continue;
    const nk = normalizeNameKey(p.name);
    const already = merged.some((m) => normalizeNameKey(m.name) === nk);
    if (already) continue;
    const id = String(p.id || '').trim() || _playerIdFromSlugOrName('', p.name);
    if (usedIds.has(id)) continue;
    usedIds.add(id);
    merged.push({ ...p, id, manual: true });
  }

  const order = { GB: 0, DEF: 1, MIL: 2, ATT: 3 };
  merged.sort((a, b) => {
    const coachA = a.role === 'coach' ? 1 : 0;
    const coachB = b.role === 'coach' ? 1 : 0;
    if (coachA !== coachB) return coachA - coachB;
    const ra = order[a.position] ?? (coachA ? 8 : 9);
    const rb = order[b.position] ?? (coachB ? 8 : 9);
    if (ra !== rb) return ra - rb;
    const na = a.number ?? 999;
    const nb = b.number ?? 999;
    if (na !== nb) return na - nb;
    return String(a.name).localeCompare(String(b.name), 'fr');
  });

  return merged;
}

module.exports = {
  EFFECTIFS_URL,
  SOURCE,
  titleCaseName,
  normalizeNameKey,
  mapRoleToPosition,
  isCoachRole,
  absolutePhotoUrl,
  parseEffectifsHtml,
  mergeSquadPlayers,
};
