#!/usr/bin/env bash
# Lance le courier FFF hors GCP (même merge que fff_sync.js).
# Usage :
#   ./run.sh              # écrit Firestore + score pronos
#   ./run.sh --dry-run    # aucune écriture
#   ./run.sh --no-pronos
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# Déploiement VPS typique : /home/ubuntu/dvcr-fff-sync/{run.sh,functions,secrets,logs}
# Depuis le repo : scripts/fff_sync_cron/run.sh → ../../functions
if [[ -d "$ROOT/functions" ]]; then
  FUNCTIONS_DIR="$ROOT/functions"
elif [[ -d "$ROOT/../../functions" ]]; then
  FUNCTIONS_DIR="$(cd "$ROOT/../../functions" && pwd)"
else
  echo "functions/ introuvable depuis $ROOT" >&2
  exit 1
fi

SA_CANDIDATES=(
  "${GOOGLE_APPLICATION_CREDENTIALS:-}"
  "$ROOT/secrets/firebase-adminsdk.json"
  "$HOME/.dvcr/firebase-adminsdk.json"
  "$FUNCTIONS_DIR/serviceAccountKey.json"
)
for cand in "${SA_CANDIDATES[@]}"; do
  if [[ -n "$cand" && -f "$cand" ]]; then
    export GOOGLE_APPLICATION_CREDENTIALS="$cand"
    break
  fi
done

if [[ -z "${GOOGLE_APPLICATION_CREDENTIALS:-}" || ! -f "$GOOGLE_APPLICATION_CREDENTIALS" ]]; then
  echo "Pas de service account : définir GOOGLE_APPLICATION_CREDENTIALS ou placer secrets/firebase-adminsdk.json" >&2
  exit 1
fi

NODE_BIN="${NODE_BIN:-}"
if [[ -z "$NODE_BIN" ]]; then
  if command -v node >/dev/null 2>&1; then
    NODE_BIN="$(command -v node)"
  elif [[ -x "$HOME/.local/node-v20/bin/node" ]]; then
    NODE_BIN="$HOME/.local/node-v20/bin/node"
  elif [[ -x "$HOME/.local/node-v22/bin/node" ]]; then
    NODE_BIN="$HOME/.local/node-v22/bin/node"
  else
    echo "node introuvable" >&2
    exit 1
  fi
fi

LOG_DIR="${FFF_SYNC_LOG_DIR:-$ROOT/logs}"
mkdir -p "$LOG_DIR"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
LOG_FILE="$LOG_DIR/fff_sync_${STAMP}.log"

cd "$FUNCTIONS_DIR"
{
  echo "=== FFF sync start $STAMP ==="
  echo "node=$($NODE_BIN -v) credentials=$(basename "$GOOGLE_APPLICATION_CREDENTIALS")"
  "$NODE_BIN" scripts/run_fff_sync_now.js "$@"
  echo "=== FFF sync end $(date -u +%Y%m%dT%H%M%SZ) exit=$? ==="
} 2>&1 | tee -a "$LOG_FILE"

# Garde ~30 jours de logs
find "$LOG_DIR" -name 'fff_sync_*.log' -mtime +30 -delete 2>/dev/null || true
