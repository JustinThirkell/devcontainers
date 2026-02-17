#!/bin/bash
set -euo pipefail

# 1Password Vault Setup Script
# Creates a repo-specific 1Password vault for storing repository secrets
# Version: 1.0.0

# ============================================================================
# DEBUG CONFIGURATION
# ============================================================================
DEBUG="${DEBUG:-false}"

# ============================================================================
# Source Shared Utilities
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source setup utilities
if [ -f "$SCRIPT_DIR/utils.sh" ]; then
    source "$SCRIPT_DIR/utils.sh"
else
    echo "ERROR: Could not find utils.sh utilities" >&2
    exit 1
fi

# Source common utilities
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
if [ -f "$REPO_ROOT/devcontainer/scripts/common.sh" ]; then
    source "$REPO_ROOT/devcontainer/scripts/common.sh"
else
    error_log "Could not find common.sh utilities: $REPO_ROOT/devcontainer/scripts/common.sh"
    exit 1
fi

# ============================================================================
# Main Script
# ============================================================================

info_log "Starting 1Password vault setup..."

# Get repository name
REPO_NAME=$(get_repo_name)
if [ -z "$REPO_NAME" ]; then
    error_log "Failed to determine repository name"
    exit 1
fi

info_log "Repository: $REPO_NAME"

# Get vault name
VAULT_NAME=$(get_repo_vault_name "$REPO_NAME")
info_log "Vault name: $VAULT_NAME"

# Check if vault already exists
debug_log "Checking if vault already exists..."
if op vault get "$VAULT_NAME" >/dev/null 2>&1; then
    info_log "✓ Vault already exists: $VAULT_NAME"
    info_log "Skipping vault creation (idempotent)"
    info_log "1Password vault setup complete!"
    exit 0
fi

# Verify 1Password CLI is working before proceeding
verify_op_cli_personal_account "Vault creation"

# Create vault
debug_log "Creating 1Password vault..."
debug_log "Vault name: $VAULT_NAME"

VAULT_OUTPUT=$(op vault create "$VAULT_NAME" --description "Devcontainer secrets for $REPO_NAME" --icon "castle" 2>&1)
CREATE_EXIT=$?

debug_log "Vault creation exit code: $CREATE_EXIT"
debug_log "Vault creation output: $VAULT_OUTPUT"

if [ $CREATE_EXIT -ne 0 ]; then
    error_log "Failed to create 1Password vault"
    error_log "1Password CLI error output:"
    echo "$VAULT_OUTPUT" >&2
    exit 1
fi

# Verify vault was created
debug_log "Verifying vault was created..."
if ! op vault get "$VAULT_NAME" >/dev/null 2>&1; then
    error_log "Vault creation reported success but vault not found"
    error_log "Vault name: $VAULT_NAME"
    exit 1
fi

info_log "✓ Created vault: $VAULT_NAME"

# Output results
echo "OP_VAULT_NAME=$VAULT_NAME"

info_log "1Password vault setup complete!"
