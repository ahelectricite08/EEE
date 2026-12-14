# Notifs DVCR — récap auto / manuel

Date : 14 décembre 2026. État du code après l’écran **Envoyer**, les événements calendrier, la suppression du lanceur émission, et les interrupteurs mi-temps / fin.

Deux familles :

- **Auto** : personne ne rédige. Le match, le calendrier, une actu, un prono ou le téléphone déclenchent un texte déjà écrit.
- **Manuel** : un admin écrit le titre et le message, puis envoie.

Les interrupteurs sont dans **Profil → compte**. Sauf mention contraire, tout est coupé aussi par la **maintenance push** (le test « mon compte uniquement » passe quand même).

## Interrupteurs profil

- **Début de match ou émission** — topic `dvcr_live`, et les bannières live `dvcr_live_banners` tant qu’aucune Live Activity iPhone n’est affichée. Android reste abonné aux bannières (le score fixe n’est pas une Live Activity).
- **Score sur écran de verrouillage** — pas un topic. Île / écran verrouillé iPhone, ou score fixe Android. Le score se met à jour en silence.
- **Buts et cartons jaunes/rouges** — topic `dvcr_live_events`. Le serveur n’envoie plus rien dessus (voir À checker).
- **Mi-temps et fin de match** — topic `dvcr_alerts`. Coupe les bannières de phase. Les buts ne passent pas par là.
- **Nouvelles actus et contenus DVCR** — topic `dvcr_articles`.
- **Messages DVCR et rappels de match** — topic `dvcr_notifications`.
- **Mentions, amis, duels, points prono** — réglage par personne (pas un topic). Le switch **Points prono** couvre aussi le clin d’œil classement.

Sur iPhone, dès que la carte live est affichée, l’app se désabonne des bannières : l’île suffit, pas de deuxième notif but / carton / coup d’envoi. Android garde la bannière en plus du score fixe.

---

## Auto (sans bouton Envoyer)

### Match — le CM pilote le direct, le texte part seul

- **START** (création du live)
  - Quand : le CM lance le match.
  - Les gens voient : « Nous sommes en live — Drapeau Vert Carton Rouge ! » + les deux équipes. La carte score démarre.
  - Switch : **Début de match ou émission**.
  - Note : ce n’est pas encore le coup d’envoi.

- **Début match** (chrono qui part sous la 2e minute)
  - Quand : le CM appuie sur Début match.
  - Les gens voient : « Coup d’envoi — Drapeau Vert Carton Rouge ! » + les deux équipes.
  - Switch : **Début de match ou émission**.
  - Note : Reprise (45′) ne renvoie pas ce message.

- **But, carton jaune, carton rouge, remplacement, hors-jeu, but refusé**
  - Quand : saisie dans le direct (ou le score qui change, en secours).
  - Les gens voient : une bannière du genre « BUT · 1:0 », « Carton jaune », « Carton rouge », « Remplacement », « Hors-jeu », « But refusé », avec joueur, minute et score. La carte score se met à jour.
  - Switch réel : **Début de match ou émission** (bannière). L’interrupteur **Buts et cartons** ne filtre plus ces envois.
  - Note : une correction de but (score qui baisse) envoie « OUPS. DVCR s'est emmêlé les crayons. On corrige. » La minute qui défile seule ne fait pas de bannière, seulement la carte.

- **MI-TEMPS**
  - Quand : bouton MI-TEMPS.
  - Les gens voient : « Mi-temps » + le score.
  - Switch : **Mi-temps et fin de match**.
  - Note : réappuyer pour enlever le statut n’envoie rien.

- **FIN**
  - Quand : bouton FIN.
  - Les gens voient : « Fin du match » + score final + « Notez le match sur l'app ! ». Ouvre la note du match.
  - Switch : **Mi-temps et fin de match**.

- **PROLONG.**
  - Quand : bouton PROLONG.
  - Les gens voient : « Prolongations » + le score.
  - Switch : **Début de match ou émission** (pas mi-temps / fin).

- **MT PROL.**
  - Quand : mi-temps des prolongations.
  - Les gens voient : « Mi-temps prolongations » + le score.
  - Switch : **Mi-temps et fin de match**.

- **Fin des prolongations**
  - Quand : fin de la prolongation.
  - Les gens voient : « Fin des prolongations » + score + invitation à noter le match.
  - Switch : **Mi-temps et fin de match**.

