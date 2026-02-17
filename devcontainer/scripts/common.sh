#!/bin/bash
# Shared Common Utilities
# Provides common functions for repository management, token management, and logging
# Version: 1.0.0

# ============================================================================
# Logging Utilities
# ============================================================================

# Only initialize logging if not already initialized
if [ -z "${COLOR_DEBUG:-}" ]; then
    # Color codes - respect NO_COLOR environment variable
    if [ -t 2 ] && [ "${NO_COLOR:-}" = "" ]; then
        COLOR_DEBUG='\033[0;90m'  # Grey (bright black, works in both dark/light themes)
        COLOR_INFO='\033[0;32m'   # Green
        COLOR_WARN='\033[0;33m'   # Yellow
        COLOR_ERROR='\033[0;31m'  # Red
        COLOR_RESET='\033[0m'     # Reset
    else
        COLOR_DEBUG=''
        COLOR_INFO=''
        COLOR_WARN=''
        COLOR_ERROR=''
        COLOR_RESET=''
    fi

    # Single source of truth: set DEBUG_DEVCONTAINER=true to enable debug logging
    DEBUG=${DEBUG_DEVCONTAINER:-false}

    # Debug logging - only shown if DEBUG=true
    debug_log() {
        if [ "${DEBUG:-false}" = "true" ]; then
            echo -e "${COLOR_DEBUG}[DEBUG]${COLOR_RESET} $*" >&2
        fi
    }

    # Info logging - always shown
    info_log() {
        echo -e "${COLOR_INFO}[INFO]${COLOR_RESET} $*" >&2
    }

    # Warning logging - always shown
    warn_log() {
        echo -e "${COLOR_WARN}[WARN]${COLOR_RESET} $*" >&2
    }

    # Error logging - always shown
    error_log() {
        echo -e "${COLOR_ERROR}[ERROR]${COLOR_RESET} $*" >&2
    }
fi

# ============================================================================
# Repository Name Detection
# ============================================================================

# Determine repository name from git or directory
# Returns: repository name (e.g., "my-repo")
get_repo_name() {
    local repo_name=""

    # Try to get from git remote URL first (works in containers where cwd is /workspace)
    if git rev-parse --show-toplevel &>/dev/null 2>&1; then
        local remote_url=$(git config --get remote.origin.url 2>/dev/null || echo "")
        if [ -n "$remote_url" ]; then
            # Extract repo name from URLs like:
            # - git@github.com:user/repo.git
            # - https://github.com/user/repo.git
            # - git@github.com-{repo}:user/repo.git (SSH alias format)
            # Remove .git suffix, extract last path component
            repo_name=$(echo "$remote_url" | sed -E 's|\.git$||' | sed -E 's|.*[:/]([^/]+)$|\1|')
            # Handle SSH alias format (git@github.com-repo:user/repo.git)
            if [[ "$repo_name" =~ ^github\.com- ]]; then
                repo_name=$(echo "$repo_name" | sed -E 's|^github\.com-||')
            fi
            debug_log "Repository name detected from git remote: $repo_name"
        else
            repo_name=$(basename "$(git rev-parse --show-toplevel)")
            debug_log "Repository name detected from git root: $repo_name"
        fi
    else
        repo_name=$(basename "$PWD")
        debug_log "Repository name detected from directory: $repo_name"
    fi
    echo "${repo_name}"
}

# ============================================================================
# Vault Name Resolution
# ============================================================================

# Get repository-specific vault name
# Returns: vault name in format "Devcontainer {repo-name}"
# Example: "my-repo" -> "Devcontainer my-repo"
get_repo_vault_name() {
    local repo_name="$1"
    if [ -z "$repo_name" ]; then
        error_log "get_repo_vault_name: repo_name is required"
        return 1
    fi
    echo "Devcontainer ${repo_name}"
}

