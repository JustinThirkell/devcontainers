#!/bin/bash
set -euo pipefail

# All-in-One DevContainer Setup Script
# Automates the complete setup process for a new repository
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

# Source common utilities (includes logging)
if [ -f "$REPO_ROOT/devcontainer/scripts/common.sh" ]; then
  source "$REPO_ROOT/devcontainer/scripts/common.sh"
else
  echo "ERROR: Could not find common.sh utilities: $REPO_ROOT/devcontainer/scripts/common.sh" >&2
  exit 1
fi

# ============================================================================
# Functions
# ============================================================================

# Print usage information
usage() {
  cat <<EOF
Usage: $0 [options] <target-repo-directory> [example-name]

Automates the complete DevContainer setup process for a repository.

Steps:
  1. Create 1Password vault
  2. Create 1Password service account
  3. Create GitHub deploy key (optionally also for a dotfiles repo)
  4. Create GitHub signing key (for git commit signing)
  5. Create Claude API key (interactive)
  6. Copy DevContainer shared infrastructure (and optionally example files)

Arguments:
  target-repo-directory    Path to the target repository directory
  example-name             Optional: example to copy as starting point

Example names: minimal, node, dotnet, node-dotnet, python
If no example name given, only shared infrastructure is copied.

Options:
  --dotfiles-repo OWNER/REPO  Also add the deploy key to a dotfiles repo (read-only)
  --skip-signing-key           Skip step 4 (GitHub signing key creation)
  --skip-claude-key            Skip step 5 (Claude API key creation)
  -h, --help                  Show this help message
  -d, --debug                 Enable debug logging

Environment Variables:
  DEBUG                   Enable debug logging (same as -d)

Examples:
  $0 ~/dev/my-repo node
  $0 --dotfiles-repo user/dotfiles ~/dev/my-repo node
  $0 ~/dev/my-unusual-stack

EOF
}

# ============================================================================
# Main Function
# ============================================================================