- **STOP**
  - Quand : le CM termine le direct (le document live est effacé).
  - Les gens voient : « Fin du match » + score final. La carte score se ferme.
  - Switch : **Début de match ou émission**.
  - Note : si FIN a déjà été envoyée, STOP en envoie une deuxième, sur l’autre interrupteur.

### Calendrier (remplace l’ancienne émission)

- **Événement publié à l’heure de début**
  - Quand : toutes les minutes, un événement **publié** dont l’heure de début est passée depuis moins de 20 minutes. Une seule fois. Un brouillon ne part pas. Pas de rattrapage au-delà de 20 minutes.
  - Les gens voient : le titre de l’événement. Le texte est la description, sinon « C’est parti — ouvre le lien. » ou « C’est parti. » Le lien YouTube ou le lien web s’ouvre s’il y en a un.
  - Switch : **Début de match ou émission** (le même que l’ancienne émission).
  - Où ça se programme : TV → Nouvel événement. Le bloc Direct ne fait plus que le sondage, et le dit.

### Actus et équipe

- **Actu publiée**
  - Quand : un article passe en publié (création ou sortie de brouillon). Une seule fois, même si le site rejoue l’envoi.
  - Les gens voient : le titre, puis l’extrait (ou le début du texte), sinon « À lire maintenant dans l’app DVCR. »
  - Switch : **Nouvelles actus et contenus DVCR**.

- **Nouveau script bénévoles (PDF)**
  - Quand : un document bénévoles est ajouté, republié, ou son fichier / titre change.
  - Les gens voient : « Nouveau script de match disponible » + le titre du script.
  - Qui : l’équipe DVCR seulement. Pas d’interrupteur profil.

### Social (une personne)

- **Mention @ dans le chat**
  - Quand : un message cite quelqu’un.
  - Les gens voient : « X t'a mentionné » + le début du message.
  - Switch : **Mentions dans le chat**.
  - Note : pas de notif à soi-même. Les admins et les membres équipe DVCR ne la reçoivent pas.

- **Demande d’ami**
  - Quand : une demande est créée.
  - Les gens voient : « Nouvelle demande d’ami » + le prénom.
  - Switch : **Demandes d’amis**.

- **Duel proposé**
  - Quand : un duel prono est créé.
  - Les gens voient : « Défi prono » + « X veut t’affronter en duel. »
  - Switch : **Invitation à un duel prono**.

- **Duel terminé**
  - Quand : le duel passe gagné ou nul (une fois).
  - Les gens voient : « Duel gagné », « Duel perdu » ou « Duel nul », avec le match.
  - Switch : **Résultat de tes duels**.

### Pronos

- **Rappel avant fermeture des scores**
  - Quand : toutes les 15 minutes. 3 h avant, puis 1 h avant, le premier coup d’envoi du jour (heure de Paris).
  - Les gens voient : « Pronos samedi » (ou le jour) + « ferment dans … ». S’il en reste peu : « Encore 2 pronos pour samedi… ».
  - Switch : **Points prono (championnat)**.
  - Note : uniquement les gens qui n’ont pas encore tout rempli.

- **Rappel compo Sedan**
  - Quand : le mercredi à 20 h (Paris), s’il y a un match Sedan samedi ou dimanche (pas la réserve).
  - Les gens voient : « Prono compo CSSA » + « N’oublie pas la composition pour samedi (adversaire). »
  - Switch : **Points prono**.
  - Note : pas envoyé si la compo est déjà complète.

- **Récap de journée**
  - Quand : tous les matchs d’une même journée de championnat sont scorés. Une fois par journée et par personne.
  - Les gens voient : « Journée 12 · +5 pts » puis le détail (scores exacts, bons 1-N-2, ou « Aucun point »).
  - Switch : **Points prono**.
  - Note : une journée d’un seul match n’envoie rien. L’ancien récap match par match est coupé.

- **Clin d’œil classement**
  - Quand : environ tous les 10 jours et demi, pour des gens du classement (plafond 150 envois).
  - Les gens voient : « Classement prono DVCR » + « Tu es 3e avec 42 pts — continue pour grimper ! »
  - Switch : le même que **Points prono**.

### Sur le téléphone (pas le serveur)

- **Rappel perso d’un match**
  - Quand : la personne choisit « Me rappeler » sur une fiche, l’accueil ou le calendrier : 24 h, 4 h ou 1 h avant. Si l’heure est déjà passée, le rappel part au coup d’envoi. Rien une fois le match commencé.
  - Les gens voient : « Match 1h avant » (ou 24 h / 4 h) + « Équipe vs équipe ». Au coup d’envoi : « Coup d’envoi ! ».
  - Switch : aucun. C’est un choix sur ce match, stocké sur le téléphone.
  - Note : ce n’est pas le rappel club de l’écran Envoyer.

