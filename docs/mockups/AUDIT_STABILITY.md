# Audit stabilité — ouverture, lenteurs, régressions

Date : 2026-12-14. Projet `dvcr_appli` (Flutter 3.38.9 / Dart 3.10.8, version app `1.1.9+101`).
Pas de déploiement, pas de commit. Audit de code + `flutter analyze` + tests Shorts.
Aucun téléphone réel dans cet audit : ce qui suit n’est pas une garantie utilisateur.

## Verdict

**Pas de zéro bug.** Risque résiduel : **moyen**.

L’app **compile** (`flutter analyze` : 0 erreur, 154 infos/warnings — code mort, dépréciations, pas de blocage de build). Les Shorts **compilent** et `test/features/home/home_shorts_test.dart` est vert (6 tests).

Ce qui peut encore casser chez un supporter : réseau lent, Firestore, YouTube, WebView, Live Activity, un `minBuild` admin trop haut, un téléphone bas de gamme. Le code ne peut pas promettre le contraire.

## Bloquant (empêche d’utiliser l’app)

Corrigé dans cette passe, **pas encore prouvé sur téléphone** :

1. **Erreur async = fermeture sèche.** `PlatformDispatcher.onError` renvoyait `false`. Dans Dart, `false` veut dire « non gérée » : l’isolate peut mourir. Un `Future` oublié (stream live, auth, image) pouvait fermer l’app sans écran d’erreur. Le handler journalise et renvoie maintenant `true`. Les erreurs Flutter (`FlutterError.onError`) étaient déjà avalées : un bug d’UI peut donc laisser un trou visuel au lieu d’un crash rouge. C’est voulu pour les images, et ça masque aussi d’autres bugs.

2. **Splash infini si Firebase ne répond pas.** L’entrée (`_AppEntry`) attendait la fin du bootstrap puis lisait la session. Si `Firebase.initializeApp` échouait, la lecture Auth lançait `[core/no-app]` hors `try` : la phase restait « loading » (photo splash, jamais l’app). Si Firestore `app_version` ne répondait pas, même blocage. Maintenant : attente bootstrap plafonnée à 20 s, gate version à 8 s, échec Auth → mode invité, et si Firebase finit en retard la session est rattachée. Effet de bord rare : démarrage > 20 s → accueil invité quelques secondes, puis le compte revient si Firebase finit.

Encore bloquant **si la config admin le dit** (pas un bug de code) :

3. **Mise à jour forcée.** `app_config/app_version` avec `enabled` + `minBuildAndroid` / `minBuildIos` au-dessus du build installé (`101` aujourd’hui) affiche `ForceUpdateScreen` et coupe l’app. Un mauvais chiffre en admin = personne n’entre. Le store iOS par défaut est encore `id0000000000` : un écran « mettre à jour » iOS peut envoyer vers une fiche App Store fausse.

## Gênant (l’app s’ouvre, l’usage accroche)

À valider sur appareil. Pas réécrit ici : trop de risque de casser l’accueil pour un gain non mesuré.

4. **Accueil lourd.** Le hub live est filtré (plus de `setState` à chaque seconde de chrono). Il reste des `StreamBuilder` imbriqués (affiche, articles, adhésion, pronos, bannières). `MatchController` démarre ~400 ms après l’ouverture et notifie tout le catalogue. Sur un Android faible RAM (Impeller est **désactivé** dans le manifest, choix de stabilité), le premier scroll peut saccader. Les images accueil passent par `cacheWidth` : le décodage plein écran n’est pas le problème principal.

5. **Shorts.** Syntaxe réparée, tests de tri verts. Le lecteur est natif (`video_player`), deux flux max, dispose correct. La résolution du flux passe par `YoutubeExplode` **sur l’isolate UI** (`DvcrVideoSession.resolveYoutubeMuxed`). Ouvrir un Short peut figer l’UI une seconde, ou afficher l’échec (vignette) si YouTube change le manifest. Ce n’est pas une WebView. Le web ouvre YouTube à l’extérieur.

