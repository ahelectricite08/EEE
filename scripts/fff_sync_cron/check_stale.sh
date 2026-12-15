#!/usr/bin/env bash
# Filet : lit app_config/fff_sync_status.lastOkAt via le petit script Node.
# Exit 0 toujours (cron) ; message WARN si stale > seuil.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
if [[ -d "$ROOT/functions" ]]; then
  FUNCTIONS_DIR="$ROOT/functions"
elif [[ -d "$ROOT/../../functions" ]]; then
  FUNCTIONS_DIR="$(cd "$ROOT/../../functions" && pwd)"
else
  echo "functions/ introuvable" >&2
  exit 0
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

NODE_BIN="${NODE_BIN:-node}"
if ! command -v "$NODE_BIN" >/dev/null 2>&1; then
  if [[ -x "$HOME/.local/node-v20/bin/node" ]]; then
    NODE_BIN="$HOME/.local/node-v20/bin/node"
  fi
fi

STALE_HOURS="${FFF_SYNC_STALE_HOURS:-6}"
cd "$FUNCTIONS_DIR"
if [[ -f "$FUNCTIONS_DIR/scripts/check_fff_sync_stale.js" ]]; then
  "$NODE_BIN" scripts/check_fff_sync_stale.js --hours "$STALE_HOURS" || true
else
  "$NODE_BIN" "$ROOT/check_stale.js" --hours "$STALE_HOURS" || true
fi
