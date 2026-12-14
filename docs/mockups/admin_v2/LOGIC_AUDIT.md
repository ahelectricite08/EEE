# Admin — audit logique (plan, pas de refonte)

Date : 2026-12-14. Projet `dvcr_appli`, Firebase `drapeau-vert-app`.
UI métiers déjà en place (web + téléphone). Ce document ne change aucun écran déployé.

Navigation réelle : `AdminJobs` (Matchs, Direct, Contenu, Communauté, Adhérents, Réglages).
L’ancienne nav « Prépa / Live / Après-match » (`lib/screens/admin/workflows/`) n’est plus affichée. Code mort.

Le portail web (`admin_web_screen.dart`) ne fait que la porte d’entrée (connexion + rôle). Ensuite c’est le même `AdminShell` que sur le téléphone.

---

## Ce qui est en double / inutile

- **Trois formulaires** écrivent la même file `notifications_queue` : Réglages → Notifications, Bénévoles, Adhérents. Le moteur Cloud (`sendManualNotification`) est déjà unique.
- **Rappel match** ne passe pas par cette file. Il appelle `sendMatchReminderManual` et journalise dans `match_notifs_sent`. L’historique est donc coupé en deux.
- **Sélecteur Alertes / Live / Actus** dans la push manuelle : pour « tout le monde », l’envoi part toujours sur le topic club `dvcr_notifications`. Le choix affiché ne change pas qui reçoit.
- **Filtre iPhone / Android** sur « tout le monde » : FCM n’isole pas un topic par OS. Le filtre ne fait rien dans ce cas. Le compteur « 1 envoyé » = 1 appel FCM, pas le nombre de téléphones.
- **Menu match « Rappel notification »** : ouvre l’écran rappel, sans préremplir le match.
- **Quiz dans Direct** : un encart qui dit seulement « va dans Reward ». Reward est déjà sous Communauté → Quiz.
- **Deux boutons synchro FFF** : Matchs (depuis le téléphone, contourne le blocage FFF) et Réglages → Saison FFF (`syncFffDataManual`, souvent bloqué depuis Google Cloud).
- **TV « Lancer le direct »** et **Direct « START »** écrivent le même document `live/current`.
- **Score** saisissable dans la fiche match, dans « Corriger le score », et dans Direct (document live). Trois écritures, deux vérités.
- **Stats** : onglet Matchs → Stats, et aussi Direct → Stats live, et le menu du match. Un seul workbench derrière, trois portes.
- **1er buteur** : interrupteur global dans Pronos, et correction sur la fiche match. Les deux ont un sens, les libellés ne le disent pas.
- **Bannières partenaires** dans Photos et **bannières Soutenez** dans Adhérents. Deux familles, faciles à confondre.
- Nav workflows (Prépa / Live / Après) : plus branchée à l’écran.

## Ce qui marche mal

- **Libellés fan vs admin.** Dans le profil :
  - « Début de match ou émission » = topic `dvcr_live`
  - « Buts et cartons » = `dvcr_live_events` (l’abonnement réel des bannières but est `dvcr_live_banners`, lié au switch live)
  - « Mi-temps et fin de match » = topic `dvcr_alerts`
  - « Actus » = `dvcr_articles`
  - « Messages DVCR et rappels de match » = `dvcr_notifications`
  Or mi-temps, fin, buts et coup d’envoi partent sur `dvcr_live_banners`, pas sur `dvcr_alerts`. Couper « Mi-temps et fin » dans le profil ne coupe pas ces push.
