#!/bin/bash
# Open SSH tunnel to OpenClaw web UI
# Usage: ./tunnel.sh <server_ip>
# Then open http://localhost:18789 in your browser
#
# NOTE: Prefer Tailscale HTTPS (tailscale serve) instead if available.
# This tunnel is a fallback for when Tailscale Serve isn't set up.

SERVER_IP="${1:?Usage: ./tunnel.sh <server_ip>}"
SSH_KEY="${OPENCLAW_SSH_KEY:-$HOME/.ssh/openclaw_ed25519}"

echo "Tunneling OpenClaw UI to http://localhost:18789"
echo "Press Ctrl+C to stop"
ssh -N -L 18789:127.0.0.1:18789 -i "$SSH_KEY" "root@$SERVER_IP"
