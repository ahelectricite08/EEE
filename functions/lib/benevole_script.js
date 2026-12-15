/**
 * Script match auto (bureau des dispos) — helpers purs (sans I/O).
 * Modèle repris du zip back Antoine (script-content + script-pdf.renderer).
 */

const crypto = require('crypto');
const { SCRIPT_INTRO_NOTES, SCRIPT_SECTIONS } = require('./benevole_script_content');
const CAMERA_CONTROLS_DATA_URI = require('./benevole_script_camera');

/** Firestore `app_config/benevole_script_template` — surcharge admin / CM. */
const SCRIPT_TEMPLATE_CONFIG_DOC = 'benevole_script_template';
const DEFAULT_DOCUMENT_TITLE = 'Script - Jour de Match DVCR';
const ALLOWED_BLOCK_KINDS = new Set([
  'heading',
  'item',
  'text',
  'time',
  'note',
  'image',
]);

const SEDAN_LAT = 49.7019;
const SEDAN_LON = 4.9403;
const ARRIVAL_BEFORE_KICKOFF_MS = 2.5 * 60 * 60 * 1000;
const COMPASS = [
  'nord',
  'nord est',
  'est',
  'sud est',
  'sud',
  'sud ouest',
  'ouest',
  'nord ouest',
];

function modeFromWmo(code) {
  const n = Number(code);
  if (!Number.isFinite(n) || n < 0) return 'none';
  if (n === 0 || n === 1) return 'clear';
  if (n === 2) return 'sunClouds';
  if (n === 3) return 'clouds';
  if (n === 45 || n === 48) return 'fog';
  if ((n >= 51 && n <= 67) || (n >= 80 && n <= 82)) return 'rain';
  if ((n >= 71 && n <= 77) || (n >= 85 && n <= 86)) return 'snow';
  if (n >= 95 && n <= 99) return 'storm';
  return 'clouds';
}

function weatherLabelFr(mode) {
  switch (mode) {
    case 'clear':
      return 'Soleil';
    case 'sunClouds':
      return 'Éclaircies';
    case 'clouds':
      return 'Nuageux';
    case 'rain':
      return 'Pluie';
    case 'storm':
      return 'Orage';
    case 'snow':
      return 'Neige';
    case 'fog':
      return 'Brouillard';
    default:
      return null;
  }
}

function clubWeatherLine(mode, tempC) {
  switch (mode) {
    case 'rain':
      return 'Sors le K-way';
    case 'storm':
      return 'Ça va péter';
    case 'snow':
      return 'Dugauguez sous la neige';
    case 'clear':
    case 'sunClouds':
    case 'clouds':
      if (tempC == null) return null;
      if (tempC <= 12) return 'Sort le doudoune';
      if (mode === 'clouds') return null;
      if (tempC >= 28) return 'Ça va cramer';
      if (tempC >= 20) return 'Casquette';
      return null;
    default:
      return null;
  }
}

