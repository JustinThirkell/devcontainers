# devcontainers

Shared infrastructure for sandboxing autonomous AI agents (Claude Code, Cursor) in devcontainers. Protects the host machine while enabling zero-prompt autonomous operation.

---

## What This Is

A composable set of scripts and configurations that you copy into any repository to give it a secure, AI-ready devcontainer. The value is in the shared infrastructure — 1Password integration, GitHub SSH deploy keys, Claude Code configuration, and a default-deny network firewall — not in prescribing what base image or runtime your repo uses.

Each repository controls its own `Dockerfile`. This repo provides the security plumbing and reference examples as starting points.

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
│   │   ├── common.sh               # Logging utilities
│   │   ├── setup-environment.sh    # Orchestrator for postStartCommand
│   │   ├── configure-git-user.sh   # Set git identity from gitconfig.personal
│   │   ├── configure-git-ssh.sh    # Retrieve deploy key from 1Password, configure SSH
│   │   ├── configure-claude.sh     # Retrieve Claude API key, write settings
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
│   │   └── .gitignore              # Gitignores .op-service-account-token, gitconfig.personal
│   └── firewall/
│       ├── init-firewall-base.sh   # Base iptables rules
│       └── allowed-domains.txt     # Common allowed domains (1Password, Anthropic)
│
└── examples/                        # Reference Dockerfiles — starting points only
    ├── README.md
    ├── minimal/                     # debian:bookworm-slim
    ├── node/                        # node:20
    ├── dotnet/                      # mcr.microsoft.com/dotnet/sdk:10.0
    ├── node-dotnet/                 # dotnet/sdk:10.0 + Node + Docker Compose
    └── python/                      # python:3.11-slim
```

---

## Prerequisites

Before running any setup scripts, ensure you have:

- **1Password CLI** — authenticated: `op account list`
- **GitHub CLI** — authenticated: `gh auth status`
- **Docker** — running: `docker --version`
- **jq** — installed: `jq --version`

---

## Initialising an existing repo with a devcontainer

### Quick Start

```bash
~/dev/cp/devcontainers/repo-init/all-in-one.sh /path/to/repo [example-name]
```

Examples:
```bash
~/dev/cp/devcontainers/repo-init/all-in-one.sh ~/dev/my-app node
~/dev/cp/devcontainers/repo-init/all-in-one.sh ~/dev/cp/CarePatron-App node-dotnet
~/dev/cp/devcontainers/repo-init/all-in-one.sh ~/dev/my-unusual-stack   # no example — infra only
```

Available examples: `minimal`, `node`, `dotnet`, `node-dotnet`, `python`

### What the Script Does

`all-in-one.sh` runs five steps in sequence:

1. **`op-vault.sh`** — Creates `Devcontainer {repo-name}` vault in 1Password (idempotent)
2. **`op-service-account.sh`** — Creates a read-only 1Password service account scoped to that vault; stores token in `Private` vault
3. **`github-deploy-key.sh`** — Generates an SSH key in 1Password, uploads public key as GitHub deploy key
4. **`claude-api-key.sh`** — Interactive: prompts you to create a key at console.anthropic.com and paste it; stores in the vault
5. **`init-devcontainer.sh`** — Copies shared infrastructure into `.devcontainer/`; generates `init-firewall.sh`; optionally copies example files

### Step-by-Step (if you need more control)

#### Step 1: Create 1Password vault

```bash
cd ~/dev/repo-name
~/dev/cp/devcontainers/repo-init/op-vault.sh
```

Creates `Devcontainer {repo-name}` in 1Password. Idempotent — safe to re-run.

#### Step 2: Create service account

```bash
~/dev/cp/devcontainers/repo-init/op-service-account.sh
```

Creates a service account with read-only access to the repo vault. Token is stored in your `Private` vault as `1Password Service Account Devcontainer {repo-name} {YYYYMMDD}`.

#### Step 3: Create GitHub deploy key

```bash
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh
```

Generates an Ed25519 SSH key in 1Password, uploads the public key to the GitHub repo as a deploy key, stores the private key in the repo vault as `GitHub SSH Key {repo-name} {YYYYMMDD}`.

#### Step 4: Store Claude API key

```bash
~/dev/cp/devcontainers/repo-init/claude-api-key.sh
```

Interactive. The script will:
1. Copy the key name (`{repo-name} {YYYYMMDD}`) to your clipboard
2. Prompt you to paste the API key

Go to [console.anthropic.com](https://console.anthropic.com) → API Keys → Create Key, use the clipboard name, paste the key when prompted. Stored as `Claude API Key {repo-name} {YYYYMMDD}` in the repo vault.

#### Step 5: Initialize devcontainer

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh ~/dev/repo-name [example-name]
```