- **Push manuelle « tout le monde »** ignore le canal choisi et tape `dvcr_notifications` (le switch « Messages DVCR et rappels »). Un modèle « Live » ou « Actu » n’atteint pas les gens qui n’ont que le live ou que les actus.
- **Actu en double.** Publier un article envoie déjà une push (`dvcr_articles`). Renvoyer à la main en envoie une deuxième, sur l’autre canal.
- **Émission en double.** Passer l’émission en direct envoie déjà une push. Le modèle « Live » de l’admin peut en renvoyer une.
- **Compositions.** Activer le toggle « compositions sur l’accueil » appelle `notifyLineups` sans confirmation. L’erreur est avalée. Topic `dvcr_live`.
- **Score live vs calendrier.** Pendant le match, Direct écrit `live/current` (scoreHome / scoreAway) et ça déclenche les push but. « Corriger le score » écrit `matches` (score1 / score2) et **ne prévient personne**. Au STOP, le score du direct est recopié sur la fiche. Une correction faite avant le STOP peut être écrasée.
- **Drapeau `manual`.** « Corriger le score » et un enregistrement de fiche avec un score posent `manual: true` sur **tout** le match. La synchro FFF ignore alors la fiche entière (date, statut, logos), pas seulement le score. Le texte à l’écran dit seulement « la FFF n’écrase plus ce score ».
- **TV vs match.** Lancer le flux TV crée / voit la même session que le match. Risque de push « coup d’envoi » ou d’un faux live calendrier.
- **Téléphone.** Les 6 métiers sont les mêmes. Notifications est cachée dans Réglages (7 pages). Le raccourci Direct → Notification n’existe que quand un live tourne. Sur le web, Notifications est visible dans la colonne.

## Plan par métier

### Matchs
- Une seule action « score officiel » (fiche / menu). Pendant un live, elle est désactivée ou elle écrit aussi le direct — à trancher au GO.
- `manual` ne bloque que le score, pas la date ni le statut FFF.
- Un seul bouton « Synchro FFF » (celui du téléphone, dans Matchs). Le bouton Cloud dans Réglages devient un statut, pas un second lanceur.
- Le menu « Rappel » ouvre le rappel **de ce match**, texte déjà rempli.

### Direct
- START / STOP + score + chrono + compos = la régie. Les push but / mi-temps / fin restent automatiques, sans formulaire.
- Toggle compos : confirmation « Envoyer la notif compos ? » avant `notifyLineups`.
- Encart Quiz : le retirer (Reward reste dans Communauté).
- Le raccourci « Notification » ouvre l’intention « message club », pas un deuxième compositeur.

### TV (Contenu)
- « Lancer le direct TV » ne doit plus partager `live/current` avec le match. Document à part (ex. flux émission), pour ne pas déclencher les push de but.
- Prochain live, shorts, VOD, calendrier d’événements : on garde, ce sont de vrais réglages TV.

### Notifs
Voir le bloc détaillé plus bas. Un seul écran, des intentions, plus de topics au choix.

### Adhérents
- Garder : campagne, dates, paiements, rattachement HelloAsso, notif **adhérents** (intention, pas un 2e compositeur libre).
- Bannières Soutenez : soit ici (argent du club), soit dans Photos — un seul endroit. Proposition : rester dans Adhérents, lien depuis Photos.

### Communauté
- Chat + modération : OK.
- Bénévoles : PDF + liste. La notif bénévoles devient l’intention « Équipe DVCR » du même écran Notifs (raccourci depuis Bénévoles, pas un formulaire copié).
- Pronos : réglages de jeu. Rappels de verrouillage restent automatiques (personne ne les « envoie »).
- Quiz / Reward : un seul écran. Pas de push admin dédiée aujourd’hui (rien à fusionner).

### Réglages
- Application : store, maintenance (le coupe-circuit push est bon, on le garde).
- Saison FFF : config + dernier statut. Plus de second bouton sync.
- Membres, Staff, XP, Journal, Aperçu : on garde. Aperçu ne refait pas l’historique des notifs.

### Stats
- Workbench unique. Direct et le menu match y sautent. Pas de second éditeur de score dans Stats.

---

## NOTIFS — voici ce que je propose

Aujourd’hui il y a **un moteur** (`notifications_queue` → `sendManualNotification`) et **plein de portes**. Les automatiques (but, article, émission, prono, chat) ne passent pas par l’admin. On ne les fusionne pas dans le formulaire. On les rend prévisibles.

### Qui reçoit quoi (cible)

