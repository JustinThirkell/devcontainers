#!/bin/bash
# Setup Utilities
# Shared utility functions for setup scripts
# Version: 1.0.0

# ============================================================================
# Source Dependencies
# ============================================================================

# This file is sourced by setup scripts, which have already sourced common.sh
# Common.sh includes logging functions, so they should be available here

# ============================================================================
# 1Password CLI Verification
# ============================================================================

# Verify 1Password CLI is working and authenticated with personal account
# This function checks that op CLI is connected and exits with error if not
# Args:
#   $1 - Operation description (e.g., "Vault creation" or "Service account creation")
verify_op_cli_personal_account() {
    local operation="${1:-Operation}"
    
    debug_log "Verifying 1Password CLI connection..."
    if ! op account list >/dev/null 2>&1; then
        error_log "1Password CLI is not connected"
        error_log "Please ensure:"
        error_log "  1. 1Password desktop app is running and up to date"
        error_log "  2. 1Password CLI is authenticated with your personal account"
        error_log "  3. Try running: op account list"
        error_log ""
        error_log "Note: ${operation} requires personal account authentication,"
        error_log "not a service account token. The script has unset OP_SERVICE_ACCOUNT_TOKEN."
        exit 1
    fi
    
    info_log "✓ 1Password CLI is connected (using personal account)"
}