Copies shared infrastructure into `.devcontainer/` and generates the firewall script. Pass an example name to also get example Dockerfile and devcontainer.json to use as starting points.

Pass `-yolo` to overwrite existing files without backup.

---

## What ends up in your repo

```
.devcontainer/
├── Dockerfile                    # Defines the base image and tools to install, customized per repo
├── devcontainer.json             # Defines the devcontainer configuration, customized per repo
├── docker-compose.yml            # Optional — only for multi-service setups (node-dotnet example)
├── init-firewall.sh              # Generated: base + common domains + stack-specific domains
├── claude-settings.json          # From devcontainer/settings/ - controls how Claude Code operates within the devcontainer
├── gitconfig                     # From devcontainer/settings/ — controls general git configuration for Claude (or any other AI agent) operating in the devcontainer, references gitconfig.personal
├── gitconfig.personal            # Created manually - contains [user] name + email 
├── .gitignore                    # Gitignores .op-service-account-token and gitconfig.personal
├── .op-service-account-token     # 1Password service account token used to look up Claude and GitHub API keys
└── scripts/                      # Copied from devcontainer/scripts/ - shared runtime scripts
    ├── common.sh
    ├── setup-environment.sh
    ├── configure-git-user.sh
    ├── configure-git-ssh.sh
    ├── configure-claude.sh
    ├── github-ssh-key-retriever.sh
    ├── claude-api-key-retriever.sh
    └── profiles/
        └── default.sh
        └── justin.sh
        └── someone-else.sh
```

If an example was requested, you'll also get `Dockerfile`, `devcontainer.json` and `docker-compose.yml` (pre-populated, to be customized).

### Create `gitconfig.personal`

This file must be created manually — it's gitignored and stays local to your machine:

```ini
[user]
    name = Claude
    email = you+claude@carepatron.com
```

`configure-git-user.sh` fails fast with a clear error if this file is missing or has empty `name`/`email`.

---

## Container startup

When you open the repo in VS Code and "Reopen in Container", `postStartCommand` runs:

```bash
sudo /usr/local/bin/init-firewall.sh > /tmp/firewall-setup.log 2>&1 && \
/workspace/.devcontainer/scripts/setup-environment.sh
```

`setup-environment.sh` runs in sequence:
1. **`configure-git-user.sh`** — validates `gitconfig.personal`, writes `~/.gitconfig`
2. **`configure-claude.sh`** — retrieves Claude API key from 1Password, writes `~/.claude/settings.json`
3. **Profile script** — `scripts/profiles/${DEVCONTAINER_PROFILE}.sh` (defaults to `default.sh`)

### Debug logging

All devcontainer scripts (including the firewall) use shared logging from `common.sh`. Debug output is off by default. To enable it:

**Option 1 — for the whole container session**  
Add to your `devcontainer.json` under `containerEnv`:

```json
"containerEnv": {
  "DEBUG_DEVCONTAINER": "true"
}
```

Then rebuild the container. You’ll see `[DEBUG]` lines from `setup-environment.sh`, `configure-git-user.sh`, `configure-claude.sh`, the profile script, and (if it sources `common.sh`) the firewall.

**Option 2 — one-off when running a script**  
From inside the container:

```bash
DEBUG_DEVCONTAINER=true /workspace/.devcontainer/scripts/configure-git-ssh.sh
```

---

## Personal vs Shared Setup

`.devcontainer/` is committed to the repo. Everyone on the team gets the same infrastructure. Personal tooling (1Password, SSH, dotfiles) runs via profile scripts.

### The Profile Pattern

Add to your host `~/.zshrc`:

```bash
export DEVCONTAINER_PROFILE=yourname
```

`devcontainer.json` passes this into the container via `containerEnv`. `setup-environment.sh` runs `scripts/profiles/yourname.sh` if it exists, otherwise falls back to `default.sh`.

Profile scripts are committed to the repo — visible, reviewable, no secrets.

### SSH: Agent Forwarding vs Deploy Key

By default, SSH agent forwarding from the host is active — no setup required, GitHub access just works.

To use a repo-scoped deploy key instead (prevents the AI from accessing your full SSH keyring):