| Intention | Qui | Comment | Automatique ou bouton |
|---|---|---|---|
| Message du club | Gens avec « Messages DVCR et rappels » | topic `dvcr_notifications` | Bouton |
| Rappel d’un match Sedan | Les mêmes | même topic, ouvre le match | Bouton, depuis le match |
| Actu | Gens avec « Nouvelles actus » | topic `dvcr_articles` | **Auto** à la publication. Bouton seulement « renvoyer cette actu » |
| Début de match / émission | Gens avec « Début de match ou émission » | topic `dvcr_live` | **Auto** (START chrono, émission ON, compos si on confirme) |
| But, carton, mi-temps, fin | Gens avec le live allumé (bannières) | topic `dvcr_live_banners` | **Auto** depuis le direct. Pas de bouton |
| Adhérents | Comptes adhérents (saison en cours ou une saison choisie) | tokens, pas un topic | Bouton |
| Équipe DVCR | Rôle Team DVCR, ou une sélection | tokens | Bouton |
| Test | Uniquement le compte connecté | tokens | Case à cocher, sur chaque envoi |
| Pronos, duels, amis, mention chat | La personne concernée | tokens + préférence | Auto, hors écran admin |
| PDF bénévole | Team DVCR | tokens | Auto à la publication du PDF |

### Étapes (quand tu dis GO)

1. **Un seul écran « Envoyer ».** Intentions : Message club, Rappel de ce match, Renvoyer une actu, Adhérents, Équipe DVCR. Plus de liste Alertes / Live / Actus.
2. **Le topic enregistré = le topic réellement envoyé.** Message club et rappel → `dvcr_notifications`. Renvoyer une actu → `dvcr_articles`. Adhérents et équipe → tokens (le champ topic ne sert plus de leurre).
3. **Historique unique** dans `notifications_queue` (y compris les rappels match). On arrête d’écrire à part dans `match_notifs_sent`.
4. **Libellé profil « Mi-temps et fin de match ».** Soit on le branche vraiment sur les push mi-temps/fin, soit on le retire et ces alertes suivent « Buts et cartons » / le live. À trancher au GO. En attendant, ne pas le présenter comme un canal admin.
5. **Filtre iPhone / Android** seulement pour Adhérents, Équipe DVCR et Test (envoi par téléphone). Caché pour Message club et Rappel.
6. **Filet anti-double.** Actu : si `notifSent` est déjà vrai, le bouton dit « Déjà envoyée — renvoyer quand même ? ». Émission et coup d’envoi : pas de modèle manuel qui refait la même phrase.
7. **Compos.** Confirmation avant envoi. Échec visible (plus d’erreur silencieuse).
8. **Raccourcis** depuis le match (rappel prérempli), Adhérents (intention Adhérents), Bénévoles (intention Équipe). Les trois formulaires copiés disparaissent.
9. **Compteur honnête.** Envoi topic : « envoyé au canal » sans faux nombre de téléphones. Envoi tokens : vrais iPhone / Android, comme aujourd’hui pour le test et les bénévoles.

Hors de ce chantier : ne pas réécrire `notifyGoal`, les rappels prono, ni le webhook article. On aligne juste les portes admin et le switch profil trompeur.

---

## Ordre recommandé

1. **Notifs** (étapes 1 à 6, puis 8–9). C’est le bordel que tu sens au quotidien. Pas de nouveau design, on range l’écran actuel.
2. **Score + drapeau manual** (Matchs + Direct). Évite d’écraser un score ou de figer une fiche FFF.
3. **Séparer le direct TV du direct match** (`live/current`).
4. **Un seul bouton FFF** + menu rappel qui préremplit le match.
5. **Ménage léger** : encart Quiz du Direct, nav workflows morte, libellés Reward/Quiz. Aucun changement de données.

## Ce qui demande un GO avant code

- Le tableau « qui reçoit quoi » (surtout : mi-temps/fin suivent le live, ou on garde un switch à part).
- Pendant un match, le score officiel se corrige où : seulement dans Direct, ou aussi sur la fiche.
- `manual` ne protège que le score (proposition) — confirmer.
- Le direct TV ne doit plus allumer `live/current`.
- Activer les compos envoie une push seulement après confirmation.

