#!/bin/bash
set -euo pipefail

# Claude API Key Setup Script
# Prompts for manual API key entry and stores it in 1Password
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
# Main Script
# ============================================================================

info_log "Starting Claude API key setup..."

# Get repository name
REPO_NAME=$(get_repo_name)
if [ -z "$REPO_NAME" ]; then
    error_log "Failed to determine repository name"
    exit 1
fi

info_log "Repository: $REPO_NAME"

# Generate date for naming
DATE_STR=$(date +%Y%m%d)
KEY_NAME="${REPO_NAME} ${DATE_STR}"
ITEM_TITLE="Claude API Key ${REPO_NAME} ${DATE_STR}"

info_log "API key name: $KEY_NAME"
info_log "1Password item title: $ITEM_TITLE"

# Prompt for manual API key entry
info_log "Please create the Claude API key manually:"
info_log "  1. Go to https://console.anthropic.com"
info_log "  2. Navigate to API Keys"
info_log "  3. Click on the 'Create Key' button"
info_log "  4. Select 'Devcontainers' workspace"
info_log "  5. Create new key with name: '$KEY_NAME' (this may have been added to your clipboard)"
info_log "  6. Copy the API key value"
info_log ""

# Copy key name to clipboard for easy pasting
if command -v pbcopy >/dev/null 2>&1; then
    echo -n "$KEY_NAME" | pbcopy
    info_log "✓ Key name '$KEY_NAME' copied to clipboard"
elif command -v xclip >/dev/null 2>&1; then
    echo -n "$KEY_NAME" | xclip -selection clipboard
    info_log "✓ Key name '$KEY_NAME' copied to clipboard"
elif command -v xsel >/dev/null 2>&1; then
    echo -n "$KEY_NAME" | xsel --clipboard
    info_log "✓ Key name '$KEY_NAME' copied to clipboard"
else
    debug_log "No clipboard utility found (pbcopy/xclip/xsel) - key name not copied"
fi

read -p "Enter the Claude API key: " API_KEY

if [ -z "$API_KEY" ]; then
    error_log "No API key provided"
    exit 1
fi

# Validate API key format (should start with sk-ant-)
if [[ ! "$API_KEY" =~ ^sk-ant- ]]; then
    warn_log "API key doesn't match expected format (should start with 'sk-ant-')"
    read -p "Continue anyway? (y/N): " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        error_log "Aborted"
        exit 1
    fi
fi

info_log "✓ API key entered"

# Store API key in 1Password
VAULT=$(get_repo_vault_name "$REPO_NAME")

debug_log "Storing API key in 1Password..."
debug_log "Vault: $VAULT"
debug_log "Item title: $ITEM_TITLE"

API_KEY_JSON=$(echo "$API_KEY" | jq -Rs .)

TEMP_TEMPLATE=$(mktemp)
cat > "$TEMP_TEMPLATE" << EOF
{
  "title": "$ITEM_TITLE",
  "category": "API_CREDENTIAL",
  "fields": [
    {
      "id": "username",
      "type": "STRING",
      "label": "username",
      "value": "$KEY_NAME"
    },
    {
      "id": "credential",
      "type": "CONCEALED",
      "label": "credential",
      "value": $API_KEY_JSON
    },
    {
      "label": "provider",
      "type": "STRING",
      "value": "Claude API"
    },
    {
      "label": "valid from",
      "type": "STRING",
      "value": "$DATE_STR"
    },
    {
      "label": "repo",
      "type": "STRING",
      "value": "$REPO_NAME"
    },
    {
      "label": "comment",
      "type": "STRING",
      "value": "Generated and imported to 1Password by claude-api-key.sh setup script in devcontainers repository"
    }
  ]
}
EOF

debug_log "Creating API Credential item with structured format..."
OP_OUTPUT=$(op item create \
    --vault "$VAULT" \
    --tags "devcontainer" \
    --template "$TEMP_TEMPLATE" \
    2>&1)
OP_EXIT=$?

rm -f "$TEMP_TEMPLATE"

if [ $OP_EXIT -ne 0 ]; then
    error_log "Failed to create API Credential item in 1Password"
    error_log "1Password CLI error output:"
    echo "$OP_OUTPUT" >&2
    exit 1
fi

info_log "✓ Stored API key in 1Password: $ITEM_TITLE"

info_log "Claude API key setup complete!"
