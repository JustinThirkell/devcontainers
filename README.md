# devcontainers

Shared infrastructure for sandboxing autonomous AI agents (Claude Code, Cursor) in devcontainers. Protects the host machine while enabling zero-prompt autonomous operation.

---

## What This Is

A composable set of scripts and configurations that you copy into any repository to give it a secure, AI-ready devcontainer. The value is in the shared infrastructure — network firewall, Claude Code configuration, git identity management, and optional 1Password integration — not in prescribing what base image or runtime your repo uses.

Each repository controls its own `Dockerfile`. This repo provides the security plumbing and reference examples as starting points. Claude Code is installed via the [native installer](https://docs.anthropic.com/en/docs/claude-code/setup) — Node.js is not required unless your project needs it.

---

## Configuration

The devcontainer is configured through three independent axes. These compose freely — use any combination.

| Axis | Setting | Values | What it controls |
|------|---------|--------|-----------------|
| **Claude authentication** | `CLAUDE_AUTH_MODE` | `browser`, `api-key` | How Claude Code logs in |
| **SSH method** | `PROFILE` (via profile script) | Host agent forwarding or deploy key | How git authenticates to GitHub |
| **1Password** | `OP_SERVICE_ACCOUNT_TOKEN` | Present or absent | Enables deploy key retrieval and/or API key retrieval |

### Common Configurations

**Browser login + host SSH (simplest)**
```
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=browser
PROFILE=default
```
No 1Password needed. Claude prompts for browser login. Git uses your host SSH agent.

**Browser login + deploy key (Teams + SSH isolation)**
```
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=browser
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_...
```
Claude prompts for browser login (use your Teams/Enterprise account). Git uses a repo-scoped deploy key from 1Password. Best for orgs on Claude Teams who also want SSH isolation.

**API key + deploy key (full isolation)**
```
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=api-key
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_...
```
Claude authenticates via API key from 1Password. Git uses a deploy key from 1Password. Maximum isolation — no browser login, no host SSH.

### Which configuration should I use?

| Scenario | Configuration |
|----------|--------------|
| Team uses Claude for Teams/Enterprise subscriptions | Browser login + host SSH |
| Individual uses Anthropic Console API keys | API key + deploy key |
| Want simplest onboarding for new team members | Browser login + host SSH |
| Need automated/headless operation with API keys | API key + deploy key |
| Want SSH isolation but use Claude Teams | Browser login + deploy key |

> **Note:** Claude for Teams uses browser login, not API keys. The `apiKeyHelper` approach only works with Anthropic Console API keys. If your org is on Claude for Teams, use `CLAUDE_AUTH_MODE=browser`.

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
│   ├── profiles/
│   │   ├── default.sh              # Default profile — host SSH agent forwarding
│   │   └── justin.sh               # Example personal profile
│   ├── scripts/
│   │   ├── common.sh               # Logging utilities, config resolution
│   │   ├── setup-environment.sh    # Orchestrator for postStartCommand
│   │   ├── configure-git-user.sh   # Set git identity from config.local
│   │   ├── configure-git-ssh.sh    # Retrieve deploy key from 1Password, configure SSH
│   │   ├── configure-claude.sh     # Configure Claude settings (auth-mode-aware)
│   │   ├── post-create-command.sh  # Lifecycle: runs once after container creation
│   │   ├── post-attach-command.sh  # Lifecycle: runs on every attach (configures git user)
│   │   ├── install-dotfiles.sh     # [stub] Dotfiles installation
│   │   ├── github-ssh-key-retriever.sh
│   │   ├── claude-api-key-retriever.sh
│   │   └── op-service-account-token-retriever.sh
│   ├── settings/
│   │   ├── claude-settings.json    # Claude Code settings for autonomous operation
│   │   ├── gitconfig               # Shared git config (pull, delta, aliases)
│   │   └── .gitignore              # Gitignores config.local
│   ├── firewall/
│   │   ├── init-firewall-base.sh   # Base iptables rules
│   │   └── allowed-domains.txt     # Common allowed domains (1Password, Anthropic)
│   └── README.md                   # End-user configuration reference (copied into target repos)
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

### All Configurations

- **Docker** — running: `docker --version`
- **VS Code** or **Cursor** with Dev Containers extension

### 1Password Integration

Required when using deploy keys (via profile) or `CLAUDE_AUTH_MODE=api-key`.

- **1Password CLI** — authenticated: `op account list`
- **GitHub CLI** — authenticated: `gh auth status`
- **jq** — installed: `jq --version`

---

## Quick Start — Browser Login

### 1. Copy shared infrastructure into your repo

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

### 2. Create `config.local` (gitignored)

```bash
cat > /path/to/repo/.devcontainer/config.local << 'EOF'
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=browser
PROFILE=default
EOF
```

### 3. Open in VS Code -> "Reopen in Container"

Claude Code will prompt you to log in via browser on first use. Your login persists across container restarts (stored in a Docker volume).

---

## Quick Start — Browser Login + Deploy Key

For Claude Teams users who want SSH isolation.

### 1. Run 1Password setup for the deploy key

```bash
~/dev/cp/devcontainers/repo-init/op-vault.sh /path/to/repo
~/dev/cp/devcontainers/repo-init/op-service-account.sh /path/to/repo
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh /path/to/repo
```

### 2. Copy shared infrastructure

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

### 3. Create a profile that uses the deploy key

```bash
cp /path/to/repo/.devcontainer/profiles/default.sh /path/to/repo/.devcontainer/profiles/yourname.sh
```

Edit `yourname.sh` to call `configure-git-ssh.sh` (see `justin.sh` for an example). Commit it.

### 4. Create `config.local` (gitignored)

```bash
cat > /path/to/repo/.devcontainer/config.local << 'EOF'
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=browser
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
EOF
chmod 600 /path/to/repo/.devcontainer/config.local
```

### 5. Open in VS Code -> "Reopen in Container"

---

## Quick Start — Full 1Password Integration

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
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=api-key
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
EOF
chmod 600 /path/to/repo/.devcontainer/config.local
```

### 3. Open in VS Code -> "Reopen in Container"

---

## What ends up in your repo

```
.devcontainer/
├── Dockerfile                    # Defines the base image and tools, customized per repo
├── devcontainer.json             # Defines the devcontainer configuration, customized per repo
├── docker-compose.yml            # Optional — only for multi-service setups
├── init-firewall.sh              # Generated: base + common domains + stack-specific domains
├── claude-settings.json          # Controls how Claude Code operates in the devcontainer
├── gitconfig                     # Shared git config (pull, delta, aliases)
├── README.md                     # Configuration reference for developers
├── config.local                  # Created manually — git identity, auth mode, profile, optional OP token (gitignored)
├── profiles/                     # Per-user setup hooks
│   ├── default.sh
│   └── yourname.sh
└── scripts/                      # Shared runtime scripts
    ├── common.sh
    ├── setup-environment.sh
    ├── configure-git-user.sh
    ├── configure-git-ssh.sh
    ├── configure-claude.sh
    ├── post-create-command.sh
    ├── post-attach-command.sh
    ├── github-ssh-key-retriever.sh
    ├── claude-api-key-retriever.sh
    └── op-service-account-token-retriever.sh
```

---

## The `config.local` File

This is the per-user configuration file. It's gitignored and stays local to your machine.

```bash
# Required — git identity for commits made by the AI agent
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com

# How Claude Code authenticates: "browser" or "api-key"
CLAUDE_AUTH_MODE=browser

# Profile script to run (profiles/{PROFILE}.sh)
PROFILE=default

# Required when using 1Password (deploy keys via profile, or CLAUDE_AUTH_MODE=api-key):
# OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
```

| Key | Values | Description |
|-----|--------|-------------|
| `GIT_USER_NAME` | free text | Git commit author name. Required. |
| `GIT_USER_EMAIL` | email address | Git commit author email. Required. |
| `CLAUDE_AUTH_MODE` | `browser`, `api-key` | How Claude Code authenticates. `browser`: interactive OAuth login (Claude Pro/Max/Teams/Enterprise). `api-key`: key retrieved from 1Password. Default: `browser`. |
| `PROFILE` | `default`, `yourname` | Which profile script to run at container start (`profiles/{PROFILE}.sh`). Controls personal setup: SSH method, dotfiles, etc. Default: `default`. |
| `OP_SERVICE_ACCOUNT_TOKEN` | `ops_...` | 1Password service account token. Required when your configuration uses 1Password (deploy keys via profile, or `CLAUDE_AUTH_MODE=api-key`). |

If `config.local` is missing, defaults to `CLAUDE_AUTH_MODE=browser` and `PROFILE=default`.

---

## Container Startup

When you open the repo in VS Code and "Reopen in Container", three lifecycle hooks run:

**`postCreateCommand`** — runs once after the container is first created:
- `scripts/post-create-command.sh` — currently just logs success

**`postStartCommand`** — runs on every container start:
- `scripts/post-start-command.sh` — runs firewall setup and `setup-environment.sh`
- `setup-environment.sh` reads `config.local` and runs in sequence:
  1. **`configure-claude.sh`** — copies `claude-settings.json` to `~/.claude/settings.json`
     - `CLAUDE_AUTH_MODE=browser`: strips `apiKeyHelper` (Claude prompts for browser login)
     - `CLAUDE_AUTH_MODE=api-key`: keeps `apiKeyHelper` (1Password retrieves API key)
  2. **Profile script** — `profiles/${PROFILE}.sh` (defaults to `default.sh`)

**`postAttachCommand`** — runs on every VS Code attach (including reconnects):
- `scripts/post-attach-command.sh` — runs `configure-git-user.sh` to set git identity from `config.local`

### Debug Logging

All devcontainer scripts use shared logging from `common.sh`. Debug output is off by default. To enable:

**Option 1 — for the whole container session**
Add to your `devcontainer.json` under `containerEnv`:

```json
"containerEnv": {
  "DEVCONTAINER_DEBUG": "true"
}
```

**Option 2 — one-off when running a script**

```bash
DEVCONTAINER_DEBUG=true /workspace/.devcontainer/scripts/configure-claude.sh
```

---

## Personal vs Shared Setup

`.devcontainer/` is committed to the repo. Everyone on the team gets the same infrastructure. Personal configuration lives in one gitignored file:

- **`config.local`** — git identity, auth mode, profile, optional 1Password token

### The Profile Pattern

Set `PROFILE=yourname` in `config.local`. `setup-environment.sh` runs `profiles/yourname.sh` if it exists, otherwise falls back to `default.sh`.

Profile scripts are committed to the repo — visible, reviewable, no secrets.

### SSH: Agent Forwarding vs Deploy Key

By default (`PROFILE=default`), SSH agent forwarding from the host is active — no setup required, GitHub access just works.

To use a repo-scoped deploy key instead, use a profile that calls `configure-git-ssh.sh` and provide `OP_SERVICE_ACCOUNT_TOKEN` in `config.local`. This works with any `CLAUDE_AUTH_MODE` setting. The script automatically disables host SSH agent forwarding, so the agent can only use the deploy key.

### New Engineer Onboarding — Browser Login

```bash
# 1. Create config.local
cat > .devcontainer/config.local << 'EOF'
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=browser
PROFILE=default
EOF

# 2. Open in VS Code -> "Reopen in Container"
# 4. Run `claude` and log in via browser
```

### New Engineer Onboarding — With 1Password

```bash
# 1. Create profile script (commit it)
cp .devcontainer/profiles/default.sh .devcontainer/profiles/yourname.sh
# Edit it to call configure-git-ssh.sh, commit

# 2. Run 1Password setup scripts (from devcontainers repo):
~/dev/cp/devcontainers/repo-init/op-vault.sh
~/dev/cp/devcontainers/repo-init/op-service-account.sh
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh
~/dev/cp/devcontainers/repo-init/claude-api-key.sh    # only if using CLAUDE_AUTH_MODE=api-key

# 3. Create config.local with your OP token
cat > .devcontainer/config.local << 'EOF'
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
CLAUDE_AUTH_MODE=api-key
PROFILE=yourname
OP_SERVICE_ACCOUNT_TOKEN=ops_your_token_here
EOF
chmod 600 .devcontainer/config.local
```

---

## Security Model

### What's Protected

| Layer | Mechanism | What It Prevents |
|-------|-----------|-----------------:|
| **Container isolation** | Docker/OCI boundary | Access to host filesystem and processes |
| **Network firewall** | iptables default-deny | Exfiltration to arbitrary destinations |
| **Deploy keys** | Repo-scoped SSH keys (when profile uses `configure-git-ssh.sh`) | Pushing to repos other than the target |
| **1Password service accounts** | Vault-scoped, read-only | Credential theft beyond the vault |

### Why No Native Claude Code Sandboxing Inside Containers

Claude Code's `/sandbox` feature re-adds interactive permission prompts for every action — defeating autonomous operation. The container boundary + iptables firewall is the sandbox. Use native `/sandbox` on your host for interactive sessions.

### Threat Model

The primary threat is an autonomous AI agent with broad credentials. A compromised agent could exfiltrate data or make unauthorized changes. Each defense layer limits blast radius independently:

- **SSH agent forwarding** (default profile): agent has access to your host SSH keys. Firewall limits where it can connect.
- **Deploy keys** (profile with `configure-git-ssh.sh`): agent can only push to the target repo.
- **Browser login** (`CLAUDE_AUTH_MODE=browser`): agent authenticates as you to Claude.
- **API key** (`CLAUDE_AUTH_MODE=api-key`): agent uses a repo-specific key, billed to your Anthropic Console account.
- **Firewall**: always active regardless of configuration, default-deny to all non-whitelisted destinations.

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

### Monitoring Blocked Connections

The firewall logs every blocked outbound connection attempt to the kernel log with the prefix `FIREWALL-BLOCKED:`. To watch for blocked attempts in real time inside the container:

```bash
dmesg -w | grep "FIREWALL-BLOCKED"
```

Each log entry includes the destination IP, port, and UID of the process that attempted the connection. To identify the domain, reverse-lookup the IP:

```bash
dig +short -x <IP>
```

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
docker exec -u root -e DEVCONTAINER_DEBUG=true <container_id> /usr/local/bin/init-firewall.sh
```

If a previous failed run left the firewall in a locked-down state, the script resets policies to ACCEPT at the start to recover automatically.

### SSH authentication fails inside container

```bash
# Test connection
ssh -T git@github.com

# If fails, check:
ls -la ~/.ssh/id_ed25519_*             # key exists
cat ~/.ssh/config                       # github.com configured with deploy key
```

Re-run `configure-git-ssh.sh` with debug logging:
```bash
DEVCONTAINER_DEBUG=true /workspace/.devcontainer/scripts/configure-git-ssh.sh
```

### Claude API key not found (`CLAUDE_AUTH_MODE=api-key`)

Verify the 1Password item title matches: `Claude API Key {repo-name} {YYYYMMDD}`, in vault `Devcontainer {repo-name}`, with a field labeled `credential`.

### Claude browser login fails (`CLAUDE_AUTH_MODE=browser`)

If the firewall blocks Claude's auth flow, check that `claude.ai` and `auth.anthropic.com` are in your `init-firewall.sh` domain list. Regenerate the firewall script if needed.

### Git identity missing

`configure-git-user.sh` prints a clear error if `GIT_USER_NAME` or `GIT_USER_EMAIL` are missing from `config.local`. Add them:

```bash
GIT_USER_NAME=Claude (for Your Name)
GIT_USER_EMAIL=you+claude@example.com
```

### config.local missing

If `config.local` is missing, the container defaults to `CLAUDE_AUTH_MODE=browser` with the default profile, but git identity will not be configured. Always create `config.local` with at least `GIT_USER_NAME` and `GIT_USER_EMAIL`.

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

Edit files in `devcontainer/scripts/` or `devcontainer/profiles/`, then re-run `init-devcontainer.sh` for each affected repo:

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

Pass `-yolo` to overwrite without backup.