```bash
# In host ~/.zshrc:
export DEVCONTAINER_USE_GITHUB_DEPLOY_KEY=true
```

When set, `devcontainer.json` overrides `SSH_AUTH_SOCK` with an invalid path (silently disabling agent forwarding). Your profile script is then responsible for calling `configure-git-ssh.sh` to set up the deploy key from 1Password.

### New Engineer Onboarding

```bash
# 1. Add profile name to host ~/.zshrc
echo 'export DEVCONTAINER_PROFILE=yourname' >> ~/.zshrc

# 2. Create profile script in the repo
cp .devcontainer/scripts/profiles/default.sh .devcontainer/scripts/profiles/yourname.sh
# Edit it to add your personal setup, commit it

# 3. Create gitconfig.personal (stays local, never committed)
cat > .devcontainer/gitconfig.personal << 'EOF'
[user]
    name = Claude Sonnet 4.5
    email = you+claudecode@example.com
EOF
```

---

## Security Model

### What's Protected

| Layer | Mechanism | What It Prevents |
|-------|-----------|-----------------|
| **Container isolation** | Docker/OCI boundary | Access to host filesystem and processes |
| **Network firewall** | iptables default-deny | Exfiltration to arbitrary destinations |
| **Deploy keys** | Repo-scoped SSH keys | Pushing to repos other than the target |
| **1Password service accounts** | Vault-scoped, read-only | Credential theft beyond the vault |

### Why No Native Claude Code Sandboxing Inside Containers

Claude Code's `/sandbox` feature re-adds interactive permission prompts for every action — defeating autonomous operation. The container boundary + iptables firewall is the sandbox. Use native `/sandbox` on your host for interactive sessions.

### Threat Model

The primary threat is an autonomous AI agent with broad credentials. A compromised agent could exfiltrate data or make unauthorized changes. Each defense layer limits blast radius independently.

### Known Limitations

- The firewall cannot prevent exfiltration via allowed domains (e.g., a package sending data to `api.github.com`). Keep the domain list minimal.
- Only use with repos you control or trust. Do not use with third-party repos of unknown provenance.

---

## Network Firewall

### How It's Generated

`init-devcontainer.sh` generates `.devcontainer/init-firewall.sh` by composing:
1. `devcontainer/firewall/init-firewall-base.sh` — iptables logic and GitHub IP handling
2. `devcontainer/firewall/allowed-domains.txt` — always allowed: `my.1password.com`, `api.anthropic.com`
3. `examples/<name>/firewall-allowed-domains.txt` — stack-specific (npm, nuget, pypi, etc.)

The resulting script is self-contained — it doesn't reference this repo at runtime.

### GitHub Access

GitHub is handled via `api.github.com/meta` CIDRs (more reliable than DNS for GitHub's CDN), with two purpose-specific ipsets:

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

Check the firewall log:
```bash
cat /tmp/firewall-setup.log
```

If GitHub IP fetch fails, the container likely has no network access before the firewall runs — this shouldn't happen in normal Docker networking. Check DNS: `dig api.github.com`.

### SSH authentication fails inside container

```bash
# Test connection (replace repo-name)
ssh -T git@github.com-repo-name

# If fails, check:
ls -la ~/.ssh/id_ed25519_repo-name     # key exists
cat ~/.ssh/config                       # host alias configured
```

Re-run `configure-git-ssh.sh` with debug logging (see [Debug logging](#debug-logging)):
```bash
DEBUG_DEVCONTAINER=true /workspace/.devcontainer/scripts/configure-git-ssh.sh
```

### Claude API key not found

Verify the 1Password item title matches: `Claude API Key {repo-name} {YYYYMMDD}`, in vault `Devcontainer {repo-name}`, with a field labeled `credential`.

### gitconfig.personal missing or incomplete

`configure-git-user.sh` prints a clear error with the required format. Create the file:

```ini
[user]
    name = Claude Sonnet 4.5
    email = you+claudecode@example.com
```

---

## Maintenance

### Rotating Keys

```bash
# New deploy key
~/dev/cp/devcontainers/repo-init/github-deploy-key.sh /path/to/repo

# Refresh .op-service-account-token in an existing repo
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo
```

### Updating Shared Scripts

Edit files in `devcontainer/scripts/`, then re-run `init-devcontainer.sh` for each affected repo:

```bash
~/dev/cp/devcontainers/repo-init/init-devcontainer.sh /path/to/repo [example-name]
```

Pass `-yolo` to overwrite without backup.