function kickoffDate(value) {
  if (!value) return null;
  if (typeof value.toDate === 'function') {
    const d = value.toDate();
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (value instanceof Date && !Number.isNaN(value.getTime())) return value;
  if (typeof value === 'number' && Number.isFinite(value)) {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'string' && value.trim()) {
    const d = new Date(value.trim());
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (value && typeof value.seconds === 'number') {
    const d = new Date(value.seconds * 1000);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

function dayKey(d) {
  const y = d.getFullYear().toString().padStart(4, '0');
  const m = (d.getMonth() + 1).toString().padStart(2, '0');
  const day = d.getDate().toString().padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function effectiveKickoff(d) {
  if (d.getHours() === 0 && d.getMinutes() === 0) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 15, 0, 0);
  }
  return d;
}

function isSedanSide(name) {
  const t = String(name || '').toUpperCase();
  return t.includes('SEDAN') || t.includes('CSSA');
}

function geocodeCandidates(event) {
  const out = [];
  const add = (raw) => {
    const t = String(raw || '').trim();
    if (!t) return;
    if (out.some((e) => e.toLowerCase() === t.toLowerCase())) return;
    out.push(t);
  };
  add(event.city);
  add(event.venue);
  if (event.venue && event.city) {
    const venue = String(event.venue).trim();
    const city = String(event.city).trim();
    if (venue && city && !venue.toLowerCase().includes(city.toLowerCase())) {
      add(`${venue}, ${city}`);
    }
  }
  if (isSedanSide(event.homeTeam)) add('Sedan');
  return out;
}

function collectConcernedUserIds(affectations) {
  const ids = [];
  const seen = new Set();
  for (const row of Array.isArray(affectations) ? affectations : []) {
    const uid = String((row && row.userId) || '').trim();
    if (!uid || seen.has(uid)) continue;
    seen.add(uid);
    ids.push(uid);
  }
  return ids;
}

function scriptDocId(eventId) {
  return `script_${String(eventId || '').trim()}`;
}

function scriptTitle(event) {
  const home = String((event && event.homeTeam) || '').trim() || 'Domicile';
  const away = String((event && event.awayTeam) || '').trim() || 'Extérieur';
  const custom = String((event && event.title) || '').trim();
  if (custom) return `Script · ${custom}`.slice(0, 120);
  return `Script · ${home} – ${away}`.slice(0, 120);
}

function formatKickoffFr(d) {
  if (!d) return 'Date à confirmer';
  try {
    return new Intl.DateTimeFormat('fr-FR', {
      timeZone: 'Europe/Paris',
      weekday: 'long',
      day: 'numeric',
      month: 'long',
      hour: '2-digit',
      minute: '2-digit',
    }).format(d);
  } catch (_) {
    return d.toISOString();
  }
}

function escapeHtml(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function buildScriptFingerprint({
  title,
  weatherLine,
  assignmentLines,
  concernedIds,
  contentKey,
}) {
  const ids = (concernedIds || []).slice().sort().join(',');
  const posts = (assignmentLines || []).join('|');
  return `${title || ''}|${weatherLine || ''}|${posts}|${ids}|${contentKey || ''}`;
}

function templateContentKey(template, extraNotes) {
  const t = template || defaultScriptTemplate();
  const intro = (t.introNotes || []).join('\n');
  const sections = (t.sections || [])
    .map((s) => {
      const blocks = (s.blocks || [])
        .map((b) => `${b.kind}:${b.title || ''}:${b.text || ''}:${b.file || ''}`)
        .join(';');
      return `${s.id}|${s.title}|${blocks}`;
    })
    .join('||');
  const extra = String(extraNotes || '').trim();
  const raw = `${t.documentTitle || ''}\n${intro}\n${extra}\n${sections}`;
  return crypto.createHash('sha1').update(raw).digest('hex').slice(0, 16);
}

function compassFromDegrees(deg) {
  const n = Number(deg);
  if (!Number.isFinite(n)) return '';
  return COMPASS[Math.round(n / 45) % 8];
}

function parisClock(date) {
  const parts = new Intl.DateTimeFormat('fr-FR', {
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
    timeZone: 'Europe/Paris',
  }).formatToParts(date);
  const get = (type) => parts.find((p) => p.type === type)?.value;
  return `${get('hour')}h${get('minute')}`;
}

function hourLabel(date) {
  return parisClock(date).replace(/h00$/, 'h');
}

function mapsRouteUrl(event) {
  const destination = [
    String((event && event.venue) || '').trim(),
    String((event && event.city) || '').trim(),
  ]
    .filter(Boolean)
    .join(' ');
  if (!destination) return null;
  return `https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(destination)}`;
}

function renderBlocksHtml(blocks) {
  const parts = [];
  for (const block of Array.isArray(blocks) ? blocks : []) {
    if (!block || !block.kind) continue;
    switch (block.kind) {
      case 'heading':
        parts.push(`<h3 class="block-h">${escapeHtml(block.text)}</h3>`);
        break;
      case 'item': {
        const level = Number(block.level) === 1 ? 1 : 0;
        parts.push(
          `<p class="item level-${level}">- ${escapeHtml(block.text)}</p>`,
        );
        break;
      }
      case 'text':
        parts.push(`<p class="text">${escapeHtml(block.text)}</p>`);
        break;
      case 'time':
        parts.push(`<p class="time">${escapeHtml(block.text)}</p>`);
        break;
      case 'note':
        parts.push(
          `<aside class="note"><strong>${escapeHtml(block.title)}</strong>` +
            `<span>${escapeHtml(block.text)}</span></aside>`,
        );
        break;
      case 'image':
        if (block.file === 'camera-controls.png') {
          const w = Number(block.width) || 260;
          parts.push(
            `<p class="img"><img src="${CAMERA_CONTROLS_DATA_URI}" alt="Contrôles caméra" width="${w}"></p>`,
          );
        }
        break;
      default:
        break;
    }
  }
  return parts.join('\n');
}

function defaultScriptTemplate() {
  return {
    documentTitle: DEFAULT_DOCUMENT_TITLE,
    introNotes: Array.isArray(SCRIPT_INTRO_NOTES) ? SCRIPT_INTRO_NOTES.slice() : [],
    sections: Array.isArray(SCRIPT_SECTIONS) ? SCRIPT_SECTIONS.slice() : [],
  };
}

function normalizeIntroNotes(raw) {
  if (raw == null) return null;
  let lines;
  if (typeof raw === 'string') {
    lines = raw.split(/\r?\n/);
  } else if (Array.isArray(raw)) {
    lines = raw;
  } else {
    return null;
  }
  const out = [];
  for (const line of lines) {
    const t = String(line ?? '').trim();
    if (!t) continue;
    out.push(t.slice(0, 400));
    if (out.length >= 40) break;
  }
  return out;
}

function normalizeBlock(block) {
  if (!block || typeof block !== 'object') return null;
  const kind = String(block.kind || '').trim();
  if (!ALLOWED_BLOCK_KINDS.has(kind)) return null;
  if (kind === 'note') {
    const title = String(block.title || '').trim().slice(0, 120);
    const text = String(block.text || '').trim().slice(0, 800);
    if (!title && !text) return null;
    return { kind, title, text };
  }
  if (kind === 'image') {
    const file = String(block.file || '').trim().slice(0, 80);
    if (file !== 'camera-controls.png') return null;
    const width = Number(block.width);
    return {
      kind,
      file,
      width: Number.isFinite(width) && width > 0 ? Math.min(Math.round(width), 800) : 260,
    };
  }
  const text = String(block.text || '').trim().slice(0, 800);
  if (!text) return null;
  if (kind === 'item') {
    return { kind, text, level: Number(block.level) === 1 ? 1 : 0 };
  }
  return { kind, text };
}

function normalizeSections(raw) {
  if (raw == null) return null;
  if (!Array.isArray(raw)) return null;
  const out = [];
  for (const section of raw) {
    if (!section || typeof section !== 'object') continue;
    const id = String(section.id || '')
      .trim()
      .toLowerCase()
      .replace(/[^a-z0-9_-]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 60);
    if (!id) continue;
    const title = String(section.title || '').trim().slice(0, 120);
    const menu = String(section.menu || title || id).trim().slice(0, 80);
    if (!title || !menu) continue;
    const menuLabelRaw = String(section.menuLabel || '').trim().slice(0, 120);
    const blocks = [];
    for (const block of Array.isArray(section.blocks) ? section.blocks : []) {
      const normalized = normalizeBlock(block);
      if (normalized) blocks.push(normalized);
      if (blocks.length >= 200) break;
    }
    const row = { id, menu, title, blocks };
    if (menuLabelRaw) row.menuLabel = menuLabelRaw;
    out.push(row);
    if (out.length >= 20) break;
  }
  return out;
}

/**
 * Fusionne la surcharge Firestore avec le modèle intégré (zip back).
 * - documentTitle : string non vide → remplace le H1
 * - introNotes présent (array/string) → remplace les consignes d’intro
 * - globalNotes : toujours ajoutées après les intro
 * - overrideSections === true → remplace SCRIPT_SECTIONS par `sections`
 */
function resolveScriptTemplate(override) {
  const base = defaultScriptTemplate();
  if (!override || typeof override !== 'object') return base;

  const title = String(override.documentTitle || '').trim();
  if (title) base.documentTitle = title.slice(0, 120);

  if (Object.prototype.hasOwnProperty.call(override, 'introNotes')) {
    const notes = normalizeIntroNotes(override.introNotes);
    if (notes) base.introNotes = notes;
  }

  const globalNotes = normalizeIntroNotes(override.globalNotes);
  if (globalNotes && globalNotes.length) {
    base.introNotes = base.introNotes.concat(globalNotes).slice(0, 40);
  }

  if (override.overrideSections === true) {
    const sections = normalizeSections(override.sections);
    base.sections = sections || [];
  }

  return base;
}

function buildWeatherTableHtml(weather) {
  const tempC = weather && Number.isFinite(weather.tempC) ? weather.tempC : null;
  const precip =
    weather && Number.isFinite(weather.precipitationProbability)
      ? weather.precipitationProbability
      : null;
  const windSpeed =
    weather && Number.isFinite(weather.windSpeed) ? weather.windSpeed : null;
  const windDir = String((weather && weather.windDirection) || '').trim();
  const humidity =
    weather && Number.isFinite(weather.humidity) ? weather.humidity : null;

  if (tempC == null && precip == null && windSpeed == null && humidity == null) {
    return '<p class="muted">Météo indisponible</p>';
  }

  const windLabel =
    windSpeed == null
      ? '—'
      : `${windSpeed} km/h${windDir ? ` ${windDir}` : ''}`;
  const rows = [
    ['Température', tempC == null ? '—' : `${tempC}° C`],
    ['Précipitations', precip == null ? '—' : `${precip}%`],
    ['Vent', windLabel],
    ['Humidité', humidity == null ? '—' : `${humidity}%`],
  ];
  return `<table class="wx-table">${rows
    .map(
      ([label, value], i) =>
        `<tr class="${i === 0 ? 'first' : ''}"><td>${escapeHtml(label)}</td><td>${escapeHtml(value)}</td></tr>`,
    )
    .join('')}</table>`;
}

function buildScriptHtml({
  event,
  kickoff,
  weather,
  assignments,
  template,
}) {
  const resolved = resolveScriptTemplate(template);
  const home = String((event && event.homeTeam) || '').trim() || 'Domicile';
  const away = String((event && event.awayTeam) || '').trim() || 'Extérieur';
  const title = scriptTitle(event);
  const when = formatKickoffFr(kickoff);
  const venue = String((event && event.venue) || '').trim();
  const city = String((event && event.city) || '').trim();
  const competition = String((event && event.competition) || '').trim();
  const round = String((event && event.round) || '').trim();
  const extra = String((event && event.extraInfo) || '').trim();
  const scriptExtraNotes = String((event && event.scriptExtraNotes) || '').trim();
  const routeUrl = mapsRouteUrl(event);
  const documentTitle =
    String(resolved.documentTitle || '').trim() || DEFAULT_DOCUMENT_TITLE;
  const introNotes = Array.isArray(resolved.introNotes) ? resolved.introNotes : [];
  const sections = Array.isArray(resolved.sections) ? resolved.sections : [];

  const wxMode = weather && weather.mode ? weather.mode : 'none';
  const wxLabel = weatherLabelFr(wxMode);
  const tempC = weather && Number.isFinite(weather.tempC) ? weather.tempC : null;
  const clubLine = clubWeatherLine(wxMode, tempC);
  let weatherLine = 'Météo non disponible pour le moment.';
  if (wxLabel) {
    weatherLine = tempC == null ? wxLabel : `${wxLabel} · ${tempC}°C`;
    if (clubLine) weatherLine = `${weatherLine} — ${clubLine}`;
  } else if (tempC != null) {
    weatherLine = `${tempC}°C`;
    if (clubLine) weatherLine = `${weatherLine} — ${clubLine}`;
  }

  const rows = (Array.isArray(assignments) ? assignments : [])
    .filter((a) => a && String(a.postName || '').trim())
    .sort((a, b) => {
      const byPost = String(a.postName).localeCompare(String(b.postName), 'fr');
      if (byPost) return byPost;
      return (Number(a.slotIndex) || 0) - (Number(b.slotIndex) || 0);
    });

  const assignmentLines = rows.map((a) => {
    const post = String(a.postName || '').trim();
    const who = String(a.displayName || '').trim() || 'À pourvoir';
    const slot = Number(a.slotIndex) > 0 ? ` (${Number(a.slotIndex) + 1})` : '';
    return `${post}${slot} — ${who}`;
  });

  const assignmentHtml = rows.length
    ? `<table class="team-table">${rows
        .map((a) => {
          const post = escapeHtml(String(a.postName || '').trim());
          const whoRaw = String(a.displayName || '').trim();
          const who = escapeHtml(whoRaw || 'À pourvoir');
          const open = whoRaw ? '' : ' class="open"';
          const slot = Number(a.slotIndex) > 0 ? ` ${Number(a.slotIndex) + 1}` : '';
          return `<tr><td>${post}${slot}</td><td${open}>${who}</td></tr>`;
        })
        .join('')}</table>`
    : '<p class="muted">Aucune affectation enregistrée pour l’instant.</p>';

  const roundLabel = round
    ? /^\d+$/.test(round)
      ? `${round}${round === '1' ? 'ère' : 'ème'} journée`
      : round
    : '';
  const matchHeadline = [`${home} - ${away}`, roundLabel, competition]
    .filter(Boolean)
    .join(' ');

  const arrivalHtml =
    kickoff instanceof Date && !Number.isNaN(kickoff.getTime())
      ? hourLabel(new Date(kickoff.getTime() - ARRIVAL_BEFORE_KICKOFF_MS))
      : 'À confirmer';

  const introLines = introNotes.slice();
  if (scriptExtraNotes) {
    for (const line of scriptExtraNotes.split(/\r?\n/)) {
      const t = line.trim();
      if (t) introLines.push(t.slice(0, 400));
    }
  }
  const introNotesHtml = introLines
    .map((line) => `<p class="intro-note">${escapeHtml(line)}</p>`)
    .join('');

  const menuHtml = sections
    .map((section) => {
      const label = section.menuLabel
        ? escapeHtml(section.menuLabel)
        : `je suis ${escapeHtml(section.menu)}`;
      const cls = section.menuLabel ? 'menu-link accent' : 'menu-link';
      return `<a class="${cls}" href="#${escapeHtml(section.id)}">${label}</a>`;
    })
    .join('');

  const sectionsHtml = sections
    .map(
      (section) =>
        `<section class="card role" id="${escapeHtml(section.id)}">` +
        `<p class="back"><a href="#menu">Retour au menu</a></p>` +
        `<h2 class="role-title">${escapeHtml(section.title)}</h2>` +
        renderBlocksHtml(section.blocks) +
        `</section>`,
    )
    .join('\n');

  const placeLines = [venue || 'À confirmer', [city].filter(Boolean).join(' ')].filter(
    Boolean,
  );

  const html = `<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${escapeHtml(title)}</title>
  <style>
    :root { color-scheme: light; }
    body { margin: 0; font-family: Helvetica, Arial, sans-serif; background: #f3f4f6; color: #1a1a1a; }
    main { max-width: 760px; margin: 0 auto; padding: 20px 16px 48px; }
    .card { background: #fff; border: 1px solid #d1d5db; border-radius: 8px; padding: 16px; margin-bottom: 14px; }
    h1 { margin: 0 0 12px; font-size: 24px; color: #b91c1c; }
    h2 { margin: 0 0 10px; font-size: 16px; color: #111827; }
    .role-title { font-size: 22px; color: #b91c1c; margin: 4px 0 12px; }
    .info-box { background: #dbeafe; color: #1d4ed8; border-radius: 8px; padding: 12px; }
    .info-box strong { display: block; margin-bottom: 6px; }
    .place-box { background: #86efac; border-radius: 8px; padding: 12px; margin-top: 12px; }
    .place-box a { color: #1d4ed8; }
    .wx-table { width: 100%; border-collapse: collapse; margin-top: 10px; }
    .wx-table td { border: 1px solid #d1d5db; background: #fde047; padding: 8px; text-align: center; width: 50%; font-size: 13px; }
    .wx-table tr.first td { font-weight: 700; }
    .club-wx { margin: 10px 0 0; font-weight: 700; }
    .team-table { width: 100%; border-collapse: collapse; }
    .team-table td { padding: 8px 4px; border-bottom: 1px solid #d1d5db; font-size: 14px; width: 50%; }
    .team-table td.open { color: #b91c1c; font-weight: 700; }
    .row { display: flex; justify-content: space-between; gap: 12px; margin: 6px 0; font-size: 14px; }
    .row strong { font-weight: 700; }
    .intro-note { color: #b91c1c; font-weight: 700; margin: 10px 0 0; }
    .extra { white-space: pre-wrap; line-height: 1.45; background: #fef3c7; padding: 12px; border-radius: 8px; }
    .muted { color: #6b7280; }
    .menu { text-align: center; }
    .menu-link { display: block; margin: 10px 0; font-size: 16px; font-weight: 700; color: #1d4ed8; text-decoration: underline; }
    .menu-link.accent { color: #b91c1c; }
    .back { margin: 0 0 8px; font-size: 12px; }
    .back a { color: #1d4ed8; }
    .block-h { margin: 14px 0 6px; font-size: 15px; color: #1d4ed8; }
    .item, .text { margin: 4px 0; font-size: 14px; line-height: 1.4; }
    .item.level-1 { padding-left: 18px; }
    .time { margin: 10px 0 4px; font-size: 15px; font-weight: 700; color: #b91c1c; }
    .note { display: block; background: #fef3c7; border-radius: 8px; padding: 10px 12px; margin: 10px 0; }
    .note strong { display: block; margin-bottom: 4px; }
    .img { margin: 10px 0; }
    .img img { max-width: 100%; height: auto; }
    .meta { color: #4b5563; font-size: 14px; margin: 4px 0 0; }
  </style>
</head>
<body>
  <main>
    <section class="card">
      <h1>${escapeHtml(documentTitle)}</h1>
      <div class="info-box">
        <strong>Informations</strong>
        <div>${escapeHtml(matchHeadline)}</div>
        <div class="meta">${escapeHtml(when)}</div>
      </div>
      <div class="place-box">
        <strong>Lieu</strong>
        <div>Terrain</div>
        ${placeLines.map((line) => `<div>${escapeHtml(line)}</div>`).join('')}
        ${
          routeUrl
            ? `<div class="meta"><a href="${escapeHtml(routeUrl)}">Itinéraire Google Maps (depuis votre position)</a></div>`
            : ''
        }
      </div>
      <h2 style="margin-top:16px">Météo</h2>
      ${buildWeatherTableHtml(weather)}
      ${clubLine ? `<p class="club-wx">${escapeHtml(weatherLine)}</p>` : ''}
    </section>

    <section class="card">
      <h2>Équipe présente</h2>
      ${assignmentHtml}
      <h2 style="margin-top:18px">Horaires</h2>
      <div class="row"><span>Arrivée ${escapeHtml(venue || 'au stade')}</span><strong>${escapeHtml(arrivalHtml)}</strong></div>
      ${
        extra
          ? `<h2 style="margin-top:16px">Informations supplémentaires</h2><div class="extra">${escapeHtml(extra)}</div>`
          : ''
      }
      ${introNotesHtml}
    </section>

    <section class="card menu" id="menu">
      <h2>MENU DE NAVIGATION</h2>
      ${menuHtml}
    </section>

    ${sectionsHtml}
  </main>
</body>
</html>`;

  return {
    html,
    title,
    weatherLine,
    assignmentLines,
    fingerprint: buildScriptFingerprint({
      title,
      weatherLine,
      assignmentLines,
      concernedIds: collectConcernedUserIds(rows),
      contentKey: templateContentKey(resolved, scriptExtraNotes),
    }),
  };
}

/** Open-Meteo `timezone: Europe/Paris` → "YYYY-MM-DDTHH:mm" sans offset. */
const OPEN_METEO_TZ = 'Europe/Paris';

/** Horloge murale YYYY-MM-DDTHH:mm dans un fuseau (indépendant du TZ process). */
function wallClockInTimeZone(date, timeZone) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(date);
  const get = (type) => {
    const hit = parts.find((p) => p.type === type);
    return hit ? hit.value : '00';
  };
  return `${get('year')}-${get('month')}-${get('day')}T${get('hour')}:${get('minute')}`;
}

/** Minutes depuis epoch fictive pour comparer des horloges murales ISO. */
function wallClockMinutes(raw) {
  const m = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})/.exec(String(raw || '').trim());
  if (!m) return null;
  return Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]) / 60000;
}

