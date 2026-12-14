'use strict';

/**
 * Run: node test_live_activity_content_state.js
 */

const assert = require('assert');
const {
  buildLiveActivityContentState,
  resolveLivePhase,
} = require('./lib/live_activity_apns');

assert.strictEqual(
  resolveLivePhase({ lastEvent: 'halftime' }, { lastEvent: 'goal' }),
  'halftime',
  'un fait de jeu ne doit pas écraser la mi-temps du document',
);

const ht = buildLiveActivityContentState(
  {
    team1: 'CSSA',
    team2: 'Extérieur',
    scoreHome: 1,
    scoreAway: 0,
    lastEvent: 'halftime',
    minute: 45,
    chronoRunning: false,
    chronoBaseSeconds: 45 * 60,
  },
  { lastEvent: 'goal', lastEventLine: '⚽ Dupont' },
);
assert.strictEqual(ht.isHalftime, true);
assert.strictEqual(ht.isFulltime, false);
assert.strictEqual(ht.matchMinute, 'MI-TEMPS');
assert.strictEqual(ht.teamAScore, 1);
assert.strictEqual(ht.teamBScore, 0);
assert.strictEqual(ht.lastEventLine, '⚽ Dupont');

const playing = buildLiveActivityContentState(
  {
    team1: 'CSSA',
    team2: 'Extérieur',
    scoreHome: 0,
    scoreAway: 0,
    lastEvent: '',
    minute: 0,
    chronoRunning: false,
    chronoBaseSeconds: 0,
    chronoStartedAtMs: 0,
  },
  { lastEvent: 'goal' },
);
assert.strictEqual(playing.isHalftime, false);
assert.strictEqual(playing.isFulltime, false);
assert.strictEqual(playing.matchMinute, 'LIVE');

const ended = buildLiveActivityContentState({
  team1: 'CSSA',
  team2: 'Extérieur',
  scoreHome: 2,
  scoreAway: 1,
  lastEvent: 'fulltime',
  chronoRunning: false,
});
assert.strictEqual(ended.isFulltime, true);
assert.strictEqual(ended.matchMinute, 'FIN');
assert.strictEqual(ended.teamAScore, 2);
assert.strictEqual(ended.teamBScore, 1);

console.log('test_live_activity_content_state.js ok');
