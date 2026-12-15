#!/usr/bin/env bash
# Installe le cron FFF sur le VPS (UTC). Cadence Europe/Paris approximée :
# - baseline toutes les 2 h
# - densification sam/dim 14:00–22:59 UTC (= 15–23 heure d’hiver Paris)
#
# Prérequis : ce dossier déployé (ex. /home/ubuntu/dvcr-fff-sync) avec
# functions/ + secrets/firebase-adminsdk.json + Node.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
RUN="$ROOT/run.sh"
chmod +x "$RUN" "$ROOT/check_stale.sh" 2>/dev/null || true

if [[ ! -x "$RUN" ]]; then
  echo "run.sh manquant ou non exécutable : $RUN" >&2
  exit 1
fi

MARKER_BEGIN='# --- DVCR FFF sync begin ---'
MARKER_END='# --- DVCR FFF sync end ---'
CRON_BLOCK=$(cat <<EOF
$MARKER_BEGIN
# Baseline : toutes les 2 h (UTC)
25 */2 * * * $RUN >> $ROOT/logs/cron.log 2>&1
# Week-end densifié : sam/dim 14–22 UTC toutes les 30 min (~15–23 Paris hiver)
*/30 14-22 * * 6,0 $RUN >> $ROOT/logs/cron.log 2>&1
# Filet stale : check toutes les 6 h (log seulement)
10 */6 * * * $ROOT/check_stale.sh >> $ROOT/logs/stale.log 2>&1
$MARKER_END
EOF
)

mkdir -p "$ROOT/logs"
TMP="$(mktemp)"
crontab -l 2>/dev/null | awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" '
  $0==b {skip=1; next}
  $0==e {skip=0; next}
  !skip {print}
' > "$TMP" || true
printf '%s\n' "$CRON_BLOCK" >> "$TMP"
crontab "$TMP"
rm -f "$TMP"

echo "Cron FFF installé. Entrées :"
crontab -l | awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" '
  $0==b {p=1}
  p {print}
  $0==e {p=0}
'
echo
echo "Test manuel : $RUN --dry-run"
echo "Attention : les IP OVH/datacenter sont souvent 403 WAF FFF — vérifier fetchOk."
