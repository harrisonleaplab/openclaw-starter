#!/bin/bash
# Deploy OpenClaw to server
# Usage: ./deploy.sh [server_ip]
#
# First-time setup: run docker-setup.sh on the server (see docs/server-setup.md).
# This script handles ongoing deploys: syncs model config, pushes secrets, restarts.

set -euo pipefail

SERVER_IP="${1:?Usage: ./deploy.sh <server_ip>}"
SSH_KEY="${OPENCLAW_SSH_KEY:-$HOME/.ssh/openclaw_ed25519}"
REMOTE_COMPOSE_DIR="/opt/openclaw-repo"
REMOTE_CONFIG_DIR="/root/.openclaw"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_LOCAL="$SCRIPT_DIR/../.env.local"

SSH_CMD="ssh -i $SSH_KEY root@$SERVER_IP"

echo "Deploying to $SERVER_IP..."

# --- Secrets ---
if [ ! -f "$ENV_LOCAL" ]; then
  echo "ERROR: $ENV_LOCAL not found. Create it with your API keys (see deploy/.env.example)."
  exit 1
fi

echo "Pushing secrets..."
source "$ENV_LOCAL"

# Upsert API keys into the .env that docker-setup.sh created
$SSH_CMD "cd $REMOTE_COMPOSE_DIR && \
  grep -v '^ALIBABA_CODING_API_KEY=' .env | grep -v '^ANTHROPIC_API_KEY=' | grep -v '^ANTHROPIC_CREDITS_API_KEY=' | grep -v '^FIREWORKS_API_KEY=' | grep -v '^TELEGRAM_BOT_TOKEN=' | grep -v '^GITHUB_TOKEN=' > .env.tmp && \
  mv .env.tmp .env && \
  echo 'ALIBABA_CODING_API_KEY=${ALIBABA_CODING_API_KEY:-}' >> .env && \
  echo 'ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY:-}' >> .env && \
  echo 'ANTHROPIC_CREDITS_API_KEY=${ANTHROPIC_CREDITS_API_KEY:-}' >> .env && \
  echo 'FIREWORKS_API_KEY=${FIREWORKS_API_KEY:-}' >> .env && \
  echo 'TELEGRAM_BOT_TOKEN=${TELEGRAM_BOT_TOKEN:-}' >> .env && \
  echo 'GITHUB_TOKEN=${GITHUB_TOKEN:-}' >> .env"

# --- Compose override (passes API keys into containers) ---
echo "Syncing compose override..."
rsync -avz \
  -e "ssh -i $SSH_KEY" \
  "$SCRIPT_DIR/docker-compose.override.yml" \
  "root@$SERVER_IP:$REMOTE_COMPOSE_DIR/"

# --- Model config overlay ---
echo "Merging model config..."
rsync -avz \
  -e "ssh -i $SSH_KEY" \
  "$SCRIPT_DIR/openclaw.json" \
  "root@$SERVER_IP:/tmp/openclaw-overlay.json"

# Merge our models/agents config into the server's openclaw.json.
# Preserves server-side settings (meta, compaction, sandbox, commands) that
# docker-setup.sh or the gateway itself manage.
$SSH_CMD 'python3 -c "
import json

