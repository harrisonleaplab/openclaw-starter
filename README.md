# OpenClaw Starter

Template for deploying an autonomous AI agent on [OpenClaw](https://openclaw.ai) with a Hetzner VPS.

## What's Included

```
├── deploy/                 # Deployment config
│   ├── deploy.sh           # Main deploy script
│   ├── openclaw.json       # Model config overlay
│   ├── docker-compose.override.yml
│   ├── .env.example        # Required env vars
│   └── *.sh                # Ops scripts (status, logs, ssh, tunnel)
├── workspace/              # Agent identity (synced to container)
│   ├── SOUL.md             # Personality, beliefs, boundaries
│   ├── IDENTITY.md         # Name and vibe
│   ├── USER.md             # User profiles
│   └── AGENTS.md           # Operating instructions
├── infra/                  # Terraform (Hetzner VPS provisioning)
│   ├── main.tf
│   ├── cloud-init.yml
│   └── terraform.tfvars.example
├── docs/
│   ├── server-setup.md     # Server setup guide
│   ├── openclaw-setup-checklist.md  # What accounts you need
│   └── PRODUCTION_COMMANDS.md       # Common ops commands
└── CLAUDE.md               # Instructions for Claude Code
```

## Quick Start

### 1. Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) (`brew install terraform`)
- A [Hetzner Cloud](https://hetzner.com/cloud) account with an API token
- At least one LLM API key (see `docs/openclaw-setup-checklist.md`)

### 2. Generate SSH key

```bash
mkdir -p ~/.ssh
ssh-keygen -t ed25519 -C "openclaw" -f ~/.ssh/openclaw_ed25519 -N ""
```

### 3. Provision the server

```bash
cp infra/terraform.tfvars.example infra/terraform.tfvars
# Edit terraform.tfvars with your Hetzner API token

cd infra
terraform init
terraform apply
```

### 4. Wait for cloud-init and connect Tailscale

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<SERVER_IP> "cloud-init status --wait"
ssh -i ~/.ssh/openclaw_ed25519 root@<SERVER_IP> "tailscale up"
```

### 5. Create secrets on the server

```bash
ssh -i ~/.ssh/openclaw_ed25519 root@<SERVER_IP>
mkdir -p /opt/openclaw-repo
# Create .env with your API keys (see deploy/.env.example)
```

### 6. Customize your agent

Edit the files in `workspace/` to define your agent's personality, then deploy:

```bash
./deploy/deploy.sh <SERVER_IP>
```

## Estimated Monthly Costs

| Item | Cost |
|------|------|
| VPS (Hetzner CAX31) | ~$14/mo |
| LLM APIs | $0-22/mo |
| Tailscale | $0 |
| **Total** | **~$14-36/mo** |

See `docs/openclaw-setup-checklist.md` for the full breakdown.