/**
 * Open-Meteo renvoie des heures locales sans offset. `new Date('2026-09-12T18:00')`
 * dépend du TZ du runtime (UTC sur Cloud Functions / CI) → mauvaise heure.
 * On compare en horloge murale Europe/Paris, alignée sur le fetch.
 */
function pickHourlyReading(wxJson, kickoff, timeZone = OPEN_METEO_TZ) {
  const hourly = wxJson && wxJson.hourly;
  const times = hourly && hourly.time;
  if (!Array.isArray(times) || !times.length) return null;

  const codes = hourly.weather_code;
  const temps = hourly.temperature_2m;
  const precip = hourly.precipitation_probability;
  const humidity = hourly.relative_humidity_2m;
  const windSpeed = hourly.wind_speed_10m;
  const windDir = hourly.wind_direction_10m;

  const targetMin = wallClockMinutes(wallClockInTimeZone(kickoff, timeZone));
  let bestIdx = 0;
  let bestDiff = Number.POSITIVE_INFINITY;
  for (let i = 0; i < times.length; i += 1) {
    const raw = times[i] != null ? String(times[i]) : '';
    if (!raw) continue;
    let tMin = wallClockMinutes(raw);
    if (tMin == null) {
      // Déjà Z / offset explicite → instant réel.
      const t = new Date(raw);
      if (Number.isNaN(t.getTime()) || targetMin == null) continue;
      tMin = wallClockMinutes(wallClockInTimeZone(t, timeZone));
    }
    if (tMin == null || targetMin == null) continue;
    const diff = Math.abs(tMin - targetMin);
    if (diff < bestDiff) {
      bestDiff = diff;
      bestIdx = i;
    }
  }

  const out = { code: null, tempC: null };
  if (Array.isArray(codes) && codes[bestIdx] != null) {
    const code = Number(codes[bestIdx]);
    if (Number.isFinite(code)) out.code = code;
  }
  if (Array.isArray(temps) && temps[bestIdx] != null) {
    const nTemp = Number(temps[bestIdx]);
    if (Number.isFinite(nTemp)) out.tempC = Math.round(nTemp);
  }
  if (Array.isArray(precip) && precip[bestIdx] != null) {
    const n = Number(precip[bestIdx]);
    if (Number.isFinite(n)) out.precipitationProbability = Math.round(n);
  }
  if (Array.isArray(humidity) && humidity[bestIdx] != null) {
    const n = Number(humidity[bestIdx]);
    if (Number.isFinite(n)) out.humidity = Math.round(n);
  }
  if (Array.isArray(windSpeed) && windSpeed[bestIdx] != null) {
    const n = Number(windSpeed[bestIdx]);
    if (Number.isFinite(n)) out.windSpeed = Math.round(n);
  }
  if (Array.isArray(windDir) && windDir[bestIdx] != null) {
    out.windDirection = compassFromDegrees(windDir[bestIdx]);
  }
  if (out.code == null && out.tempC == null) return null;
  return out;
}