---

## Manuel (admin Envoyer / actions)

Écran **Envoyer** (Diffusion → Notifications). Cinq intentions. Le texte est libre. Historique en dessous. « Test sur mon compte uniquement » n’envoie qu’à l’admin et ignore la maintenance.

- **Message club**
  - Qui : les gens avec **Messages DVCR et rappels de match**.
  - Au tap : ouvre le centre de notifs. Pas un match précis.

- **Rappel match**
  - Qui : le même interrupteur.
  - Au tap : ouvre ce match.
  - Prérempli depuis le menu d’un match (« Rappel ») : titre « Match Sedan », corps « Équipe vs équipe — même rendez-vous que sur l’accueil. »

- **Renvoyer une actu**
  - Qui : **Nouvelles actus**.
  - Au tap : ouvre l’article.
  - Note : la publication a déjà prévenu une fois. L’écran demande confirmation avant un second envoi.

- **Adhérents**
  - Qui : tous les adhérents actifs, ou une saison, ou une liste de personnes. Filtre iPhone / Android possible.
  - Au tap : centre de notifs.
  - Note : ne regarde pas l’interrupteur « Messages DVCR ». C’est une liste de comptes.

- **Équipe DVCR**
  - Qui : toute l’équipe, ou des personnes choisies. Filtre iPhone / Android possible.
  - Au tap : centre de notifs.
  - Note : même logique que les adhérents. L’entrée Bénévoles « Message à toute l’équipe » et l’entrée Adhérents ouvrent cet écran avec la bonne intention.

### Autres boutons (pas l’écran Envoyer)

- **Afficher et prévenir** (compos, dans le direct)
  - Texte fixe : « Compositions disponibles ! » + les deux équipes.
  - Switch : **Début de match ou émission**.
  - « Afficher » seul ne prévient personne.

- **Message bénévoles** (onglet Bénévoles, envoi direct)
  - Texte libre vers l’équipe, des bénévoles choisis, ou un test sur le compte admin.
  - Pas l’interrupteur club : ce sont les comptes équipe.

Le menu Direct « Notification » ouvre l’écran Envoyer. Il ne compose pas un message live tout seul.

---

## Plus / viré

- **Lanceur « émission en direct »** (document `live/emission`) : ne pousse plus rien. Un sondage qui écrit ce document ne prévient plus les gens. Le remplacement est l’événement calendrier à l’heure de début, sur le même interrupteur « Début de match ou émission ». Dans Direct, il reste le sondage, plus un bouton pour couper une ancienne antenne encore allumée.
- **Ancien écran Rappel match séparé** : l’adresse admin ouvre Envoyer, intention Rappel match. Le rappel n’est plus un cron.
- **Récap prono match par match** (« score exact / raté » après chaque match) : coupé. Il reste le récap de journée, et seulement s’il y a au moins deux matchs.
- **Double envoi but** sur l’ancien topic « buts et cartons » : retiré, parce qu’Android empilait 2 à 4 fois la même notif. Les bannières but passent par le canal du début de match.
- **Sélecteur Alertes / Live / Actus** de l’ancien envoi « tout le monde » : plus là. Chaque intention Envoyer a son public fixe.

---

## À checker

- **L’interrupteur « Buts et cartons jaunes/rouges » ne coupe plus les buts.** Les bannières but / carton / remplacement suivent **Début de match ou émission**. Couper « Buts et cartons » ne change rien à ce que les gens reçoivent. Le laisser, ou le rebrancher sans recréer le doublon Android.
- **Deux « fin de match ».** FIN (interrupteur mi-temps) puis STOP (interrupteur début de match) envoient deux bannières de fin.
- **Reprise des prolongations** (2e MT PROL) peut renvoyer « Prolongations », parce que le statut repasse sur le même mot que le début des prolongations.
- **Journée à un seul match** : pas de récap points. La coupe ou un match isolé ne prévient pas.
- **iPhone avec la carte live allumée** : pas de bannière but en plus de l’île. C’est voulu. Si la carte ne démarre pas, la bannière revient.
- **Compteur « envoyé » sur un message club** : 1 envoi au topic, pas le nombre de téléphones.
- Le libellé profil **« Début de match ou émission »** est encore juste : l’émission, c’est maintenant l’événement calendrier, plus le coup d’envoi. Pas de correction de texte.
