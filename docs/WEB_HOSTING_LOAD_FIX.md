# Fix chargement admin web (boucle / splash)

**Symptôme :** https://drapeau-vert-app.web.app/ reste sur le splash ou « tourne en boucle ».

## Cause principale

Le service worker PWA généré par Flutter (`flutter_service_worker.js`) entre
souvent en conflit avec le cache Firebase Hosting après un deploy → reload
infini / splash HTML jamais retiré.

Causes secondaires durcies dans le code :

- splash HTML (`removeSplashFromWeb`) non retiré si le 1er frame échoue
- `AdminWebScreen` bloqué sur `_checking` si `currentUser` / Firestore pend

## Contournement immédiat (utilisateurs)

1. Fenêtre privée / navigation privée, **ou**
2. Chrome → cadenas / infos site → **Effacer les données** pour
   `drapeau-vert-app.web.app` (cookies + cache + service workers), puis recharger.

## Rebuild + deploy

```bash
flutter build web --release --pwa-strategy=none
firebase deploy --only hosting
```

Projet Firebase : `drapeau-vert-app` (voir `.firebaserc`).
