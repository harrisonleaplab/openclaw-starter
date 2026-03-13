# Production Commands

All commands run from your local machine in the project root.

## Deploy

```bash
./deploy/deploy.sh <SERVER_IP>
```

Pushes secrets from `.env.local`, syncs model config overlay, ensures Tailscale HTTPS proxy is running, pulls latest image, restarts gateway.

## Status

```bash
./deploy/status.sh <SERVER_IP>
```

Shows container status (running, health, uptime).

## Logs

```bash
./deploy/logs.sh <SERVER_IP>                    # all containers
./deploy/logs.sh <SERVER_IP> openclaw-gateway   # gateway only
```

Shows last 50 lines of logs.

## SSH

```bash
./deploy/ssh.sh <SERVER_IP>
```

Drops you into the server shell.

## Web UI

```bash
# Preferred: Tailscale HTTPS (requires Tailscale Serve enabled)
# Your Tailscale hostname is shown at the end of deploy.sh output

# Fallback: SSH tunnel
./deploy/tunnel.sh <SERVER_IP>
open http://localhost:18789
```

## Device Pairing

When a new browser visits the UI for the first time:

```bash
./deploy/ssh.sh <SERVER_IP>
cd /opt/openclaw-repo
docker compose run --rm openclaw-cli devices list      # find the pending request
docker compose run --rm openclaw-cli devices approve <REQUEST_ID>
```

## Infrastructure (Terraform)

```bash
cd infra
terraform plan     # preview changes
terraform apply    # apply changes
terraform destroy  # tear everything down
```

## Useful Docker commands (via SSH)

```bash
./deploy/ssh.sh <SERVER_IP>
cd /opt/openclaw-repo

# Restart gateway
docker compose restart openclaw-gateway

# Full restart
docker compose down && docker compose up -d openclaw-gateway

# Watch logs live
docker compose logs -f openclaw-gateway

# Check resource usage
docker stats

# Add Telegram channel
docker compose run --rm openclaw-cli channels add --channel telegram --token <BOT_TOKEN>
```
