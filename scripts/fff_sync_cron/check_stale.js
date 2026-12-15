/**
 * Thin redirect — le vrai script vit dans functions/scripts/ pour résoudre
 * firebase-admin via node_modules. Conservé ici pour le déploiement VPS.
 */
const path = require('path');
const fs = require('fs');

const candidates = [
  path.join(__dirname, 'functions', 'scripts', 'check_fff_sync_stale.js'),
  path.join(__dirname, '..', '..', 'functions', 'scripts', 'check_fff_sync_stale.js'),
];
const target = candidates.find((p) => fs.existsSync(p));
if (!target) {
  console.error('check_fff_sync_stale.js introuvable');
  process.exit(1);
}
require(target);
