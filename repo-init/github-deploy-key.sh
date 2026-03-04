#!/bin/bash
set -euo pipefail

# GitHub Deploy Key Setup Script
# Uses 1Password to generate SSH key pair, uploads public key to GitHub, and stores in 1Password
# Version: 1.0.0

# ============================================================================
# DEBUG CONFIGURATION
# ============================================================================
DEBUG="${DEBUG:-false}"

# ============================================================================
# Source Shared Utilities
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source common utilities
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
if [ -f "$REPO_ROOT/devcontainer/scripts/common.sh" ]; then
  source "$REPO_ROOT/devcontainer/scripts/common.sh"
else
  error_log "Could not find common.sh utilities: $REPO_ROOT/devcontainer/scripts/common.sh"
  exit 1
fi

# ============================================================================
# Functions
# ============================================================================

# Get GitHub owner and repo from git remote
get_github_owner_repo() {
  local remote_url=$(git config --get remote.origin.url 2>/dev/null || echo "")

  if [ -z "$remote_url" ]; then
    error_log "Could not determine git remote URL"
    return 1
  fi

  if [[ "$remote_url" =~ github\.com[:/]([^/]+)/([^/]+)(\.git)?$ ]]; then
    local owner="${BASH_REMATCH[1]}"
    local repo="${BASH_REMATCH[2]}"
    repo="${repo%.git}"
    echo "$owner/$repo"
    return 0
  else
    error_log "Could not parse GitHub owner/repo from remote URL: $remote_url"
    return 1
  fi
}

# ============================================================================
# Argument Parsing
# ============================================================================

DOTFILES_REPO=""

while [[ $# -gt 0 ]]; do
  case $1 in
  --dotfiles-repo)
    if [ -z "${2:-}" ]; then
      error_log "--dotfiles-repo requires an OWNER/REPO argument"
      exit 1
    fi
    DOTFILES_REPO="$2"
    shift 2
    ;;
  -d | --debug)
    DEBUG=true
    export DEBUG=true
    shift
    ;;
  -h | --help)
    cat <<EOF
Usage: $0 [--dotfiles-repo OWNER/REPO] [-d|--debug]

Creates a GitHub deploy key via 1Password and uploads it to the repository.

Options:
  --dotfiles-repo OWNER/REPO   Also add the deploy key to a dotfiles repo
  -d, --debug                  Enable debug logging
  -h, --help                   Show this help message
EOF
    exit 0
    ;;
  *)
    error_log "Unknown argument: $1"
    exit 1
    ;;
  esac
done

# ============================================================================
# Main Script
# ============================================================================

info_log "Starting GitHub deploy key setup..."

# Get repository name
REPO_NAME=$(get_repo_name)
if [ -z "$REPO_NAME" ]; then
  error_log "Failed to determine repository name"
  exit 1
fi

info_log "Repository: $REPO_NAME"

# Get GitHub owner/repo
GITHUB_REPO=$(get_github_owner_repo)
if [ -z "$GITHUB_REPO" ]; then
  error_log "Failed to determine GitHub owner/repo"
  exit 1
fi

info_log "GitHub repository: $GITHUB_REPO"

# Generate date for naming
DATE_STR=$(date +%Y%m%d)
KEY_NAME="${REPO_NAME} ${DATE_STR}"

info_log "Deploy key name: $KEY_NAME"

# Store private key in 1Password
VAULT=$(get_repo_vault_name "$REPO_NAME")
ITEM_TITLE="GitHub SSH Key ${REPO_NAME} ${DATE_STR}"

debug_log "Creating SSH Key item in 1Password..."
debug_log "Vault: $VAULT"
debug_log "Item title: $ITEM_TITLE"

debug_log "Generating SSH key in 1Password (Ed25519)..."
OP_OUTPUT=$(op item create \
  --category ssh \
  --title "$ITEM_TITLE" \
  --vault "$VAULT" \
  --tags "devcontainer" \
  2>&1)
OP_EXIT=$?

debug_log "OP_OUTPUT: $OP_OUTPUT"
debug_log "OP_EXIT: $OP_EXIT"

if [ $OP_EXIT -ne 0 ]; then
  error_log "Failed to create SSH Key item in 1Password"
  error_log "1Password CLI error output:"
  echo "$OP_OUTPUT" >&2
  exit 1
fi

info_log "✓ Created SSH Key item in 1Password: $ITEM_TITLE"

# Extract item UUID from creation output
debug_log "Extracting item UUID from creation output..."
ITEM_UUID=$(echo "$OP_OUTPUT" | grep -E '^ID:' | awk '{print $2}' | head -n 1)

