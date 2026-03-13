#!/bin/bash
# Check OpenClaw container status
# Usage: ./status.sh <server_ip>

SERVER_IP="${1:?Usage: ./status.sh <server_ip>}"
SSH_KEY="${OPENCLAW_SSH_KEY:-$HOME/.ssh/openclaw_ed25519}"

ssh -i "$SSH_KEY" "root@$SERVER_IP" "cd /opt/openclaw-repo && docker compose ps"