function isWithinForecastHorizon(kickoff, now = new Date()) {
  const startKick = new Date(kickoff.getFullYear(), kickoff.getMonth(), kickoff.getDate());
  const startNow = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const daysAhead = Math.round((startKick - startNow) / 86400000);
  return daysAhead >= 0 && daysAhead < 16;
}

module.exports = {
  SEDAN_LAT,
  SEDAN_LON,
  ARRIVAL_BEFORE_KICKOFF_MS,
  SCRIPT_TEMPLATE_CONFIG_DOC,
  DEFAULT_DOCUMENT_TITLE,
  SCRIPT_SECTIONS,
  SCRIPT_INTRO_NOTES,
  modeFromWmo,
  weatherLabelFr,
  clubWeatherLine,
  kickoffDate,
  dayKey,
  effectiveKickoff,
  isSedanSide,
  geocodeCandidates,
  collectConcernedUserIds,
  scriptDocId,
  scriptTitle,
  formatKickoffFr,
  escapeHtml,
  buildScriptFingerprint,
  buildScriptHtml,
  defaultScriptTemplate,
  resolveScriptTemplate,
  normalizeIntroNotes,
  normalizeSections,
  templateContentKey,
  pickHourlyReading,
  isWithinForecastHorizon,
  compassFromDegrees,
};