if [ -z "$ITEM_UUID" ]; then
  error_log "Failed to extract item UUID from creation output"
  error_log "1Password output:"
  echo "$OP_OUTPUT" >&2
  exit 1
fi

debug_log "Item UUID: $ITEM_UUID"

# Retrieve the item to get the public key
debug_log "Retrieving SSH key item from 1Password..."
ITEM_JSON=$(op item get "$ITEM_UUID" --vault "$VAULT" --format json 2>&1)
if [ $? -ne 0 ] || [ -z "$ITEM_JSON" ]; then
  error_log "Failed to retrieve SSH Key item from 1Password"
  error_log "1Password CLI error output:"
  echo "$ITEM_JSON" >&2
  exit 1
fi

# Extract public key from the item
debug_log "Extracting public key from item..."
PUBLIC_KEY=$(echo "$ITEM_JSON" | jq -r '.fields[] | select(.label=="public key" or .id=="public_key" or .label=="publickey") | .value' 2>/dev/null | head -n 1)

# If JSON parsing failed, try direct field retrieval as fallback
if [ -z "$PUBLIC_KEY" ] || [ "$PUBLIC_KEY" = "null" ]; then
  debug_log "JSON parsing failed, trying direct field retrieval as fallback..."
  PUBLIC_KEY=$(op item get "$ITEM_UUID" --vault "$VAULT" --fields label="public key" 2>/dev/null)

  if [ -z "$PUBLIC_KEY" ]; then
    PUBLIC_KEY=$(op item get "$ITEM_UUID" --vault "$VAULT" --fields label=public_key 2>/dev/null ||
      op item get "$ITEM_UUID" --vault "$VAULT" --fields label=publickey 2>/dev/null || echo "")
  fi
fi

if [ -z "$PUBLIC_KEY" ] || [ "$PUBLIC_KEY" = "null" ]; then
  error_log "Failed to extract public key from 1Password item"
  error_log "Item UUID: $ITEM_UUID"
  if command -v jq >/dev/null 2>&1; then
    AVAILABLE_FIELDS=$(echo "$ITEM_JSON" | jq -r '.fields[] | "\(.label // .id)"' 2>/dev/null | tr '\n' ' ')
    error_log "Available fields: $AVAILABLE_FIELDS"
    error_log "Item JSON structure (first 500 chars):"
    echo "$ITEM_JSON" | jq '.' | head -c 500 >&2
  fi
  exit 1
fi

# If public key looks JSON-encoded, decode it
if [[ "$PUBLIC_KEY" =~ ^\" ]]; then
  debug_log "Detected JSON-encoded public key, decoding..."
  if command -v jq >/dev/null 2>&1; then
    PUBLIC_KEY=$(echo "$PUBLIC_KEY" | jq -r '.' 2>/dev/null || echo "$PUBLIC_KEY")
  fi
fi

# Verify the public key looks valid
if [[ ! "$PUBLIC_KEY" =~ ^ssh- ]]; then
  error_log "Retrieved public key does not appear to be valid"
  error_log "Public key starts with: $(echo "$PUBLIC_KEY" | head -c 50)"
  error_log "This may indicate an encoding issue. Please check the 1Password item."
  exit 1
fi

debug_log "Public key (first 50 chars): $(echo "$PUBLIC_KEY" | head -c 50)..."

# Upload to GitHub using gh CLI
debug_log "Uploading deploy key to GitHub..."
if ! gh api "repos/$GITHUB_REPO/keys" \
  --method POST \
  -f title="$KEY_NAME" \
  -f key="$PUBLIC_KEY" \
  -f read_only="false" >/dev/null 2>&1; then
  error_log "Failed to upload deploy key to GitHub"
  exit 1
fi

info_log "✓ Uploaded deploy key to GitHub: $GITHUB_REPO"

# Upload to dotfiles repo if specified
if [ -n "$DOTFILES_REPO" ]; then
  info_log "Uploading deploy key to dotfiles repo: $DOTFILES_REPO"
  if ! gh api "repos/$DOTFILES_REPO/keys" \
    --method POST \
    -f title="Devcontainer ${KEY_NAME}" \
    -f key="$PUBLIC_KEY" \
    -f read_only="true" >/dev/null 2>&1; then
    error_log "Failed to upload deploy key to dotfiles repo: $DOTFILES_REPO"
    exit 1
  fi
  info_log "✓ Uploaded deploy key to dotfiles repo: $DOTFILES_REPO (read-only)"
fi

info_log "✓ SSH key setup complete in 1Password: $ITEM_TITLE"
info_log "GitHub deploy key setup complete!"