with open(\"/tmp/openclaw-overlay.json\") as f:
    overlay = json.load(f)

with open(\"'"$REMOTE_CONFIG_DIR"'/openclaw.json\") as f:
    config = json.load(f)

# Merge models section (full replace — we own model provider config)
if \"models\" in overlay:
    config[\"models\"] = overlay[\"models\"]

# Merge agents.defaults (preserve server-side compaction/sandbox settings)
if \"agents\" in overlay and \"defaults\" in overlay[\"agents\"]:
    if \"agents\" not in config:
        config[\"agents\"] = {}
    if \"defaults\" not in config[\"agents\"]:
        config[\"agents\"][\"defaults\"] = {}
    for key, val in overlay[\"agents\"][\"defaults\"].items():
        config[\"agents\"][\"defaults\"][key] = val

# Merge browser
if \"browser\" in overlay:
    config[\"browser\"] = overlay[\"browser\"]

# Merge gateway.controlUi.allowedOrigins from overlay
if \"gateway\" in overlay:
    gw = overlay[\"gateway\"]
    if \"controlUi\" in gw and \"allowedOrigins\" in gw[\"controlUi\"]:
        origins = config.get(\"gateway\", {}).get(\"controlUi\", {}).get(\"allowedOrigins\", [])
        for origin in gw[\"controlUi\"][\"allowedOrigins\"]:
            if origin not in origins:
                origins.append(origin)
        config.setdefault(\"gateway\", {}).setdefault(\"controlUi\", {})[\"allowedOrigins\"] = origins

with open(\"'"$REMOTE_CONFIG_DIR"'/openclaw.json\", \"w\") as f:
    json.dump(config, f, indent=2)

print(\"Config merged\")
"'

# --- Workspace files (personality, identity, operating instructions) ---
WORKSPACE_DIR="$SCRIPT_DIR/../workspace"
if [ -d "$WORKSPACE_DIR" ]; then
  echo "Syncing workspace files..."
  rsync -avz \
    -e "ssh -i $SSH_KEY" \
    "$WORKSPACE_DIR/" \
    "root@$SERVER_IP:$REMOTE_CONFIG_DIR/workspace/"
  $SSH_CMD "rm -f $REMOTE_CONFIG_DIR/workspace/BOOTSTRAP.md 2>/dev/null" || true
  $SSH_CMD "chown -R 1000:1000 $REMOTE_CONFIG_DIR/workspace/ && chmod -R u+rw $REMOTE_CONFIG_DIR/workspace/"
fi

# --- GitHub SSH key + git config (optional) ---
if [ -d "$SCRIPT_DIR/ssh" ] && [ -f "$SCRIPT_DIR/gitconfig" ]; then
  echo "Syncing GitHub SSH key and git config..."
  $SSH_CMD "mkdir -p $REMOTE_CONFIG_DIR/.ssh && chmod 700 $REMOTE_CONFIG_DIR/.ssh"
  rsync -avz \
    -e "ssh -i $SSH_KEY" \
    "$SCRIPT_DIR/ssh/" \
    "root@$SERVER_IP:$REMOTE_CONFIG_DIR/.ssh/"
  rsync -avz \
    -e "ssh -i $SSH_KEY" \
    "$SCRIPT_DIR/gitconfig" \
    "root@$SERVER_IP:$REMOTE_CONFIG_DIR/.gitconfig"
  $SSH_CMD "chmod 600 $REMOTE_CONFIG_DIR/.ssh/github_ed25519 && chown -R 1000:1000 $REMOTE_CONFIG_DIR/.ssh && chown 1000:1000 $REMOTE_CONFIG_DIR/.gitconfig"
fi

# --- Ensure Tailscale HTTPS proxy is running ---
echo "Checking Tailscale HTTPS proxy..."
SERVE_STATUS=$($SSH_CMD "tailscale serve status 2>&1" || true)
if echo "$SERVE_STATUS" | grep -q "No serve config"; then
  echo "Starting Tailscale HTTPS proxy..."
  $SSH_CMD "tailscale serve --bg 18789"
else
  echo "Tailscale HTTPS proxy already running"
fi

# --- Restart ---
echo "Pulling latest image and restarting..."
$SSH_CMD "cd $REMOTE_COMPOSE_DIR && docker compose pull && docker compose up -d openclaw-gateway"

echo ""
echo "Done. Container status:"
$SSH_CMD "cd $REMOTE_COMPOSE_DIR && docker compose ps"
echo ""
TS_HOSTNAME=$($SSH_CMD "tailscale status --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin)[\"Self\"][\"DNSName\"].rstrip(\".\"))'" 2>/dev/null || echo "unknown")
echo "Web UI: https://$TS_HOSTNAME"
