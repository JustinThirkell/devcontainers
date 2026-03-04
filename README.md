# devcontainers

Shared infrastructure for sandboxing autonomous AI agents (Claude Code, Cursor) in devcontainers. Protects the host machine while enabling zero-prompt autonomous operation.

---

## What This Is

A composable set of scripts and configurations that you copy into any repository to give it a secure, AI-ready devcontainer. The value is in the shared infrastructure — network firewall, Claude Code configuration, git identity management, and optional 1Password integration — not in prescribing what base image or runtime your repo uses.

Each repository controls its own `Dockerfile`. This repo provides the security plumbing and reference examples as starting points. Claude Code is installed via the [native installer](https://docs.anthropic.com/en/docs/claude-code/setup) — Node.js is not required unless your project needs it.

---

## Choosing a Mode

This repo supports two modes of operation, configured per-user via a `config.local` file.

### Standard Mode

- **Claude authentication:** Interactive browser login (works with Claude Pro, Max, Teams, Enterprise)
- **SSH:** Host SSH agent forwarding (VS Code handles this automatically)
- **1Password:** Not required
- **Best for:** Teams onboarding to devcontainers, Claude for Teams subscribers

### Locked-Down Mode

- **Claude authentication:** API key retrieved from 1Password via `apiKeyHelper`
- **SSH:** Repo-scoped deploy key retrieved from 1Password
- **1Password:** Required — service account, vault, deploy key, and API key
- **Best for:** Maximum isolation, API key billing (Anthropic Console), automated CI

### Which mode should I use?

| Scenario | Mode |
|----------|------|
| Team uses Claude for Teams/Enterprise subscriptions | Standard |
| Individual uses Anthropic Console API keys | Locked-down |
| Want simplest onboarding for new team members | Standard |
| Need automated/headless operation with API keys | Locked-down |
| Want to restrict agent to deploy key (no host SSH) | Locked-down |

> **Note:** Claude for Teams uses browser login, not API keys. The `apiKeyHelper` approach only works with Anthropic Console API keys. If your org is on Claude for Teams, use standard mode.

---

## Repository Structure

```
devcontainers/
├── repo-init/                      # Host-run scripts — one-time setup per repo
│   ├── op-vault.sh                 # Create 1Password vault for a repo
│   ├── op-service-account.sh       # Create 1Password service account
│   ├── github-deploy-key.sh        # Create scoped GitHub deploy key
│   ├── claude-api-key.sh           # Store Claude API key in 1Password
│   ├── init-devcontainer.sh        # Copy shared infrastructure into target repo
│   └── all-in-one.sh               # Run all setup steps in sequence
│
├── devcontainer/                   # Shared infrastructure — copied into each repo
│   ├── scripts/
│   │   ├── common.sh               # Logging utilities, mode detection
│   │   ├── setup-environment.sh    # Orchestrator for postStartCommand
│   │   ├── configure-git-user.sh   # Set git identity from gitconfig.personal
│   │   ├── configure-git-ssh.sh    # Retrieve deploy key from 1Password, configure SSH
│   │   ├── configure-claude.sh     # Configure Claude settings (mode-aware)
│   │   ├── install-dotfiles.sh     # [stub] Dotfiles installation
│   │   ├── github-ssh-key-retriever.sh
│   │   ├── claude-api-key-retriever.sh
│   │   ├── op-service-account-token-retriever.sh
│   │   └── profiles/
│   │       ├── default.sh          # Default profile — host SSH agent forwarding
│   │       └── justin.sh           # Example personal profile
│   ├── settings/
│   │   ├── claude-settings.json    # Claude Code settings for autonomous operation
│   │   ├── gitconfig               # Shared git config (includes gitconfig.personal via [include])
│   │   └── .gitignore              # Gitignores config.local, gitconfig.personal
│   └── firewall/
│       ├── init-firewall-base.sh   # Base iptables rules
│       └── allowed-domains.txt     # Common allowed domains (1Password, Anthropic)
│
└── examples/                        # Reference Dockerfiles — starting points only
    ├── README.md
    ├── minimal/                     # debian:bookworm-slim
    ├── node/                        # node:24
    ├── dotnet/                      # mcr.microsoft.com/dotnet/sdk:10.0
    ├── node-dotnet/                 # dotnet/sdk:10.0 + Node + Docker Compose
    └── python/                      # python:3.11-slim
```

---

## Prerequisites

### Both Modes

- **Docker** — running: `docker --version`
- **VS Code** or **Cursor** with Dev Containers extension

### Locked-Down Mode Only

- **1Password CLI** — authenticated: `op account list`
- **GitHub CLI** — authenticated: `gh auth status`
- **jq** — installed: `jq --version`

---

## Quick Start — Standard Mode

### 1. Copy shared infrastructure into your repo

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

### 2. Create `config.local` (gitignored)

```bash
cat > /path/to/repo/.devcontainer/config.local << 'EOF'
MODE=standard
PROFILE=default
EOF
```

### 3. Create `gitconfig.personal` (gitignored)

```bash
cat > /path/to/repo/.devcontainer/gitconfig.personal << 'EOF'
[user]
    name = Claude
    email = you+claude@example.com
EOF
```

### 4. Open in VS Code → "Reopen in Container"

Claude Code will prompt you to log in via browser on first use. Your login persists across container restarts (stored in a Docker volume).

---

## Quick Start — Locked-Down Mode

### 1. Run the all-in-one setup

```bash
~/dev/cp/devcontainers/repo-init/all-in-one.sh /path/to/repo [example-name]
```

This runs five steps:

1. **`op-vault.sh`** — Creates `Devcontainer {repo-name}` vault in 1Password
2. **`op-service-account.sh`** — Creates a read-only service account scoped to that vault
3. **`github-deploy-key.sh`** — Generates SSH key in 1Password, uploads as GitHub deploy key
4. **`claude-api-key.sh`** — Prompts you to paste a Claude API key from console.anthropic.com
5. **`init-devcontainer.sh`** — Copies shared infrastructure into `.devcontainer/`

### 2. Create `config.local` (gitignored)

Retrieve your service account token from 1Password and create:

```bash
cat > /path/to/repo/.devcontainer/config.local << 'EOF'
MODE=locked-down
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
EOF
chmod 600 /path/to/repo/.devcontainer/config.local
```

### 3. Create `gitconfig.personal` (gitignored)

```bash
cat > /path/to/repo/.devcontainer/gitconfig.personal << 'EOF'
[user]
    name = Claude
    email = you+claude@example.com
EOF
```

### 4. (Optional) Disable SSH agent forwarding

To prevent the AI agent from accessing your host SSH keyring, set in your host `~/.zshrc`:

```bash
export DEVCONTAINER_USE_GITHUB_DEPLOY_KEY=true
```

This overrides `SSH_AUTH_SOCK` inside the container, forcing all SSH operations through the deploy key.

### 5. Open in VS Code → "Reopen in Container"

---

## What ends up in your repo

```
.devcontainer/
├── Dockerfile                    # Defines the base image and tools, customized per repo
├── devcontainer.json             # Defines the devcontainer configuration, customized per repo
├── docker-compose.yml            # Optional — only for multi-service setups
├── init-firewall.sh              # Generated: base + common domains + stack-specific domains
├── claude-settings.json          # Controls how Claude Code operates in the devcontainer
├── gitconfig                     # Shared git config, references gitconfig.personal
├── config.local                  # Created manually — mode, profile, optional OP token (gitignored)
├── gitconfig.personal            # Created manually — your git identity (gitignored)
└── scripts/                      # Copied from devcontainer/scripts/ — shared runtime scripts
    ├── common.sh
    ├── setup-environment.sh
    ├── configure-git-user.sh
    ├── configure-git-ssh.sh
    ├── configure-claude.sh
    ├── github-ssh-key-retriever.sh
    ├── claude-api-key-retriever.sh
    ├── op-service-account-token-retriever.sh
    └── profiles/
        ├── default.sh
        └── yourname.sh
```

---

## The `config.local` File

This is the per-user configuration file. It's gitignored and stays local to your machine.

```bash
# MODE: "standard" or "locked-down"
MODE=standard

# Profile script to run (scripts/profiles/{PROFILE}.sh)
PROFILE=default

# Only for locked-down mode:
# OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
```

| Key | Values | Description |
|-----|--------|-------------|
| `MODE` | `standard`, `locked-down` | Controls Claude auth and SSH behavior |
| `PROFILE` | `default`, `yourname` | Which profile script to run at container start |
| `OP_SERVICE_ACCOUNT_TOKEN` | `ops_...` | 1Password service account token (locked-down only) |

If `config.local` is missing, defaults to `MODE=standard` and `PROFILE=default`.

---

## Container Startup

When you open the repo in VS Code and "Reopen in Container", `postStartCommand` runs:

```bash
sudo /usr/local/bin/init-firewall.sh > /tmp/firewall-setup.log 2>&1 && \
/workspace/.devcontainer/scripts/setup-environment.sh
```

`setup-environment.sh` reads `config.local` and runs in sequence:

1. **`configure-git-user.sh`** — validates `gitconfig.personal`, writes `~/.gitconfig`
2. **`configure-claude.sh`** — copies `claude-settings.json` to `~/.claude/settings.json`
   - Standard mode: strips `apiKeyHelper` (Claude prompts for browser login)
   - Locked-down mode: keeps `apiKeyHelper` (1Password retrieves API key)
3. **Profile script** — `scripts/profiles/${PROFILE}.sh` (defaults to `default.sh`)

### Debug Logging

All devcontainer scripts use shared logging from `common.sh`. Debug output is off by default. To enable:

**Option 1 — for the whole container session**
Add to your `devcontainer.json` under `containerEnv`:

```json
"containerEnv": {
  "DEBUG_DEVCONTAINER": "true"
}
```

**Option 2 — one-off when running a script**

```bash
DEBUG_DEVCONTAINER=true /workspace/.devcontainer/scripts/configure-claude.sh
```

---

## Personal vs Shared Setup

`.devcontainer/` is committed to the repo. Everyone on the team gets the same infrastructure. Personal configuration lives in two gitignored files:

- **`config.local`** — mode, profile, optional 1Password token
- **`gitconfig.personal`** — git name and email

### The Profile Pattern

Set `PROFILE=yourname` in `config.local`. `setup-environment.sh` runs `scripts/profiles/yourname.sh` if it exists, otherwise falls back to `default.sh`.

Profile scripts are committed to the repo — visible, reviewable, no secrets.

### SSH: Agent Forwarding vs Deploy Key

By default (standard mode), SSH agent forwarding from the host is active — no setup required, GitHub access just works.

To use a repo-scoped deploy key instead (locked-down mode):

1. Set `PROFILE` to your personal profile in `config.local` (your profile script should call `configure-git-ssh.sh`)
2. Optionally set `DEVCONTAINER_USE_GITHUB_DEPLOY_KEY=true` in host `~/.zshrc` to disable SSH agent forwarding at the container level

### New Engineer Onboarding — Standard Mode

```bash
# 1. Create config.local
cat > .devcontainer/config.local << 'EOF'
MODE=standard
PROFILE=default
EOF

# 2. Create gitconfig.personal
cat > .devcontainer/gitconfig.personal << 'EOF'
[user]
    name = Claude
    email = you+claude@example.com
EOF

# 3. Open in VS Code → "Reopen in Container"
# 4. Run `claude` and log in via browser
```

### New Engineer Onboarding — Locked-Down Mode

```bash
# 1. Create profile script (commit it)
cp .devcontainer/scripts/profiles/default.sh .devcontainer/scripts/profiles/yourname.sh
# Edit it to call configure-git-ssh.sh, commit

# 2. Run 1Password setup scripts (from devcontainers repo):
~/dev/cp/devcontainers/repo-init/op-vault.sh
~/dev/cp/devcontainers/repo-init/op-service-account.sh
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh
~/dev/cp/devcontainers/repo-init/claude-api-key.sh

# 3. Create config.local with your OP token
cat > .devcontainer/config.local << 'EOF'
MODE=locked-down
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
EOF
chmod 600 .devcontainer/config.local

# 4. Create gitconfig.personal
cat > .devcontainer/gitconfig.personal << 'EOF'
[user]
    name = Claude
    email = you+claude@example.com
EOF

# 5. Set DEVCONTAINER_USE_GITHUB_DEPLOY_KEY=true in ~/.zshrc (optional, for SSH isolation)
```

---

## Security Model

### What's Protected

| Layer | Mechanism | What It Prevents |
|-------|-----------|-----------------|
| **Container isolation** | Docker/OCI boundary | Access to host filesystem and processes |
| **Network firewall** | iptables default-deny | Exfiltration to arbitrary destinations |
| **Deploy keys** | Repo-scoped SSH keys (locked-down) | Pushing to repos other than the target |
| **1Password service accounts** | Vault-scoped, read-only (locked-down) | Credential theft beyond the vault |

### Why No Native Claude Code Sandboxing Inside Containers

Claude Code's `/sandbox` feature re-adds interactive permission prompts for every action — defeating autonomous operation. The container boundary + iptables firewall is the sandbox. Use native `/sandbox` on your host for interactive sessions.

### Threat Model

The primary threat is an autonomous AI agent with broad credentials. A compromised agent could exfiltrate data or make unauthorized changes. Each defense layer limits blast radius independently.

In standard mode, the agent has access to your host SSH keys (via agent forwarding) and authenticates as you to Claude. The firewall is the primary defense.

In locked-down mode, the agent only has access to a repo-scoped deploy key and a repo-specific API key, providing additional credential isolation.

### Known Limitations

- The firewall cannot prevent exfiltration via allowed domains (e.g., a package sending data to `api.github.com`). Keep the domain list minimal.
- Only use with repos you control or trust. Do not use with third-party repos of unknown provenance.

---

## Network Firewall

### How It's Generated

`init-devcontainer.sh` generates `.devcontainer/init-firewall.sh` by composing:
1. `devcontainer/firewall/init-firewall-base.sh` — iptables logic and GitHub IP handling
2. `devcontainer/firewall/allowed-domains.txt` — always allowed: `my.1password.com`, `api.anthropic.com`, `claude.ai`, `auth.anthropic.com`
3. `examples/<name>/firewall-allowed-domains.txt` — stack-specific (npm, nuget, pypi, etc.)

The resulting script is self-contained — it doesn't reference this repo at runtime.

### GitHub Access

GitHub is handled via `api.github.com/meta` CIDRs (more reliable than DNS for GitHub's CDN), with two purpose-specific ipsets. IPv6 ranges are filtered out (only IPv4 is used):

| ipset | Ranges | Port | Purpose |
|-------|--------|------|---------|
| `github-api` | `.api` | 443 only | `gh` CLI |
| `github-git` | `.git` | 22 only | Git SSH push/pull |

The `.web` ranges (`github.com` HTTPS) are excluded — not needed for devcontainer operations.

### Adding Custom Domains

Edit `.devcontainer/init-firewall.sh` in your repo directly and commit.

---

## Naming Conventions

| Resource | Pattern | Example |
|----------|---------|---------|
| 1Password Vault | `Devcontainer {repo-name}` | `Devcontainer my-repo` |
| Service Account | `Devcontainer {repo-name} {YYYYMMDD}` | `Devcontainer my-repo 20260217` |
| Service Account Token | `1Password Service Account Devcontainer {repo-name} {YYYYMMDD}` | |
| GitHub Deploy Key | `GitHub SSH Key {repo-name} {YYYYMMDD}` | |
| Claude API Key | `Claude API Key {repo-name} {YYYYMMDD}` | |

Service account tokens are stored in the `Private` vault. All other secrets go in the repo's dedicated vault.

---

## Troubleshooting

### Script fails to detect repository name

Scripts determine repo name from `git remote origin`. Make sure you're in a git repo with a GitHub remote: `git remote -v`.

### GitHub deploy key upload fails

Verify `gh auth status` and that you have admin access to the repo: `gh api repos/OWNER/REPO`.

### 1Password operations fail

Verify `op account list` shows your authenticated account. Check you have permissions to create vaults and service accounts.

### Container doesn't start — firewall setup failed

Check the firewall log inside the container:
```bash
# Find the container
docker ps -a --filter label=devcontainer.local_folder=/path/to/repo

# Check the log
docker exec <container_id> cat /tmp/firewall-setup.log
```

If the log only shows "Starting firewall configuration..." and nothing else, re-run with debug logging to see the exact failure:
```bash
docker exec -u root -e DEBUG_DEVCONTAINER=true <container_id> /usr/local/bin/init-firewall.sh
```

If a previous failed run left the firewall in a locked-down state, the script resets policies to ACCEPT at the start to recover automatically.

### SSH authentication fails inside container

```bash
# Test connection (replace repo-name)
ssh -T git@github.com-repo-name

# If fails, check:
ls -la ~/.ssh/id_ed25519_repo-name     # key exists
cat ~/.ssh/config                       # host alias configured
```

Re-run `configure-git-ssh.sh` with debug logging:
```bash
DEBUG_DEVCONTAINER=true /workspace/.devcontainer/scripts/configure-git-ssh.sh
```

### Claude API key not found (locked-down mode)

Verify the 1Password item title matches: `Claude API Key {repo-name} {YYYYMMDD}`, in vault `Devcontainer {repo-name}`, with a field labeled `credential`.

### Claude browser login fails (standard mode)

If the firewall blocks Claude's auth flow, check that `claude.ai` and `auth.anthropic.com` are in your `init-firewall.sh` domain list. Regenerate the firewall script if needed.

### gitconfig.personal missing or incomplete

`configure-git-user.sh` prints a clear error with the required format. Create the file:

```ini
[user]
    name = Claude (for Justin Thirkell)
    email = justin+claude@carepatron.com
```

### config.local missing

If `config.local` is missing, the container defaults to standard mode with the default profile. Create it if you need locked-down mode or a custom profile.

---

## Maintenance

### Rotating Keys

```bash
# New deploy key
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh /path/to/repo

# New Claude API key
~/dev/cp/devcontainers/repo-init/claude-api-key.sh /path/to/repo
```

### Updating Shared Scripts

Edit files in `devcontainer/scripts/`, then re-run `init-devcontainer.sh` for each affected repo:

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

Pass `-yolo` to overwrite without backup.