6. **WebViews** (pas au cold start) : repli article Wix, lecteur live `video_web_screen`, repli `native_video_screen`, PDF bénévole. Une page Wix lourde ou un embed YouTube peut ramer ou rester blanc **dans cet écran**, pas au lancement.

7. **Splash adhésion.** Après 2 s, si la campagne HelloAsso est ouverte, un overlay plein écran couvre l’accueil (invité et connecté). « Plus tard » existe. Un adhérent actif ne le voit pas, et tant que Firestore n’a pas répondu « pas adhérent » l’overlay reste caché (pas de blocage). À vérifier si la campagne est ON en prod.

8. **Connexion.** `signIn` n’a pas de timeout : mauvais réseau = bouton qui tourne jusqu’à l’échec Firebase. L’app derrière n’est pas bloquée. Invité : onglet Actus, les autres onglets sont des portes « crée un compte », pas un écran blanc.

9. **Tutoriel.** `isTutorialDone` a un timeout 8 s. Préférences lentes → le tutoriel peut se réafficher une fois pour un compte déjà onboardé.

## Mineur

10. **154 warnings analyze** : widgets non référencés (fiche match, cartes), `dead_code` dans `match_card.dart`, imports inutiles. N’empêche pas le build. Ne pas « nettoyer » en masse sans tests.

11. **FCM background** enregistré après `initializeApp`, donc après `runApp` (le bootstrap est lancé en parallèle). Un message reçu dans les premières secondes peut rater la Live Activity. Le handler est bien top-level (`firebaseMessagingBackgroundLiveSync`).

12. **`usesCleartextTraffic=true`** Android. Utile pour certains médias, pas un crash.

13. **Polices** : `GoogleFonts.config.allowRuntimeFetching = false` et dossier `google_fonts/` dans les assets. Une police oubliée = fallback, pas un refus d’ouverture.

14. **Listeners process** : `LiveStateService` garde 2 snapshots Firestore pour toute la vie du process (voulu, évite les lecteurs en double). L’abonnement accueil est annulé dans `dispose`. Erreur Firestore du hub : loguée, elle ne remonte plus comme erreur non gérée.

## Démarrage natif

- **Android `MainActivity`** : `AudioServiceActivity`, canal live score, profil RAM. Rien qui saute avant `super.configureFlutterEngine` de façon suspecte. Impeller off = moins de crashs GPU connus, parfois plus de jank.
- **iOS `AppDelegate`** : template Flutter 3.38 (`FlutterImplicitEngineDelegate` + `FlutterSceneDelegate` dans `Info.plist`). Les plugins sont enregistrés dans `didInitializeImplicitFlutterEngine`, au bon endroit pour cette version. À confirmer sur iPhone : ouverture, push, Live Activity / Dynamic Island. Pas modifié.

## Corrigé maintenant

| Fichier | Quoi |
|---|---|
| `lib/main.dart` | Erreur plateforme journalisée, isolate conservé |
| `lib/main_bootstrap.dart` | Plus de splash infini si Firebase / version / Auth échoue ou traîne |
| `lib/features/home/presentation/screens/home_screen.dart` | Erreur du flux live loguée |
| `lib/features/home/presentation/screens/home_shorts_viewer.dart` | `setState` évité si le lecteur est déjà détruit au passage en arrière-plan |
| `lib/services/youtube_stream_resolver.dart` | YouTube muxé + description hors thread UI (`Isolate.run`) |
| `lib/services/dvcr_video_session.dart` | Shorts / DVCR TV via le resolver isolé |
| `lib/screens/native_video_screen.dart` | Idem + filet WebView fallback |
| `lib/features/home/.../home_videos_page.dart` | Description YouTube hors UI |
| `login_screen` / `register_screen` | Timeout 20 s → « Réseau trop lent… » |
| `lib/widgets/webview_blank_guard.dart` | Après 12 s sans page : Réessayer / navigateur (live, Wix, fallback vidéo) |

**Non touché volontairement :** refactor accueil, Impeller (reste **off**), campagne adhésion (QA prod seulement).

## Lancement : rechargement complet ou cache ?

Deux cas.

