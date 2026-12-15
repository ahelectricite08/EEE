#!/usr/bin/env bash
# Déploie le courier FFF sur le VPS MediaMTX existant.
# Depuis une machine avec SSH (clé déjà connue) :
#   bash scripts/fff_sync_cron/deploy_to_vps.sh
#   VPS_HOST=ubuntu@51.77.214.195 SA_JSON=/path/sa.json bash scripts/fff_sync_cron/deploy_to_vps.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VPS_HOST="${VPS_HOST:-ubuntu@51.77.214.195}"
REMOTE_DIR="${REMOTE_DIR:-/home/ubuntu/dvcr-fff-sync}"
SA_JSON="${SA_JSON:-$HOME/.dvcr/firebase-adminsdk.json}"

if [[ ! -f "$SA_JSON" ]]; then
  echo "Service account manquant : $SA_JSON" >&2
  exit 1
fi

echo "==> Déploiement vers $VPS_HOST:$REMOTE_DIR"
ssh -o BatchMode=yes "$VPS_HOST" "mkdir -p '$REMOTE_DIR/secrets' '$REMOTE_DIR/logs' '$REMOTE_DIR/functions'"

# Sync functions (sans node_modules / backups / secrets locaux)
rsync -az --delete \
  --exclude node_modules \
  --exclude backups \
  --exclude serviceAccountKey.json \
  --exclude '*.log' \
  "$ROOT/functions/" "$VPS_HOST:$REMOTE_DIR/functions/"

rsync -az \
  "$ROOT/scripts/fff_sync_cron/run.sh" \
  "$ROOT/scripts/fff_sync_cron/install_vps_cron.sh" \
  "$ROOT/scripts/fff_sync_cron/check_stale.sh" \
  "$ROOT/scripts/fff_sync_cron/check_stale.js" \
  "$VPS_HOST:$REMOTE_DIR/"

scp -o BatchMode=yes "$SA_JSON" "$VPS_HOST:$REMOTE_DIR/secrets/firebase-adminsdk.json"
ssh -o BatchMode=yes "$VPS_HOST" "chmod 600 '$REMOTE_DIR/secrets/firebase-adminsdk.json' && chmod +x '$REMOTE_DIR'/*.sh"

# npm install sur le VPS (Node local déjà présent chez Axel)
ssh -o BatchMode=yes "$VPS_HOST" 'bash -s' <<'REMOTE'
set -euo pipefail
export PATH="$HOME/.local/node-v20/bin:$HOME/.local/node-v22/bin:$PATH"
cd /home/ubuntu/dvcr-fff-sync/functions
if ! command -v npm >/dev/null 2>&1; then
  echo "npm introuvable — installer Node 20+ sur le VPS" >&2
  exit 1
fi
npm ci --omit=dev
REMOTE

echo
echo "Déployé (arbre + deps). Cron NON activé automatiquement :"
echo "  en déc. 2026 l'IP OVH est 403 sur FFF et sur Firestore Admin."
echo "  Réactiver seulement si l'egress est OK :"
echo "    ssh $VPS_HOST 'bash /home/ubuntu/dvcr-fff-sync/install_vps_cron.sh'"
echo "Test :"
echo "  ssh $VPS_HOST '/home/ubuntu/dvcr-fff-sync/run.sh --dry-run'"
echo "Primaire actuel : PC Windows — At logon + sync_now.bat (install_windows_task.ps1)."
