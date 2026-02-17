#!/bin/bash
set -euo pipefail

# 1Password Service Account Setup Script
# Creates a repo-specific 1Password service account and stores the token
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

info_log "Starting 1Password service account setup..."

# Get repository name
REPO_NAME=$(get_repo_name)
if [ -z "$REPO_NAME" ]; then
    error_log "Failed to determine repository name"
    exit 1
fi

info_log "Repository: $REPO_NAME"

# Generate date for naming
DATE_STR=$(date +%Y%m%d)
SERVICE_ACCOUNT_NAME="Devcontainer ${REPO_NAME} ${DATE_STR}"
TOKEN_ITEM_TITLE="1Password Service Account Devcontainer ${REPO_NAME} ${DATE_STR}"

info_log "Service account name: $SERVICE_ACCOUNT_NAME"

# Vault to grant access to (repo-specific)
VAULT=$(get_repo_vault_name "$REPO_NAME")
VAULT_AND_ACCESS="$VAULT:read_items"

# Verify 1Password CLI is working before proceeding
verify_op_cli_personal_account "Service account creation"

debug_log "Creating 1Password service account..."

# Create service account via 1Password CLI with vault access
debug_log "Creating service account with name: $SERVICE_ACCOUNT_NAME"
debug_log "Running: op service-account create \"$SERVICE_ACCOUNT_NAME\" --vault \"$VAULT_AND_ACCESS\" --expires-in 90d"

SERVICE_ACCOUNT_OUTPUT=$(op service-account create "$SERVICE_ACCOUNT_NAME" \
    --vault "$VAULT_AND_ACCESS" \
    --expires-in 90d \
    2>&1)
CREATE_EXIT=$?

debug_log "Service account creation exit code: $CREATE_EXIT"
debug_log "Service account creation output: $SERVICE_ACCOUNT_OUTPUT"

if [ $CREATE_EXIT -ne 0 ]; then
    error_log "Failed to create 1Password service account"
    error_log "1Password CLI error output:"
    echo "$SERVICE_ACCOUNT_OUTPUT" >&2
    exit 1
fi

# Extract service account ID and token from output
SERVICE_ACCOUNT_ID=$(echo "$SERVICE_ACCOUNT_OUTPUT" | grep -i "Service account UUID:" | sed 's/.*Service account UUID: *//' | tr -d '\n\r ')

if [ -z "$SERVICE_ACCOUNT_ID" ]; then
    error_log "Failed to determine service account ID"
    error_log "Service account may have been created but ID could not be retrieved"
    error_log "Output: $SERVICE_ACCOUNT_OUTPUT"
    exit 1
fi

debug_log "Service account ID: $SERVICE_ACCOUNT_ID"
info_log "✓ Created service account: $SERVICE_ACCOUNT_NAME"
info_log "✓ Granted read access to vault: $VAULT"

# Extract token from creation output
SERVICE_ACCOUNT_TOKEN=$(echo "$SERVICE_ACCOUNT_OUTPUT" | sed -n '/Service account token:/,/^$/p' | sed '1d' | tr -d '\n\r ')

# Alternative extraction: look for token starting with "ops_"
if [ -z "$SERVICE_ACCOUNT_TOKEN" ] || [[ ! "$SERVICE_ACCOUNT_TOKEN" =~ ^ops_ ]]; then
    SERVICE_ACCOUNT_TOKEN=$(echo "$SERVICE_ACCOUNT_OUTPUT" | awk '/Service account token:/{flag=1; next} /^$/{flag=0} flag' | tr -d '\n\r ')
fi

# Final fallback
if [ -z "$SERVICE_ACCOUNT_TOKEN" ] || [[ ! "$SERVICE_ACCOUNT_TOKEN" =~ ^ops_ ]]; then
    SERVICE_ACCOUNT_TOKEN=$(echo "$SERVICE_ACCOUNT_OUTPUT" | grep -A 1 "Service account token:" | tail -n 1 | tr -d '\n\r ')
fi

# Validate token format
if [ -z "$SERVICE_ACCOUNT_TOKEN" ] || [[ ! "$SERVICE_ACCOUNT_TOKEN" =~ ^ops_ ]]; then
    error_log "Failed to extract token from service account creation output"
    error_log "Token should start with 'ops_'"
    error_log "Output: $SERVICE_ACCOUNT_OUTPUT"
    exit 1
fi

debug_log "Service account token extracted (length: ${#SERVICE_ACCOUNT_TOKEN})"
info_log "✓ Extracted service account token"

# Store token in Private vault
PRIVATE_VAULT="Private"

debug_log "Storing service account token in 1Password..."
debug_log "Vault: $PRIVATE_VAULT"
debug_log "Item title: $TOKEN_ITEM_TITLE"

TOKEN_JSON=$(echo "$SERVICE_ACCOUNT_TOKEN" | jq -Rs .)

TEMP_TEMPLATE=$(mktemp)
cat > "$TEMP_TEMPLATE" << EOF
{
  "title": "$TOKEN_ITEM_TITLE",
  "category": "API_CREDENTIAL",
  "fields": [
    {
      "id": "credential",
      "type": "CONCEALED",
      "label": "credential",
      "value": $TOKEN_JSON
    },
    {
      "label": "service_account_name",
      "type": "STRING",
      "value": "$SERVICE_ACCOUNT_NAME"
    },
    {
      "label": "service_account_id",
      "type": "STRING",
      "value": "$SERVICE_ACCOUNT_ID"
    },
    {
      "label": "provider",
      "type": "STRING",
      "value": "1Password"
    },
    {
      "label": "repo",
      "type": "STRING",
      "value": "$REPO_NAME"
    },
    {
      "label": "valid from",
      "type": "STRING",
      "value": "$DATE_STR"
    },
    {
      "label": "comment",
      "type": "STRING",
      "value": "Generated and imported to 1Password by op-service-account.sh setup script in devcontainers repository"
    }
  ]
}
EOF

debug_log "Creating API Credential item with structured format..."
OP_OUTPUT=$(op item create \
    --vault "$PRIVATE_VAULT" \
    --tags "devcontainer" \
    --template "$TEMP_TEMPLATE" \
    2>&1)
OP_EXIT=$?

rm -f "$TEMP_TEMPLATE"

if [ $OP_EXIT -ne 0 ]; then
    error_log "Failed to store service account token in 1Password"
    error_log "1Password CLI error output:"
    echo "$OP_OUTPUT" >&2
    error_log "Token was created but not stored - you may need to store it manually"
    warn_log "Service account token (save this securely):"
    warn_log "$SERVICE_ACCOUNT_TOKEN"
    exit 1
fi

info_log "✓ Stored service account token in 1Password: $TOKEN_ITEM_TITLE"

info_log "1Password service account setup complete!"
