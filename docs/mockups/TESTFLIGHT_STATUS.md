# TestFlight 1.1.9+101 — bloqué (14 déc. 2026, nuit)

Build **signé OK**. Envoi TestFlight **refusé par Apple**. Rien à corriger dans le code.

## Ce qui est déjà en ligne

- Commit `e7670f6` sur `main` : *Ship 1.1.9+101 to TestFlight: home shelves, Live Activity end, season calendar, match fiche.*
- Push GitHub OK : https://github.com/ahelectricite08/EEE/commit/e7670f6
- Workflow : https://github.com/ahelectricite08/EEE/actions/runs/49206079770
- Étapes vertes : Flutter, CocoaPods, certificat, profils, `flutter build ipa`.
- Étape rouge : **Upload to TestFlight** (`xcrun altool`), ~28 min.

## Erreur exacte

`FORBIDDEN.REQUIRED_AGREEMENTS_MISSING_OR_EXPIRED` (HTTP 403)

> A required agreement is missing or has expired.  
> This request requires an in-effect agreement that has not been signed or has expired.

Apple ne laisse pas résoudre l’app `fr.dvcr.app` tant que le contrat n’est pas en vigueur. Le certificat et la clé API répondent ; ce n’est pas un secret manquant, ni une 2FA, ni un échec de signature.

## Prochaine étape (toi, Account Holder)

1. Ouvre https://appstoreconnect.apple.com/business (ou Accords, taxation et banque).
2. Connecte-toi avec le **Account Holder** du compte Apple Developer DVCR.
3. Accepte / renouvelle le contrat manquant ou expiré (souvent le Paid Applications Agreement, à refaire en fin d’année).
4. Attends quelques minutes que le statut passe à « Actif ».
5. Relance le même workflow, sans nouveau commit :

```bash
gh workflow run "iOS TestFlight Deploy" --ref main
```

Ou : GitHub → Actions → **iOS TestFlight Deploy** → Run workflow → branche `main`.

Relancer **avant** d’avoir signé refera le même 403. L’IPA n’est pas conservé sur le runner : il faut tout le job, pas seulement l’upload.

## Fonctions (déjà déployées, prod `drapeau-vert-app`)

- `notifyGoal` — fin de Live Activity (dismissal immédiat, phase mi-temps / fin).
- `notifyEmission` — ne pousse plus quand un sondage écrit `live/emission`.
- `notifyCalendarEventStarts` — notif à `startsAt` des `calendar_events` publiés (fenêtre 20 min, une seule fois).
- Index Firestore `calendar_events` (`published` + `startsAt`) déjà présent.

Console : https://console.firebase.google.com/project/drapeau-vert-app/overview