main() {
  # Parse arguments
  local TARGET_REPO_DIR=""
  local EXAMPLE_NAME=""
  local DOTFILES_REPO=""
  local SKIP_SIGNING_KEY=false
  local SKIP_CLAUDE_KEY=false
  while [[ $# -gt 0 ]]; do
    case $1 in
    -h | --help)
      usage
      exit 0
      ;;
    -d | --debug)
      DEBUG=true
      export DEBUG=true
      shift
      ;;
    --skip-signing-key)
      SKIP_SIGNING_KEY=true
      shift
      ;;
    --skip-claude-key)
      SKIP_CLAUDE_KEY=true
      shift
      ;;
    --dotfiles-repo)
      if [ -z "${2:-}" ]; then
        error_log "--dotfiles-repo requires an OWNER/REPO argument"
        exit 1
      fi
      DOTFILES_REPO="$2"
      shift 2
      ;;
    *)
      if [ -z "$TARGET_REPO_DIR" ]; then
        TARGET_REPO_DIR="$1"
      elif [ -z "$EXAMPLE_NAME" ]; then
        EXAMPLE_NAME="$1"
      else
        error_log "Unexpected argument: $1"
        usage
        exit 1
      fi
      shift
      ;;
    esac
  done

  # Check if target directory was provided
  if [ -z "$TARGET_REPO_DIR" ]; then
    error_log "Target repository directory is required"
    usage
    exit 1
  fi

  # Validate and resolve target directory
  if [ ! -d "$TARGET_REPO_DIR" ]; then
    error_log "Target repository directory does not exist: $TARGET_REPO_DIR"
    exit 1
  fi

  TARGET_REPO_DIR=$(cd "$TARGET_REPO_DIR" && pwd)
  info_log "Target repository: $TARGET_REPO_DIR"
  if [ -n "$EXAMPLE_NAME" ]; then
    info_log "Example: $EXAMPLE_NAME"
  fi

  # Verify it's a git repository
  if ! git -C "$TARGET_REPO_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    error_log "Target directory is not a git repository: $TARGET_REPO_DIR"
    exit 1
  fi

  # Validate prerequisites
  validate_prerequisites

  # Get repository name for display
  cd "$TARGET_REPO_DIR"
  local REPO_NAME=$(get_repo_name)
  if [ -z "$REPO_NAME" ]; then
    error_log "Failed to determine repository name"
    exit 1
  fi

  info_log "Repository: $REPO_NAME"
  info_log ""
  info_log "Starting automated setup process..."
  info_log ""

  # ============================================================================
  # Step 1: Create 1Password Vault
  # ============================================================================

  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log "Step 1/5: Creating 1Password vault"
  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  cd "$TARGET_REPO_DIR"
  if ! "$SCRIPT_DIR/op-vault.sh"; then
    error_log "Failed to create 1Password vault"
    exit 1
  fi

  info_log "✓ Step 1 complete: 1Password vault ready"
  info_log ""

  # ============================================================================
  # Step 2: Create 1Password Service Account
  # ============================================================================

  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log "Step 2/5: Creating 1Password service account"
  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  cd "$TARGET_REPO_DIR"
  if ! "$SCRIPT_DIR/op-service-account.sh"; then
    error_log "Failed to create 1Password service account"
    exit 1
  fi

  info_log "✓ Step 2 complete: Service account created"
  info_log ""

  # ============================================================================
  # Step 3: Create GitHub Deploy Key
  # ============================================================================

  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log "Step 3/5: Creating GitHub deploy key"
  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  cd "$TARGET_REPO_DIR"
  local DEPLOY_KEY_ARGS=()
  if [ -n "$DOTFILES_REPO" ]; then
    DEPLOY_KEY_ARGS+=(--dotfiles-repo "$DOTFILES_REPO")
  fi
  if ! "$SCRIPT_DIR/github-deploy-key.sh" "${DEPLOY_KEY_ARGS[@]+"${DEPLOY_KEY_ARGS[@]}"}"; then
    error_log "Failed to create GitHub deploy key"
    exit 1
  fi

  info_log "✓ Step 3 complete: GitHub deploy key created"
  info_log ""

  # ============================================================================
  # Step 4: Create GitHub Signing Key
  # ============================================================================

  if [ "$SKIP_SIGNING_KEY" = true ]; then
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log "Step 4/6: Skipping GitHub signing key (--skip-signing-key)"
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log ""
  else
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log "Step 4/6: Creating GitHub signing key"
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    cd "$TARGET_REPO_DIR"
    if ! "$SCRIPT_DIR/github-signing-key.sh"; then
      error_log "Failed to create GitHub signing key"
      exit 1
    fi

    info_log "✓ Step 4 complete: GitHub signing key created"
    info_log ""
  fi

  # ============================================================================
  # Step 5: Create Claude API Key
  # ============================================================================

  if [ "$SKIP_CLAUDE_KEY" = true ]; then
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log "Step 5/6: Skipping Claude API key (--skip-claude-key)"
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log ""
  else
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log "Step 5/6: Creating Claude API key"
    info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info_log ""
    info_log "This step requires manual interaction:"
    info_log "  1. Go to https://console.anthropic.com"
    info_log "  2. Navigate to API Keys"
    info_log "  3. Click Create Key"
    info_log "  4. Name the key: ${REPO_NAME} $(date +%Y%m%d)"
    info_log "  5. Copy the API key (starts with sk-ant-)"
    info_log "  6. Paste it when prompted below"
    info_log ""

    cd "$TARGET_REPO_DIR"
    if ! "$SCRIPT_DIR/claude-api-key.sh"; then
      error_log "Failed to create Claude API key"
      exit 1
    fi

    info_log "✓ Step 5 complete: Claude API key stored"
    info_log ""
  fi

  # ============================================================================
  # Step 6: Initialize DevContainer
  # ============================================================================

  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log "Step 6/6: Initializing DevContainer"
  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  cd "$TARGET_REPO_DIR"
  if ! "$SCRIPT_DIR/init-devcontainer.sh" "$TARGET_REPO_DIR" "${EXAMPLE_NAME:-}"; then
    error_log "Failed to initialize DevContainer"
    exit 1
  fi

  info_log "✓ Step 6 complete: DevContainer initialized"
  info_log ""

  # ============================================================================
  # Success Summary
  # ============================================================================

  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log "✓ Setup Complete!"
  info_log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  info_log ""
  info_log "All setup steps completed successfully!"
  info_log ""
  info_log "Next steps:"
  if [ -n "$EXAMPLE_NAME" ]; then
    info_log "  1. Customize the Dockerfile for your repo's specific needs"
    info_log "  2. Add GIT_USER_NAME and GIT_USER_EMAIL to .devcontainer/config.local"
  else
    info_log "  1. Create .devcontainer/Dockerfile (use examples/ as reference)"
    info_log "  2. Create .devcontainer/devcontainer.json (use examples/ as reference)"
    info_log "  3. Add GIT_USER_NAME and GIT_USER_EMAIL to .devcontainer/config.local"
  fi
  info_log "  5. Open repository in VSCode and 'Reopen in Container'"
  info_log ""
  info_log "Repository: $REPO_NAME"
  info_log ""
}

# ============================================================================
# Helper Functions
# ============================================================================

# Validate prerequisites
validate_prerequisites() {
  info_log "Validating prerequisites..."

  local missing_tools=()

  if ! command -v op &>/dev/null; then
    missing_tools+=("op (1Password CLI)")
  fi

  if ! command -v gh &>/dev/null; then
    missing_tools+=("gh (GitHub CLI)")
  fi

  if ! command -v jq &>/dev/null; then
    missing_tools+=("jq")
  fi

  if ! command -v docker &>/dev/null; then
    missing_tools+=("docker")
  fi

  if [ ${#missing_tools[@]} -gt 0 ]; then
    error_log "Missing required tools:"
    for tool in "${missing_tools[@]}"; do
      error_log "  - $tool"
    done
    exit 1
  fi

  # Verify 1Password CLI is authenticated
  if ! op account list >/dev/null 2>&1; then
    error_log "1Password CLI is not authenticated"
    error_log "Please run: op account list"
    exit 1
  fi

  # Verify GitHub CLI is authenticated
  if ! gh auth status >/dev/null 2>&1; then
    error_log "GitHub CLI is not authenticated"
    error_log "Please run: gh auth status"
    exit 1
  fi

  info_log "✓ All prerequisites met"
}

# ============================================================================
# Script Entry Point
# ============================================================================

main "$@"
