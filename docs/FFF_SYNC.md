# Synchro FFF (matchs, scores, classements)

## Qui synchronise

| Source | Quand | Statut |
|---|---|---|
| **PC Windows** (`sync_now.bat` / tâche à la connexion) | **à l’allumage** (logon) + **manuel** (double-clic `.bat`) | **source primaire** — même merge que Cloud (`runFffCourier` / `fff_sync.js`) |
| Téléphone **admin** (`FffSyncService` → `FffDeviceScoreSync`) | auto à l’ouverture : ~6 h / ~1 h week-end ; bouton Admin › Matchs | **secours** (idempotent si le PC a déjà sync) |
| Cloud Functions `syncFffData*` (cron 2 h, soirs de match, 8 h) | planifié | **WAF mort** : 403 sur toutes les IP Google Cloud. Sonde puis abort, **aucune écriture**. Laisser en place comme no-op documenté — **ne pas « réparer » le fetch GCP**. |
| VPS OVH (`scripts/fff_sync_cron`) | désactivé | **403 WAF** FFF + Firestore depuis cette IP — ne pas réactiver tant que l’egress est filtré |

### Usage quotidien (Axel, PC Windows)

1. **Allumer le PC / ouvrir la session** → la tâche `DVCR-FFF-Sync-Logon` lance **une** sync en arrière-plan, puis s’arrête. Pas besoin de laisser le PC allumé toute la journée.
2. **Besoin d’une sync tout de suite** (soir de match, score manquant) → double-clic sur le raccourci Bureau **« DVCR Sync FFF »** ou sur `scripts/fff_sync_cron/sync_now.bat`. Une fenêtre s’affiche, sync, message OK/échec, fermeture automatique.
3. **Secours** : ouvrir l’app admin sur le téléphone (sync auto ou bouton Admin › Matchs).
4. **VPS** : inutilisable (403) — ignorer.

Credentials : `%USERPROFILE%\.dvcr\firebase-adminsdk.json` (hors git). Install / réinstall tâche + raccourci :

```powershell
powershell -ExecutionPolicy Bypass -File scripts/fff_sync_cron/install_windows_task.ps1
```

Idempotence : téléphone + logon + `.bat` partagent les mêmes règles d’écriture (`fffId`, `manual`, scores jamais remis à null). Pas de double corruption.

WAF côté appareil : ne jamais envoyer de User-Agent Chrome depuis Dart (403 — UA et empreinte TLS incohérents). L’UA par défaut `Dart/x (dart:io)` passe.

## Auth / Firebase

- Script et cron : **Firebase Admin** via `GOOGLE_APPLICATION_CREDENTIALS` (service account `firebase-adminsdk-…@drapeau-vert-app.iam.gserviceaccount.com`) ou ADC.
- **Ne pas forker** le merge : uniquement `functions/scripts/run_fff_sync_now.js` → `runFffCourier` dans `fff_sync.js` (R1 poule entière, coupes Sedan, R2 `sedanOnly`, classements inchangés).
- Les scheduled Cloud Functions restent ; elles ne cassent rien (abort WAF).

## Statut & filet stale

Dernier résultat de chaque source : `app_config/fff_sync_status`
(`device`, `cloud`, `script` → `{ ok, reason, matchesWritten, matchesNew, matchesUpdated, rankingJournee, rankingWrites, fetchFail, errors[], at }`,
plus `lastAt`, `lastOk`, `lastOkAt`, `lastOkSource`).

- Admin › Matchs (`FffSyncNowCard`) : affiche le **dernier succès** (`lastOkAt`) ; **rouge si > 6 h**.
- Check CLI : `node functions/scripts/check_fff_sync_stale.js [--hours 6]` (exit 2 si stale).
- Cron VPS : `check_stale.sh` toutes les 6 h → log `logs/stale.log`.

`app_config/fff_daily_auto.doneAt` n’est plus posé quand l’API FFF n’a pas répondu.

## Déploiement rapide

```bash
# PC (Windows) — source primaire
# 1) placer le JSON service account dans %USERPROFILE%\.dvcr\firebase-adminsdk.json
# 2) installer tâche At logon + raccourci Bureau (supprime aussi l’ancien cron 2 h)
powershell -ExecutionPolicy Bypass -File scripts/fff_sync_cron/install_windows_task.ps1
# 3) test manuel
scripts\fff_sync_cron\sync_now.bat
# ou : powershell -File scripts/fff_sync_cron/run.ps1 -DryRun

# VPS (infra prête ; WAF 403 — ne pas compter dessus)
bash scripts/fff_sync_cron/deploy_to_vps.sh
```

Logs : `scripts/fff_sync_cron/logs/` (PC).

## Règles d’écriture (serveur et appareil identiques)

