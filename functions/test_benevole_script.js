const assert = require('assert');
const {
  modeFromWmo,
  weatherLabelFr,
  clubWeatherLine,
  collectConcernedUserIds,
  scriptDocId,
  scriptTitle,
  buildScriptHtml,
  buildScriptFingerprint,
  resolveScriptTemplate,
  geocodeCandidates,
  pickHourlyReading,
  isWithinForecastHorizon,
} = require('./lib/benevole_script');

assert.strictEqual(modeFromWmo(0), 'clear');
assert.strictEqual(modeFromWmo(61), 'rain');
assert.strictEqual(modeFromWmo(95), 'storm');
assert.strictEqual(weatherLabelFr('rain'), 'Pluie');
assert.strictEqual(clubWeatherLine('rain', 14), 'Sors le K-way');

assert.strictEqual(scriptDocId('abc'), 'script_abc');
assert.strictEqual(
  scriptTitle({ homeTeam: 'CSSA', awayTeam: 'Lens' }),
  'Script · CSSA – Lens',
);

const concerned = collectConcernedUserIds([
  { userId: 'u1', postName: 'Cadrage' },
  { userId: '', postName: 'Vide' },
  { userId: 'u1', postName: 'Cadrage' },
  { userId: 'u2', postName: 'Réalisation' },
]);
assert.deepStrictEqual(concerned, ['u1', 'u2']);

const geo = geocodeCandidates({
  city: 'Sedan',
  venue: 'Louis Dugauguez',
  homeTeam: 'CSSA',
});
assert.ok(geo.includes('Sedan'));
assert.ok(geo.includes('Louis Dugauguez'));

const kickoff = new Date('2026-09-12T18:00:00+02:00');
assert.strictEqual(isWithinForecastHorizon(kickoff, new Date('2026-09-01T12:00:00Z')), true);
assert.strictEqual(isWithinForecastHorizon(kickoff, new Date('2026-08-01T12:00:00Z')), false);

const hourly = pickHourlyReading(
  {
    hourly: {
      time: ['2026-09-12T17:00', '2026-09-12T18:00', '2026-09-12T19:00'],
      weather_code: [3, 61, 3],
      temperature_2m: [16.2, 14.6, 13.1],
    },
  },
  kickoff,
);
assert.strictEqual(hourly.code, 61);
assert.strictEqual(hourly.tempC, 15);

const built = buildScriptHtml({
  event: {
    homeTeam: 'CSSA',
    awayTeam: 'Troyes',
    city: 'Sedan',
    venue: 'Louis Dugauguez',
    extraInfo: 'RDV parking 16h',
  },
  kickoff,
  weather: {
    mode: 'rain',
    tempC: 14,
    precipitationProbability: 80,
    humidity: 88,
    windSpeed: 22,
    windDirection: 'ouest',
  },
  assignments: [
    { postName: 'Cadrage', slotIndex: 0, userId: 'u1', displayName: 'Alex' },
    { postName: 'Réalisation', slotIndex: 0, userId: 'u2', displayName: 'Léa' },
  ],
});
assert.ok(built.html.includes('CSSA'));
assert.ok(built.html.includes('Script - Jour de Match DVCR'));
assert.ok(built.html.includes('Température'));
assert.ok(built.html.includes('14° C'));
assert.ok(built.html.includes('Alex'));
assert.ok(built.html.includes('RDV parking 16h'));
assert.ok(built.html.includes('MENU DE NAVIGATION'));
assert.ok(built.html.includes('RÉALISATEUR'));
assert.ok(built.html.includes('ANNEXE : DÉROULÉ DU LIVE'));
assert.ok(built.html.includes('Sors le K-way'));
assert.ok(built.title.startsWith('Script ·'));
assert.ok(built.fingerprint.includes('u1'));

const custom = buildScriptHtml({
  event: {
    homeTeam: 'CSSA',
    awayTeam: 'Troyes',
    city: 'Sedan',
    venue: 'Louis Dugauguez',
    scriptExtraNotes: 'Note match only',
  },
  kickoff,
  weather: { mode: 'clear', tempC: 22 },
  assignments: [],
  template: {
    documentTitle: 'Script custom DVCR',
    introNotes: ['Consigne custom A'],
    globalNotes: ['Note globale B'],
    overrideSections: true,
    sections: [
      {
        id: 'cadreur',
        menu: 'CADRAGE',
        title: 'CADRAGE TEST',
        blocks: [{ kind: 'item', text: 'CHECK CUSTOM', level: 0 }],
      },
    ],
  },
});
assert.ok(custom.html.includes('Script custom DVCR'));
assert.ok(custom.html.includes('Consigne custom A'));
assert.ok(custom.html.includes('Note globale B'));
assert.ok(custom.html.includes('Note match only'));
assert.ok(custom.html.includes('CADRAGE TEST'));
assert.ok(custom.html.includes('CHECK CUSTOM'));
assert.ok(!custom.html.includes('RÉALISATEUR'));

const resolved = resolveScriptTemplate({
  documentTitle: 'Titre',
  introNotes: ['A'],
  globalNotes: ['B'],
});
assert.strictEqual(resolved.documentTitle, 'Titre');
assert.deepStrictEqual(resolved.introNotes.slice(0, 2), ['A', 'B']);
assert.ok(resolved.sections.length >= 1);

const hourlyRich = pickHourlyReading(
  {
    hourly: {
      time: ['2026-09-12T17:00', '2026-09-12T18:00'],
      weather_code: [3, 61],
      temperature_2m: [16, 14],
      precipitation_probability: [10, 70],
      relative_humidity_2m: [60, 85],
      wind_speed_10m: [12, 20],
      wind_direction_10m: [270, 280],
    },
  },
  kickoff,
);
assert.strictEqual(hourlyRich.tempC, 14);
assert.strictEqual(hourlyRich.precipitationProbability, 70);
assert.ok(hourlyRich.windDirection);

const contentKey = built.fingerprint.split('|').pop();
assert.ok(contentKey && contentKey.length >= 8);
const same = buildScriptFingerprint({
  title: built.title,
  weatherLine: built.weatherLine,
  assignmentLines: built.assignmentLines,
  concernedIds: ['u2', 'u1'],
  contentKey,
});
assert.strictEqual(same, built.fingerprint);

console.log('test_benevole_script: OK');
