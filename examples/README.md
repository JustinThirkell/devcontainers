# Examples

These are starting points, not rigid templates.

## How to use

1. Run `init-devcontainer.sh` with an example name to copy the files:
   ```bash
   ~/devcontainers/repo-init/init-devcontainer.sh ~/dev/my-repo node
   ```

2. The `.example` files land in `.devcontainer/`. Remove the `.example` suffix to activate them:
   ```bash
   mv .devcontainer/Dockerfile.example .devcontainer/Dockerfile
   mv .devcontainer/devcontainer.json.example .devcontainer/devcontainer.json
   ```

3. Customize the `Dockerfile` for your repo's specific needs — pin the exact Node/Python/.NET version your project requires, add packages, etc.

4. The shared infrastructure scripts work regardless of what base image you choose.

## Available examples

| Example | Base image | Use for |
|---------|-----------|---------|
| `minimal` | `debian:bookworm-slim` | Config files, shell scripts, dotfiles repos |
| `node` | `node:20` | JavaScript / TypeScript projects |
| `dotnet` | `mcr.microsoft.com/dotnet/sdk:10.0` | .NET projects |
| `node-dotnet` | `mcr.microsoft.com/dotnet/sdk:10.0` + Node | Monorepos, full-stack (includes Docker Compose with postgres + localstack) |
| `python` | `python:3.11-slim` | Python projects |

## What's in each example

- **`Dockerfile.example`** — base image + tool installation. The only required tools are `bash`, `git`, `ssh`, `curl`, `op`, `iptables`, `ipset`. Everything else is up to you.
- **`devcontainer.json.example`** — VS Code devcontainer config with standard mounts, capabilities, profile env vars, and `postStartCommand` wired to `setup-environment.sh`.
- **`firewall-allowed-domains.txt`** — stack-specific domains added to the firewall allowlist (npm registries, NuGet, PyPI, etc.). Combined with the common domains at startup.
- **`docker-compose.yml.example`** — (node-dotnet only) multi-service compose file with postgres and localstack.

## Choosing a base image

Pin the version your project actually requires rather than using a generic latest tag.

| Repo type | Recommended base |
|-----------|-----------------|
| Config files, shell scripts | `debian:bookworm-slim` |
| Node.js / TypeScript | `node:X` |
| .NET only | `mcr.microsoft.com/dotnet/sdk:X.0` |
| Node + .NET monorepo | `mcr.microsoft.com/dotnet/sdk:X.0` + layer Node |
| Python | `python:X.Y-slim` |

## Required Dockerfile elements

Every Dockerfile needs:
- `bash`, `git`, `ssh`, `curl` — for the configure scripts
- `op` (1Password CLI) — for secret retrieval
- `iptables`, `ipset`, `iproute2`, `dnsutils` — for the firewall
- `jq` — for GitHub IP range parsing
- `NET_ADMIN`, `NET_RAW` capabilities in `devcontainer.json` `runArgs`
- Firewall script installed at `/usr/local/bin/init-firewall.sh` with sudo permission

Claude Code requires Node.js for installation, even in non-Node projects.
