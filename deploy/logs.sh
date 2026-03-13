#!/bin/bash
# View OpenClaw logs
# Usage: ./logs.sh <server_ip> [container]
# Examples: ./logs.sh 1.2.3.4 openclaw-gateway | ./logs.sh 1.2.3.4 (all)

SERVER_IP="${1:?Usage: ./logs.sh <server_ip> [container]}"
CONTAINER="${2:-}"
SSH_KEY="${OPENCLAW_SSH_KEY:-$HOME/.ssh/openclaw_ed25519}"

ssh -i "$SSH_KEY" "root@$SERVER_IP" "cd /opt/openclaw-repo && docker compose logs --tail=50 $CONTAINER"
