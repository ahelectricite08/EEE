# Admin Web — Deploy Hosting

**Date :** 2026-07-26  
**Commandes :** `flutter build web --release --pwa-strategy=none` → `firebase deploy --only hosting`  
**URL live :** https://drapeau-vert-app.web.app/

> **Important :** toujours builder avec `--pwa-strategy=none`. Le service worker
> Flutter PWA provoque souvent une boucle de reload/splash sur Firebase Hosting.
> `web/flutter_bootstrap.js` ne ré-enregistre pas de SW ; `web/index.html`
> désenregistre les SW existants au chargement.

## Indexes `friend_requests` (réf.)

- `fromUid` + `status` + `createdAt` → demandes **envoyées**
- `toUid` + `status` + `createdAt` → demandes **reçues**
- `status` + `toUid` + `createdAt` → ancien ordre de champs encore **Activé** (redondant possible) — ne pas supprimer sans GO user ; fusion à proposer plus tard
