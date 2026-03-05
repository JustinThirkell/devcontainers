#!/bin/bash
set -euo pipefail

# GitHub Signing Key Setup Script
# Uses 1Password to generate SSH key pair, uploads public key to GitHub as a signing key,
# and stores it in the repo-specific 1Password vault.
# Note: GitHub signing keys are per-user, but we create one per repo for isolation.
# Version: 1.0.0

# ============================================================================
# DEBUG CONFIGURATION
# ============================================================================
DEBUG="${DEBUG:-false}"

# ============================================================================
# Source Shared Utilities
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
if [ -f "$REPO_ROOT/devcontainer/scripts/common.sh" ]; then
  source "$REPO_ROOT/devcontainer/scripts/common.sh"
else
  echo "ERROR: Could not find common.sh utilities: $REPO_ROOT/devcontainer/scripts/common.sh" >&2
  exit 1
fi

# ============================================================================
# Argument Parsing
# ============================================================================

REPO_NAME_OVERRIDE=""

while [[ $# -gt 0 ]]; do
  case $1 in
  --repo-name)
    if [ -z "${2:-}" ]; then
      error_log "--repo-name requires a NAME argument"
      exit 1
    fi
    REPO_NAME_OVERRIDE="$2"
    shift 2
    ;;
  -d | --debug)
    DEBUG=true
    export DEBUG=true
    shift
    ;;
  -h | --help)
    cat <<EOF
Usage: $0 [--repo-name NAME] [-d|--debug]

Creates a GitHub signing key via 1Password and uploads it to GitHub (user-level).
The key is stored in the repo-specific 1Password vault.

Options:
  --repo-name NAME   Override repo name (default: inferred from git remote)
  -d, --debug        Enable debug logging
  -h, --help         Show this help message

Examples:
  $0
  $0 --repo-name Carepatron-App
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

info_log "Starting GitHub signing key setup..."

# Get repository name
if [ -n "$REPO_NAME_OVERRIDE" ]; then
  REPO_NAME="$REPO_NAME_OVERRIDE"
else
  REPO_NAME=$(get_repo_name)
fi

if [ -z "$REPO_NAME" ]; then
  error_log "Failed to determine repository name"
  exit 1
fi

info_log "Repository: $REPO_NAME"

# Generate date for naming
DATE_STR=$(date +%Y%m%d)
KEY_NAME="${REPO_NAME} ${DATE_STR}"

info_log "Signing key name: $KEY_NAME"

# Store in 1Password
VAULT=$(get_repo_vault_name "$REPO_NAME")
ITEM_TITLE="GitHub Signing Key ${REPO_NAME} ${DATE_STR}"

debug_log "Creating SSH Key item in 1Password..."
debug_log "Vault: $VAULT"
debug_log "Item title: $ITEM_TITLE"

OP_OUTPUT=$(op item create \
  --category ssh \
  --title "$ITEM_TITLE" \
  --vault "$VAULT" \
  --tags "devcontainer,signing" \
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

# Fallback to direct field retrieval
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

# Upload to GitHub as a user signing key
debug_log "Uploading signing key to GitHub..."
GH_OUTPUT=$(gh api /user/ssh_signing_keys \
  --method POST \
  -f title="$KEY_NAME" \
  -f key="$PUBLIC_KEY" 2>&1)
GH_EXIT=$?
debug_log "GH_OUTPUT: $GH_OUTPUT"
if [ $GH_EXIT -ne 0 ]; then
  error_log "Failed to upload signing key to GitHub"
  echo "$GH_OUTPUT" >&2
  exit 1
fi

info_log "✓ Uploaded signing key to GitHub (user-level): $KEY_NAME"
info_log "✓ SSH signing key setup complete in 1Password: $ITEM_TITLE"
info_log "GitHub signing key setup complete!"
