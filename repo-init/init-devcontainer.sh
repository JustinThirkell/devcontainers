#!/bin/bash
set -euo pipefail

# DevContainer Init Script
# Copies shared infrastructure into a target repo and optionally copies example files.
# Version: 1.0.0

# ============================================================================
# DEBUG / YOLO CONFIGURATION
# ============================================================================
DEBUG="${DEBUG:-false}"
YOLO_MODE=false

# ============================================================================
# Source Shared Utilities
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -f "$REPO_ROOT/devcontainer/scripts/common.sh" ]; then
    source "$REPO_ROOT/devcontainer/scripts/common.sh"
else
    echo "ERROR: Could not find common.sh: $REPO_ROOT/devcontainer/scripts/common.sh" >&2
    exit 1
fi

# ============================================================================
# Usage
# ============================================================================

usage() {
    cat << EOF
Usage: $0 <target-repo-path> [example-name] [-yolo]

Copies shared devcontainer infrastructure into a target repo.
Optionally copies example files as starting points.

Arguments:
  target-repo-path    Path to the target repository
  example-name        Optional: example to copy (minimal, node, dotnet, node-dotnet, python)

Options:
  -yolo               Overwrite existing files without backup

If no example name is given, only shared infrastructure is copied.
Engineer must create their own Dockerfile and devcontainer.json.

Example usage:
  $0 ~/dev/my-app node
  $0 ~/dev/cp/CarePatron-App node-dotnet
  $0 ~/dev/my-unusual-stack
EOF
}

# ============================================================================
# Helper: copy a file with optional backup
# ============================================================================

copy_file() {
    local src="$1"
    local dst="$2"

    if [ ! -f "$src" ]; then
        warn_log "Source file not found: $src (skipping)"
        return
    fi

    if [ -f "$dst" ]; then
        if [ "$YOLO_MODE" = "true" ]; then
            warn_log "Overwriting (yolo): $dst"
        else
            warn_log "Backing up: $dst"
            cp "$dst" "${dst}.backup.$(date +%Y%m%d_%H%M%S)"
        fi
    fi

    cp "$src" "$dst"
    debug_log "Copied: $(basename "$src") → $dst"
}

# ============================================================================
# Helper: copy a directory with optional backup
# ============================================================================

copy_dir() {
    local src="$1"
    local dst="$2"

    if [ ! -d "$src" ]; then
        warn_log "Source directory not found: $src (skipping)"
        return
    fi

    if [ -d "$dst" ]; then
        if [ "$YOLO_MODE" = "true" ]; then
            warn_log "Removing without backup: $dst"
            rm -rf "$dst"
        else
            warn_log "Backing up: $dst"
            mv "$dst" "${dst}.backup.$(date +%Y%m%d_%H%M%S)"
        fi
    fi

    cp -R "$src" "$dst"
    debug_log "Copied directory: $src → $dst"
}

# ============================================================================
# Main Script
# ============================================================================

info_log "Starting devcontainer initialization..."