- **Retour dans l’app** (elle était en arrière-plan, le process vit) : pas de splash, pas de nouveau `Firebase.initializeApp`, onglets déjà montés gardés (`LazyTabStack`). On rafraîchit le live, la présence, la météo. Ce n’est pas un rechargement.
- **Process tué** (swipe, Android qui manque de RAM, nuit) : Flutter repart de zéro. C’est un vrai cold start. Firestore **persiste** (`persistenceEnabled: true` dans `main.dart`, avant les listeners). Les `snapshots()` renvoient d’abord le disque, puis uniquement les documents modifiés. On ne vide plus l’accueil pour retélécharger la saison à chaque ouverture d’onglet.

| Donnée | Au cold start |
|---|---|
| Matchs accueil / calendrier | Disque (`warmDiskCache`) puis listeners bornés (24 à venir, 20 ou 36 résultats). Pas de nouvelle requête si un snapshot a moins de 15 min. Pull-to-refresh force. |
| Forme / classement fiche | Cache Firestore local 20 min. Serveur seulement si le cache est vide. |
| Actus | `snapshots` limités (20 / page), persistance. |
| Vidéos | Catalogue disque 12 h, puis delta `created_at` (50), pas les 150 à chaque fois. |
| Pronos classement | Un listener sur `prono_leaderboard` **à l’ouverture de l’onglet**, pas au boot. Diffs ensuite. Le rang exige toute la collection. |
| Direct `live/current` | Temps réel, inchangé. |

## Téléphones anciens

- Android min **API 24** (Flutter 3.38). iOS app **15.0 / 15.6**. Extension Live Activity **16.6** (l’app s’ouvre sans elle sur un iPhone plus vieux ; l’île non).
- Impeller **désactivé** (GPU anciens).
- Cache images plafonné (12 Mo si petit téléphone, 32 Mo max). Décodage borné (`cacheWidth`, 720 px si low RAM).
- Jusqu’au probe RAM, on se comporte comme un petit téléphone : pas de second JPEG sur le splash (le splash natif a déjà la photo).
- Pression mémoire : cache images vidé ; sur petit téléphone le lecteur vidéo est libéré.
- YouTube / WebView : pas au boot. Shorts : 2 lecteurs max, 1 seul si low RAM.

Ça ne garantit pas un iPhone 6s ni un Android de 2016. Ça évite de tout recharger et de gonfler la RAM sur SE / XR / entrée de gamme récents.

## À faire sur un téléphone avant les utilisateurs

Build **release** (le debug ment sur les saccades). Idéalement un Android milieu de gamme et un iPhone.

- [ ] Avion coupé au lancement : l’app quitte le splash en moins de ~25 s (invité ou cache), elle ne reste pas sur la photo.
- [ ] Réseau normal, compte déjà connecté : accueil (pas le tutoriel, sauf première fois). Tuer l’app, rouvrir.
- [ ] Invité : Actus lisibles, porte sur Accueil / TV / Calendrier / Tribune / Pronos, inscription, retour au compte.
- [ ] Scroll accueil 10 s. Ouvrir la feuille du jour, une actu, le calendrier, Pronos.
- [ ] DVCR TV : ouvrir un Short, swiper 3 fois, fermer. Le son podcast/vidéo doit se taire. Pas de freeze long.
- [ ] Mettre l’app en arrière-plan sur un Short, revenir.
- [ ] Admin : `app_config/app_version` — `minBuild` ≤ `101`, ou `enabled` false. Sinon tout le monde est bloqué.
- [ ] Si campagne adhésion ON : l’overlay se ferme avec « Plus tard » et ne revient pas dans la même session.
- [ ] iPhone : ouverture + une notification. Android : ouverture + notification. Live Activity seulement s’il y a un match vivant.

## Ce que cet audit ne couvre pas

Crashs natifs (plugins `audio_service`, `flutter_webrtc`, `live_activities`), règles Firestore qui refusent une lecture en prod, perfs mesurées (DevTools), et tout le parcours admin web. Les warnings analyze ne sont pas des bugs utilisateurs tant qu’ils ne sont pas des `error`.
