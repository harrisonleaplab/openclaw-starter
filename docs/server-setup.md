# Server Setup Guide

> Disaster recovery / reproducible setup document.
> Infrastructure managed by Terraform in `infra/`.

## Prerequisites

- Hetzner Cloud account with API token
- SSH key pair at `~/.ssh/openclaw_ed25519`
- Terraform >= 1.5 (`brew install terraform`)
- Tailscale account (https://login.tailscale.com)
- API keys in `.env.local` (see `deploy/.env.example`)

## Quick Start

### 1. Generate SSH key (if needed)

```bash
mkdir -p ~/.ssh
ssh-keygen -t ed25519 -C "openclaw" -f ~/.ssh/openclaw_ed25519 -N ""
```

### 2. Get Hetzner API token

- Hetzner Cloud Console: https://console.hetzner.cloud
- Project > Security > API Tokens > Generate (Read/Write)
- Save to `infra/terraform.tfvars` as `hcloud_token = "..."`

### 3. Provision everything

```bash
cp infra/terraform.tfvars.example infra/terraform.tfvars
# Edit terraform.tfvars with your values

cd infra
terraform init
terraform apply
```

This creates:
- **SSH key** uploaded to Hetzner
- **Firewall** (SSH + Tailscale UDP only)
- **Server** CAX31 with cloud-init bootstrap

Cloud-init automatically installs:
- UFW firewall (SSH 22/tcp, Tailscale 41641/udp)
- Fail2Ban (SSH protection, 5 retries, 1hr ban)
- SSH hardening (password auth disabled)
- Docker
- Tailscale
- Unattended security upgrades

### 4. Wait for cloud-init to finish

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<IP> "cloud-init status --wait"
```

### 5. Connect Tailscale

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<IP> "tailscale up"
```

Follow the auth URL to join your tailnet.

### 6. Install OpenClaw (one-time)

SSH into the server and run the official setup:

```bash
cd /opt && git clone https://github.com/openclaw/openclaw.git openclaw-repo
cd openclaw-repo
OPENCLAW_IMAGE=ghcr.io/openclaw/openclaw:latest OPENCLAW_GATEWAY_BIND=lan ./docker-setup.sh
```

**What docker-setup.sh does:**
- Pulls the OpenClaw Docker image
- Creates config dir at `~/.openclaw/`
- Generates a gateway auth token
- Writes settings to `/opt/openclaw-repo/.env`
- Starts the `openclaw-gateway` container

**What it does NOT do:**
- Configure LLM providers or model routing (we overlay that)
- Pass custom env vars (API keys) into containers (we use a compose override)
- Set up HTTPS (we use Tailscale Serve)

### 7. Deploy config overlay

Create `.env.local` at project root with your API keys (see `deploy/.env.example`), then:

```bash
./deploy/deploy.sh <SERVER_IP>
```

### 8. Enable Tailscale HTTPS

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<IP> "tailscale serve --bg 18789"
```

The deploy script does this automatically on subsequent runs.

### 9. Pair your browser

Visit the Tailscale HTTPS URL, then approve the pairing request:

```bash
./deploy/ssh.sh <SERVER_IP>
cd /opt/openclaw-repo
docker compose run --rm openclaw-cli devices list
docker compose run --rm openclaw-cli devices approve <REQUEST_ID>
```

## SSH Access

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<SERVER_IP>
```

Add to `~/.ssh/config` for convenience:
```
Host openclaw
  HostName <SERVER_IP>
  User root
  IdentityFile ~/.ssh/openclaw_ed25519
```

## Security

- SSH: key-only auth, password disabled
- Firewall: only ports 22 (SSH) and 41641 (Tailscale) open
- Fail2Ban: 5 failed attempts > 1 hour ban
- No services exposed to public internet
- OpenClaw accessed via Tailscale HTTPS only

## Key Paths on Server

| Path | Purpose |
|------|---------|
| `/opt/openclaw-repo/` | Cloned OpenClaw repo with docker-compose.yml |
| `/opt/openclaw-repo/.env` | Docker Compose env vars (gateway token, API keys) |
| `/opt/openclaw-repo/docker-compose.override.yml` | Our override: passes API keys into containers |
| `/root/.openclaw/openclaw.json` | OpenClaw config (models, agents, gateway) |
| `/root/.openclaw/workspace/` | Agent workspace (personality, identity) |

## Tearing Down

```bash
cd infra
terraform destroy
```

## Gotchas

1. **Don't roll your own docker-compose.yml.** Use OpenClaw's official `docker-setup.sh`.
2. **The official compose doesn't pass custom env vars.** Use `docker-compose.override.yml`.
3. **Control UI requires HTTPS.** Use `tailscale serve` for auto-provisioned TLS.
4. **Browser device pairing is required.** Approve via CLI after first visit.
5. **Config merge, not replace.** The deploy script merges only our sections, preserving server-managed settings.
