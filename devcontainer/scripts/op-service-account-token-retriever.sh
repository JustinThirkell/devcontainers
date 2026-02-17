#!/bin/bash

# ============================================================================
# Source Shared Utilities
# ============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_FILE="$SCRIPT_DIR/common.sh"
if [ ! -f "$COMMON_FILE" ]; then
    echo "ERROR: Could not find common.sh at expected location: $COMMON_FILE" >&2
    exit 1
fi
source "$COMMON_FILE"

# ============================================================================
# Main Script
# ============================================================================
# Get service account token from token file
# Reads token from: /workspace/.devcontainer/.op-service-account-token
# Returns: token value or empty string if not found
get_service_account_token() {
    local repo_name="$1"
    local token=""
    
    # Token file location (mounted from workspace)
    local token_file="/workspace/.devcontainer/.op-service-account-token"
    
    debug_log "Reading service account token from file: $token_file"
    
    if [ ! -f "$token_file" ]; then
        debug_log "Token file does not exist: $token_file"
        if [ -n "$repo_name" ]; then
            error_log "Service account token file not found for repository: $repo_name"
        else
            error_log "Service account token file not found: $token_file"
        fi
        error_log "Expected token file at: $token_file"
        error_log "This file should be created by the setup script in .devcontainer/.op-service-account-token"
        return 1
    fi
    
    token=$(cat "$token_file" 2>/dev/null | tr -d '\n\r ')
    
    if [ -z "$token" ]; then
        debug_log "Token file exists but is empty: $token_file"
        error_log "Service account token file is empty: $token_file"
        return 1
    fi
    
    debug_log "Successfully read token from file (length: ${#token})"
    echo "$token"
    return 0
}
