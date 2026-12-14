# Dispos bénévoles

Les bénévoles répondent dans l’app. Le Community Manager (et un admin) publie les événements sur un lien, dans le même projet Firebase `drapeau-vert-app`. Il n’y a plus de second back Nest/Postgres à faire tourner.

## D’où vient le travail

Les zips `dvcr-benevoles-back` et `dvcr-benevoles-front` sont l’outil d’Antoine : API NestJS + Postgres, front Next.js, compte séparé.

- Rôles du zip : `ADMIN` (tout), `VOLUNTEER` (présence + vœux de postes).
- Un bénévole dit `PRESENT` ou `ABSENT`, avec 3 vœux de postes maximum.
- Le catalogue (cadrage, réalisation, commentateurs, stats, régie, socials) est repris tel quel, plus **Technicien polyvalent**.
- L’attribution propose une personne par poste, en privilégiant les vœux. Technicien polyvalent est un poste comme les autres.

Ce stack n’est pas branché à côté de DVCR. Les données sont dans Firestore.

## Lien du bureau

https://europe-west1-drapeau-vert-app.cloudfunctions.net/benevolesDesk

Même adresse dans l’app : Profil → **Bureau des dispos** (statut Community Manager ou admin), et dans le back-office admin → Bénévoles.

Connexion avec le compte DVCR. Le bureau s’ouvre si le profil a le rôle `community_manager` ou `admin`.

## Comment Axel ou un CM s’en sert

1. Ouvrir le lien, se connecter.
2. **Nouvel événement** : domicile, extérieur, heure, stade, postes cochés (le nombre de places est modifiable).
3. Laisser **Publié** et **Dispos ouvertes**.
4. Enregistrer.
5. Les bénévoles voient l’événement dans l’app : Profil → Bénévoles → Disponibilités. Ils cochent leurs postes une fois, puis Présent ou Absent et jusqu’à 3 vœux.
6. Revenir sur l’événement : la liste des présents, des absents, et de ceux qui n’ont pas répondu (rôle `team_dvcr`).
7. **Proposer une répartition**, corriger si besoin, **Enregistrer le planning**. Technicien polyvalent se coche comme les autres postes (quantité 1 par défaut) et reçoit une seule personne.
8. Cocher **Montrer le poste aux bénévoles** pour qu’ils voient « Ton poste : … » dans l’app.
9. Décocher **Dispos ouvertes** pour figer les réponses. Décocher **Publié** pour le retirer de l’app.

## Où c’est stocké

| Collection | Qui écrit | Contenu |
| --- | --- | --- |
| `benevole_events/{id}` | CM, admin | Événement, postes, publié / ouvert |
| `benevole_events/{id}/reponses/{uid}` | Le bénévole lui-même | PRESENT / ABSENT + vœux |
| `benevole_events/{id}/affectations/{slot}` | CM, admin | Poste attribué |
| `benevole_profils/{uid}` | Le bénévole | Postes qu’il sait faire |

Les règles Firestore refusent le reste. Un compte sans Team DVCR ne peut pas répondre. Un compte sans CM ni admin ne peut pas créer d’événement.

L’app déjà installée parle encore aux fonctions `listBenevoleMatches` et `submitBenevoleAvailability`. Elles lisent et écrivent ces mêmes collections (plus l’ancien serveur Antoine).

## Après le prochain déploiement du site web

Les fichiers sont aussi dans `web/benevoles/`. Au prochain `flutter build web` + hosting, le bureau sera en plus sur :

https://drapeau-vert-app.web.app/benevoles/

Le hosting complet n’a pas été redéployé ici : le dossier `build/web` n’était pas là, et un déploiement hosting aurait remplacé le site en ligne.