- Id déterministe `fff_{ma_no}` (`fff_r2_{ma_no}` pour `matches_r2`) ; une fiche existante au même `fffId` est réutilisée (y compris une fiche staff déjà liée).
- Fiche staff **sans fffId** pour la même affiche à ±40 h (noms fuzzy : « FC HAYBES » = « F.C. DE HAYBES ») : la sync **rattache** `fffId` sur la fiche staff et met à jour les champs FFF ; elle ne crée plus de copie `fff_*`. `manual` passe à `false` pour autoriser les syncs suivantes.
- `manual: true` sans `fffId` (ou avec un autre fffId) → non écrasée.
- Fiche existante : date/heure, équipes (domicile/extérieur), logos, journée, compétition alignées sur la FFF.
- Scores : écrits seulement quand la FFF publie les deux ; **jamais remis à null**.
- Date FFF absente (match reporté sans nouvelle date) : date connue conservée, `fffDateTbd: true`.
- Heure : Europe/Paris explicite (plus le fuseau du téléphone).
- Statut : `finished` si score FFF ; `live` jamais rétrogradé ; sans score, `finished` 2 h 30 après le coup d’envoi, sinon `upcoming` (un report vers le futur repasse `upcoming`).
- Classement live : uniquement `classement_journees` FFF, dernière journée complète (≥ 8 équipes), batch unique par collection. Jamais recalculé depuis les matchs. `competition/meta.journee` suit aussi l’ingest téléphone.
- R2 : `matches_r2` / `ranking_r2` seulement, jamais `matches` (pas de prono).

## Classement année par année

| Saison | R1 | R2 |
|---|---|---|
| **2026-2027** (courante) | live `ranking` (saison dans chaque doc) | live `ranking_r2` |
| **2025-2026** | `ranking_archive/2025-2026` → `rows` (J26, 14 équipes) | même doc → `rowsR2` (J22, 12 équipes) |

- Source archive : FFF `classement_journees`. Chaque ligne a `season` = année de début (`2025` → `2025-2026`) et `cj_no` = journée. Ids 436257 R1 / 436258 R2 pour 2025-2026. Jamais recalculé depuis les matchs.
- 2024 et avant : l'index compétitions FFF ne répond pas, l'historique club ne liste que la saison en cours. Pas d'id, pas de tableau inventé.
- La sync, avant d'écraser le tableau live avec une autre saison, copie l'ancienne dans `ranking_archive` (`rows` ou `rowsR2`). Un tableau déjà stocké n'est pas remplacé.
- Les matchs `fff_*` ne servent **pas** au classement historique.
- Ingest PC : `node functions/scripts/ingest_fff_ranking_archives.js [--apply]` (ne touche pas la saison live).
- Doc archive (rétro-compatible) : `{ seasonLabel, leagueLabel, leagueLabelR2?, rows[], rowsR2?, journee, journeeR2?, fffCompetitionId, fffR2CompetitionId?, rankingSource, archivedAt, updatedAt }`.

### API Dart pour l’UI (picker saison)

`lib/services/ranking_season_service.dart` — **RankingSeasonService**

```dart
final svc = RankingSeasonService();

// Saisons dispo (live + archives), plus récente d’abord
await svc.listSeasons(RankingCompetition.r1);
await svc.listSeasons(RankingCompetition.r2);

// Tableau (season: null = saison courante)
final table = await svc.fetchRanking(
  competition: RankingCompetition.r1,
  season: '2025-2026', // ou null
);
// table.rows : List<RankingSeasonRow>
// table.isLive, table.journee, table.leagueLabel, table.seasonLabel

svc.watchSeasons(RankingCompetition.r1);
svc.watchRanking(competition: RankingCompetition.r2, season: null);
```

Ne pas lire `ranking` / `ranking_archive` directement dans les nouveaux widgets : passer par ce service.

## Champs ajoutés (rétro-compatibles)

- `matches/*`, `matches_r2/*` : `fffDateTbd` (bool, optionnel — absent = false).
- `app_config/fff_sync_status` (nouveau doc, lecture publique, écriture admin / serveur).
- `ranking_archive/{season}` : `rowsR2`, `leagueLabelR2`, `journee`, `journeeR2` (optionnels).

## Lecture app

`MatchService` fusionne une fiche staff et sa jumelle FFF (même compétition, ±40 h, noms fuzzy) et garde la fiche staff (pronos, votes). Deux fiches FFF distinctes ne fusionnent jamais.

## Nettoyage

- `node functions/scripts/cleanup_fff_duplicates.js [--apply]` : backup JSON dans `functions/backups/` (gitignoré), fusion champs riches → jumeau, migration `match_stats` / `vote_history`, suppression copies `fff_YYYY_*`, liaison `fffId` sur fiches staff + suppression de la copie FFF.
- `node functions/scripts/report_duplicate_matches.js` : rapport seul (legacy).

État au 14/12/2026 (dry-run puis `--apply`) : **0** copie `fff_YYYY_*`, **0** jumelle staff/FFF. Rien supprimé. Les 182 fiches `fff_{ma_no}` en saison `2025-2026` sont le calendrier de cette saison, pas des doublons. Les 5 fiches staff (Reims Christo, Meix, Haybes, Cosne, Hagondange) ont déjà `fffId` et `manual: false` : la sync met à jour ces fiches. Pronos sur l'id staff (Meix : 0). Backup vide : `functions/backups/fff_duplicates_2026-12-14T00-30-02.json`.