Pas de déploiement, pas de commit, pas de bump de version tant que ces GO ne sont pas donnés.

---

## Statut après GO (2026-12-14)

Décisions prises : mi-temps/fin coupées par le switch profil ; score officiel seulement dans le Direct pendant le live ; `manual` = score seulement ; TV n’allume plus le match ; stats live via la feuille arrondie (stats + compo).

### DONE

- Écran **Envoyer** unique : Message club, Rappel match, Renvoyer une actu, Adhérents, Équipe DVCR. Plus de canaux Alertes / Live / Actus. Seuls les envois `source: admin_envoyer` partent sur le topic choisi (`dvcr_notifications` ou `dvcr_articles`). L’ancien admin, sans cette source, reste sur le topic club.
- Historique dans `notifications_queue`, y compris le rappel match.
- Actu déjà publiée : « Déjà envoyée — renvoyer quand même ? ».
- Compos : Annuler / Afficher / Afficher et prévenir. L’échec de notif s’affiche.
- Cloche Notifications dans la barre (téléphone et web). Menu match « Rappel » préremplit le match.
- Adhérents : on choisit qui, le texte se rédige sur l’écran Envoyer.
- Bénévoles : bouton « toute l’équipe » vers le même écran.
- Score : fiche et « Corriger le score » refusent d’écrire tant que ce match est `live/current`. Au STOP, le score du direct est recopié et marqué `manual`.
- Synchro FFF : dans le code (téléphone `fff_device_score_sync` et Cloud `fff_sync.js`), `manual` ne bloque plus la date, le statut, les logos. Seulement le score. Le Cloud n’est pas encore déployé.
- Un seul bouton de synchro : Matchs. Réglages → Saison FFF explique où lancer.
- TV : document `live/tv_broadcast`. N’écrit plus `live/current`. `tvApi` considère le match **ou** ce flux.
- Mi-temps, fin, mi-temps et fin des prolongations : bannière sur `dvcr_alerts` (le switch du profil). Buts et coup d’envoi inchangés. `notifyGoal` est déployé en prod.
- Direct : encart Quiz retiré (Reward reste dans Communauté).
- Direct : plus de bouton « Démarrer une émission » (`live/emission` ne pousse plus). Le direct d’émission se crée dans TV → Nouvel événement. S’il reste une ancienne antenne, un bouton la coupe. Le sondage reste.
- Événement de calendrier publié : notification à `startsAt` (cron chaque minute, rattrapage 20 min), une seule fois (`notifSent`). Topic `dvcr_live` — switch profil « Début de match ou émission ». Lien YouTube, sinon « lien direct », sinon titre + « C’est parti. » sans URL.
- Feuille stats en direct (coins arrondis, onglet compo) ouverte depuis Direct et depuis le workbench. Le statisticien peut saisir.
- Ancienne nav Prépa / Live / Après : toujours non branchée à l’écran (code laissé, pour ne rien casser).

### TODO

- La sélection nominative des bénévoles a encore son formulaire dans Bénévoles (même file, pas un second canal). Le bouton « toute l’équipe » est le chemin simple.
- Déployé (2026-12-14) : `notifyGoal`, `sendManualNotification`. Puis `notifyEmission` (ne pousse plus) et `notifyCalendarEventStarts`. Pas de bump, pas de commit. Les règles (`linkUrl`) ne sont pas déployées : le champ passe déjà, la règle locale ne fait que le limiter à 300 caractères.
- Pas déployé : hosting web (le dépôt local a beaucoup d’autres changements, un `firebase deploy --only hosting` publierait tout le site). `tvApi` (le flux TV séparé n’allume les TV qu’après ce déploiement + le nouvel admin). Functions FFF (`syncFffData` et ses soeurs) : le verrou score-only Cloud n’est pas encore en prod, les scripts offline non plus.
- L’admin web actuellement en ligne est encore l’ancien. Tant qu’il n’envoie pas `source: admin_envoyer`, « tout le monde » reste sur le topic club.
