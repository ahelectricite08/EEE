# Live Activity — iPhone et Android

La cible Widget Extension `DvcrLiveActivityExtension` est déjà dans `ios/Runner.xcodeproj`. Les vues sont dans `ios/DvcrLiveActivity/`.

## Étapes (Mac + Xcode), si la cible a disparu

1. Ouvre `ios/Runner.xcworkspace`.
2. Vérifie la cible **DvcrLiveActivityExtension** (pas besoin d’en recréer une).
3. **Signing & Capabilities** (Runner **et** l’extension) :
   - **App Groups** → `group.fr.dvcr.app.liveactivities`
4. Deployment Target de l’extension : **iOS 16.1**
5. **Runner** → Info.plist contient déjà `NSSupportsLiveActivities` et l’URL scheme `dvcr`.
6. Build sur **iPhone physique** (pas le simulateur).

## Android

Rebuild de l’app (pas besoin de Xcode). Pendant le direct, une notification
ongoing custom s’affiche (écusson | score | écusson, pastille LIVE, minute, dernier événement).

Elle est mise à jour :
- par l’app tant qu’elle tourne (chrono ~15 s) ;
- par un message FCM **data-only** (`dvcr_live`) quand le process est en arrière-plan ou tué.

### Limites (honnêtes)

- **Dynamic Island** : iPhone uniquement (14 Pro et suivants). Android n’a pas d’équivalent.
- **Live Activity iOS** : iOS 16.1+, iPhone physique. Le simulateur ne suffit pas.
- **Push ActivityKit app tuée** : le token est dans `live_activity_tokens` (uid si connecté, `g_…` si invité). STOP Direct envoie `event: end` + `dismissal-date` dans le passé : la carte et l’île partent sans rouvrir l’app. Le FCM `dvcr_live` (data-only) retire aussi la carte si le process se réveille.
- **Android** : pas d’API Live Updates (Android 16 / API 36) — le projet reste sur le compileSdk Flutter, sans bump. La minute ne défile pas toute seule une fois le process mort ; elle est recalculée à chaque FCM (but, phase, score) et toutes les ~15 s tant que l’app vit.
- Une seule carte. Elle se ferme quand l’admin arrête le direct (`live/current` supprimé).

## Test

1. Profil → **Score sur écran de verrouillage** : ON
2. Notifications autorisées (iPhone et Android 13+)
3. Compte connecté pour les mises à jour iOS app tuée
4. Lance un match live en admin
5. Verrouille le téléphone : carte sport (écussons, score, pastille LIVE, minute)
6. But / mi-temps / fin : la carte change sans rouvrir l’app
7. Arrêter le direct : la carte disparaît