# Parse arguments
ARGS=()
for arg in "$@"; do
    if [ "$arg" = "-yolo" ]; then
        YOLO_MODE=true
        info_log "YOLO mode enabled: will overwrite files without backup"
    elif [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
        usage
        exit 0
    else
        ARGS+=("$arg")
    fi
done

TARGET_REPO_PATH="${ARGS[0]:-}"
EXAMPLE_NAME="${ARGS[1]:-}"

if [ -z "$TARGET_REPO_PATH" ]; then
    error_log "Target repository path is required"
    usage
    exit 1
fi

if [ ! -d "$TARGET_REPO_PATH" ]; then
    error_log "Target repository path does not exist: $TARGET_REPO_PATH"
    exit 1
fi

TARGET_REPO_PATH=$(cd "$TARGET_REPO_PATH" && pwd)
info_log "Target repository: $TARGET_REPO_PATH"
if [ -n "$EXAMPLE_NAME" ]; then
    info_log "Example: $EXAMPLE_NAME"
fi

# Validate example name if provided
if [ -n "$EXAMPLE_NAME" ]; then
    EXAMPLE_DIR="$REPO_ROOT/examples/$EXAMPLE_NAME"
    if [ ! -d "$EXAMPLE_DIR" ]; then
        error_log "Example not found: $EXAMPLE_NAME"
        error_log "Available examples: $(ls "$REPO_ROOT/examples/" | grep -v README | tr '\n' ' ')"
        exit 1
    fi
fi

# Get repository name
cd "$TARGET_REPO_PATH"
REPO_NAME=$(get_repo_name)
if [ -z "$REPO_NAME" ]; then
    error_log "Failed to determine repository name"
    exit 1
fi
info_log "Repository: $REPO_NAME"

# Target .devcontainer directory
DEVCONTAINER_DIR="$TARGET_REPO_PATH/.devcontainer"
mkdir -p "$DEVCONTAINER_DIR"
debug_log ".devcontainer directory: $DEVCONTAINER_DIR"

# ============================================================================
# 1. Copy shared scripts
# ============================================================================

info_log "Copying shared scripts..."
copy_dir "$REPO_ROOT/devcontainer/scripts" "$DEVCONTAINER_DIR/scripts"
find "$DEVCONTAINER_DIR/scripts" -type f -name "*.sh" -exec chmod +x {} \;
info_log "✓ Scripts copied"

# ============================================================================
# 2. Copy shared settings
# ============================================================================

info_log "Copying shared settings..."
copy_file "$REPO_ROOT/devcontainer/settings/claude-settings.json" "$DEVCONTAINER_DIR/claude-settings.json"
copy_file "$REPO_ROOT/devcontainer/settings/gitconfig" "$DEVCONTAINER_DIR/gitconfig"
chmod 600 "$DEVCONTAINER_DIR/gitconfig"
copy_file "$REPO_ROOT/devcontainer/settings/.gitignore" "$DEVCONTAINER_DIR/.gitignore"
info_log "✓ Settings copied"

# ============================================================================
# 3. Generate init-firewall.sh (compose base + common domains + example domains)
# ============================================================================

info_log "Generating init-firewall.sh..."

BASE_SCRIPT="$REPO_ROOT/devcontainer/firewall/init-firewall-base.sh"
COMMON_DOMAINS="$REPO_ROOT/devcontainer/firewall/allowed-domains.txt"
FIREWALL_OUTPUT="$DEVCONTAINER_DIR/init-firewall.sh"

if [ ! -f "$BASE_SCRIPT" ]; then
    error_log "Base firewall script not found: $BASE_SCRIPT"
    exit 1
fi

# Build combined domain list
DOMAIN_LIST=""
if [ -f "$COMMON_DOMAINS" ]; then
    while IFS= read -r domain || [ -n "$domain" ]; do
        domain="${domain%%#*}"  # strip comments
        domain="${domain//[[:space:]]/}"  # strip whitespace
        [ -z "$domain" ] && continue
        DOMAIN_LIST="$DOMAIN_LIST $domain"
    done < "$COMMON_DOMAINS"
fi

if [ -n "$EXAMPLE_NAME" ] && [ -f "$REPO_ROOT/examples/$EXAMPLE_NAME/firewall-allowed-domains.txt" ]; then
    EXAMPLE_DOMAINS="$REPO_ROOT/examples/$EXAMPLE_NAME/firewall-allowed-domains.txt"
    while IFS= read -r domain || [ -n "$domain" ]; do
        domain="${domain%%#*}"
        domain="${domain//[[:space:]]/}"
        [ -z "$domain" ] && continue
        DOMAIN_LIST="$DOMAIN_LIST $domain"
    done < "$EXAMPLE_DOMAINS"
    info_log "Included example domains from: $EXAMPLE_NAME/firewall-allowed-domains.txt"
fi

DOMAIN_LIST="${DOMAIN_LIST## }"  # trim leading space

# Substitute domain list into base script
if [ -z "$DOMAIN_LIST" ]; then
    DOMAIN_BASH_LIST=""
else
    # Format: "domain1" "domain2" "domain3"
    DOMAIN_BASH_LIST=$(echo "$DOMAIN_LIST" | tr ' ' '\n' | sed 's/^/"/' | sed 's/$/"/' | tr '\n' ' ')
fi

# Replace ALLOWED_DOMAINS_LIST placeholder with actual domains
sed "s|ALLOWED_DOMAINS_LIST|${DOMAIN_BASH_LIST}|g" "$BASE_SCRIPT" > "$FIREWALL_OUTPUT"
chmod +x "$FIREWALL_OUTPUT"
info_log "✓ init-firewall.sh generated (domains: ${DOMAIN_LIST:-none})"

# ============================================================================
# 4. Retrieve and store .op-service-account-token
# ============================================================================

info_log "Retrieving 1Password service account token..."

VAULT="Private"
TOKEN_ITEM_PATTERN="1Password Service Account Devcontainer ${REPO_NAME}"

debug_log "Looking for service account token in 1Password..."
MATCHING_ITEMS=$(op item list --vault "$VAULT" --format json 2>/dev/null | \
    jq -r --arg pattern "$TOKEN_ITEM_PATTERN" \
    '.[] | select(.title | startswith($pattern)) | .title' | \
    sort -r)

if [ -z "$MATCHING_ITEMS" ]; then
    error_log "No service account token found in 1Password"
    error_log "Expected item title pattern: $TOKEN_ITEM_PATTERN *"
    error_log "Please ensure op-service-account.sh completed successfully"
    exit 1
fi

MOST_RECENT_ITEM=$(echo "$MATCHING_ITEMS" | head -n 1)
debug_log "Found $(echo "$MATCHING_ITEMS" | wc -l | tr -d ' ') matching item(s)"
info_log "Using service account token: $MOST_RECENT_ITEM"

OP_SERVICE_ACCOUNT_TOKEN=$(op item get "$MOST_RECENT_ITEM" --vault "$VAULT" --fields label=credential --reveal 2>/dev/null)

if [ -z "$OP_SERVICE_ACCOUNT_TOKEN" ]; then
    error_log "Failed to retrieve credential from item: $MOST_RECENT_ITEM"
    exit 1
fi

TOKEN_FILE="$DEVCONTAINER_DIR/.op-service-account-token"
echo "$OP_SERVICE_ACCOUNT_TOKEN" | tr -d '"\n' > "$TOKEN_FILE"
echo "" >> "$TOKEN_FILE"
chmod 600 "$TOKEN_FILE"
info_log "✓ Service account token stored"

# ============================================================================
# 5. Optionally copy example files
# ============================================================================

if [ -n "$EXAMPLE_NAME" ]; then
    info_log "Copying files from: $EXAMPLE_NAME"
    EXAMPLE_DIR="$REPO_ROOT/examples/$EXAMPLE_NAME"

    for file in Dockerfile devcontainer.json docker-compose.yml; do
        src="$EXAMPLE_DIR/$file"
        if [ -f "$src" ]; then
            copy_file "$src" "$DEVCONTAINER_DIR/$file"
        fi
    done

    # Copy .gitignore if present
    if [ -f "$EXAMPLE_DIR/.gitignore" ]; then
        copy_file "$EXAMPLE_DIR/.gitignore" "$DEVCONTAINER_DIR/.gitignore"
    fi

    info_log "✓ Example files copied"
else
    info_log "No example specified — skipping example files"
    info_log "Create your own Dockerfile and devcontainer.json in .devcontainer/"
    info_log "See examples/ in the devcontainers repo for reference"
fi

# ============================================================================
# Summary
# ============================================================================

info_log ""
info_log "DevContainer initialization complete!"
info_log ""
info_log "Created in .devcontainer/:"
info_log "  scripts/              — shared runtime scripts"
info_log "  claude-settings.json  — Claude Code settings"
info_log "  gitconfig             — shared git config (includes gitconfig.personal)"
info_log "  .gitignore            — ignores .op-service-account-token and gitconfig.personal"
info_log "  init-firewall.sh      — generated firewall script"
info_log "  .op-service-account-token — 1Password service account token (gitignored)"
if [ -n "$EXAMPLE_NAME" ]; then
    info_log "  Dockerfile    — starting point"
    info_log "  devcontainer.json — starting point"
    info_log "  docker-compose.yml — starting point"
fi
info_log ""
info_log "Next: create .devcontainer/gitconfig.personal with your git identity:"
info_log "  [user]"
info_log "      name = Claude"
info_log "      email = you+claude@carepatron.com"
