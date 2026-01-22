#!/bin/bash
# =============================================================================
# VM Fleet Commander - Validation Script
# =============================================================================
# Purpose: Validate Bicep templates and Azure configuration before deployment
# Usage:   ./scripts/validate.sh <environment>
# Example: ./scripts/validate.sh dev
# =============================================================================

set -euo pipefail  # Strict mode: exit on error, undefined vars, pipe failures

# -----------------------------------------------------------------------------
# Exit Codes
# -----------------------------------------------------------------------------

readonly EXIT_SUCCESS=0
readonly EXIT_ARG_ERROR=2
readonly EXIT_AUTH_ERROR=3
readonly EXIT_PREREQ_ERROR=4
readonly EXIT_VALIDATION_ERROR=5

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
VALID_ENVIRONMENTS=("dev" "test" "prod")

# Logging configuration
LOG_DIR="${PROJECT_ROOT}/logs"
LOG_FILE="${LOG_DIR}/validate-$(date +%Y%m%d-%H%M%S).log"
mkdir -p "$LOG_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# -----------------------------------------------------------------------------
# Cleanup Handler (FINDING-001)
# -----------------------------------------------------------------------------

cleanup() {
    local exit_code=$?

    if [[ $exit_code -ne 0 ]]; then
        echo ""
        print_error "Validation failed with exit code: $exit_code"
        print_info "Check log file: $LOG_FILE"
    fi

    exit $exit_code
}
trap cleanup EXIT INT TERM

# -----------------------------------------------------------------------------
# Logging Functions (FINDING-004)
# -----------------------------------------------------------------------------

log_message() {
    local level=$1
    local message=$2
    local timestamp
    timestamp=$(date -Iseconds)

    echo "[${timestamp}] [${level}] ${message}" >> "$LOG_FILE"
}

print_header() {
    echo -e "\n${BLUE}════════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}════════════════════════════════════════════════════════════${NC}\n"
    log_message "INFO" "=== $1 ==="
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
    log_message "INFO" "[SUCCESS] $1"
}

print_error() {
    echo -e "${RED}✗ $1${NC}" >&2
    log_message "ERROR" "$1"
}

print_warning() {
    echo -e "${YELLOW}! $1${NC}"
    log_message "WARN" "$1"
}

print_info() {
    echo -e "${CYAN}→ $1${NC}"
    log_message "INFO" "$1"
}

# -----------------------------------------------------------------------------
# SSH Key Finder (FINDING-006)
# -----------------------------------------------------------------------------

find_ssh_key() {
    local key_paths=(
        "${VMFLEET_SSH_KEY:-}"
        "$HOME/.ssh/id_ed25519.pub"
        "$HOME/.ssh/id_rsa.pub"
        "$HOME/.ssh/id_ecdsa.pub"
    )

    for key_path in "${key_paths[@]}"; do
        if [[ -n "$key_path" && -f "$key_path" ]]; then
            echo "$key_path"
            return 0
        fi
    done

    return 1
}

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

show_usage() {
    echo "Usage: $0 <environment>"
    echo ""
    echo "Environments:"
    echo "  dev   - Development environment"
    echo "  test  - Testing environment"
    echo "  prod  - Production environment"
    echo ""
    echo "Environment Variables:"
    echo "  VMFLEET_SSH_KEY  - Path to SSH public key (optional)"
    echo ""
    echo "Example:"
    echo "  $0 dev"
    exit $EXIT_ARG_ERROR
}

validate_environment() {
    local env=$1
    for valid_env in "${VALID_ENVIRONMENTS[@]}"; do
        if [[ "$env" == "$valid_env" ]]; then
            return 0
        fi
    done
    return 1
}

# -----------------------------------------------------------------------------
# Main Script
# -----------------------------------------------------------------------------

print_header "VM Fleet Commander - Validation"

# Check arguments
if [[ $# -lt 1 ]]; then
    print_error "Environment not specified"
    show_usage
fi

ENVIRONMENT=$1

# Validate environment
if ! validate_environment "$ENVIRONMENT"; then
    print_error "Invalid environment: $ENVIRONMENT"
    echo "Valid environments: ${VALID_ENVIRONMENTS[*]}"
    exit $EXIT_ARG_ERROR
fi

print_info "Environment: $ENVIRONMENT"
print_info "Project root: $PROJECT_ROOT"

# -----------------------------------------------------------------------------
# Step 1: Check Prerequisites
# -----------------------------------------------------------------------------

print_header "Step 1: Checking Prerequisites"

# Check Azure CLI
if command -v az &> /dev/null; then
    AZ_VERSION=$(az version --query '"azure-cli"' -o tsv 2>/dev/null) || AZ_VERSION="unknown"
    print_success "Azure CLI installed (v$AZ_VERSION)"
else
    print_error "Azure CLI not installed"
    echo "Install from: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
    exit $EXIT_PREREQ_ERROR
fi

# Check Bicep CLI (FINDING-003: POSIX-compatible version extraction)
if az bicep version &> /dev/null; then
    BICEP_VERSION=$(az bicep version 2>&1 | sed -n 's/.*Bicep CLI version \([0-9.]*\).*/\1/p')
    BICEP_VERSION=${BICEP_VERSION:-installed}
    print_success "Bicep CLI installed (v$BICEP_VERSION)"
else
    print_warning "Bicep CLI not installed, installing..."
    az bicep install
    print_success "Bicep CLI installed"
fi

# Check Azure login
if az account show &> /dev/null; then
    ACCOUNT_NAME=$(az account show --query name -o tsv 2>/dev/null) || ACCOUNT_NAME="unknown"
    SUBSCRIPTION_ID=$(az account show --query id -o tsv 2>/dev/null) || SUBSCRIPTION_ID="unknown"
    print_success "Logged in to Azure"
    print_info "Account: $ACCOUNT_NAME"
    print_info "Subscription: $SUBSCRIPTION_ID"
else
    print_error "Not logged in to Azure"
    echo "Run: az login"
    exit $EXIT_AUTH_ERROR
fi

# -----------------------------------------------------------------------------
# Step 2: Check Required Files
# -----------------------------------------------------------------------------

print_header "Step 2: Checking Required Files"

REQUIRED_FILES=(
    "main.bicep"
    "environments/${ENVIRONMENT}.bicepparam"
    "modules/naming/naming.bicep"
    "modules/resource-group/resource-group.bicep"
    "modules/network/vnet.bicep"
    "modules/security/nsg.bicep"
    "modules/compute/vm-fleet.bicep"
)

ALL_FILES_EXIST=true
for file in "${REQUIRED_FILES[@]}"; do
    if [[ -f "$PROJECT_ROOT/$file" ]]; then
        print_success "$file"
    else
        print_error "$file (NOT FOUND)"
        ALL_FILES_EXIST=false
    fi
done

if [[ "$ALL_FILES_EXIST" == false ]]; then
    print_error "Some required files are missing"
    exit $EXIT_PREREQ_ERROR
fi

# -----------------------------------------------------------------------------
# Step 3: Validate Bicep Syntax
# -----------------------------------------------------------------------------

print_header "Step 3: Validating Bicep Syntax"

cd "$PROJECT_ROOT"

build_output=$(az bicep build --file main.bicep 2>&1) || {
    print_error "main.bicep has syntax errors"
    echo "$build_output" >&2
    exit $EXIT_VALIDATION_ERROR
}
print_success "main.bicep syntax is valid"

# -----------------------------------------------------------------------------
# Step 4: Check SSH Key
# -----------------------------------------------------------------------------

print_header "Step 4: Checking SSH Key"

# FINDING-006: Check multiple SSH key paths
if SSH_KEY_PATH=$(find_ssh_key); then
    print_success "SSH public key found: $SSH_KEY_PATH"
else
    print_warning "No SSH public key found"
    print_info "Checked: ~/.ssh/id_ed25519.pub, ~/.ssh/id_rsa.pub, ~/.ssh/id_ecdsa.pub"
    print_info "Set VMFLEET_SSH_KEY environment variable for custom path"
    print_info "Generate with: ssh-keygen -t ed25519 -C 'vmfleet@azure'"
    SSH_KEY_PATH=""
fi

# -----------------------------------------------------------------------------
# Step 5: Validate Against Azure (Optional)
# -----------------------------------------------------------------------------

print_header "Step 5: Azure Validation (What-If Preview)"

# FINDING-003: POSIX-compatible location extraction
LOCATION=$(sed -n "s/.*param location = '\([^']*\)'.*/\1/p" "$PROJECT_ROOT/environments/${ENVIRONMENT}.bicepparam")
LOCATION=${LOCATION:-eastus}

print_info "Location: $LOCATION"
print_info "Running what-if analysis..."

if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
    az deployment sub what-if \
        --location "$LOCATION" \
        --template-file main.bicep \
        --parameters "environments/${ENVIRONMENT}.bicepparam" \
        --parameters adminSshPublicKey="$(cat "$SSH_KEY_PATH")" \
        --no-pretty-print 2>&1 | head -50

    print_success "What-if analysis completed"
else
    print_warning "Skipping what-if (no SSH key)"
    print_info "Provide SSH key to run full validation"
fi

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------

print_header "Validation Summary"

print_success "All validations passed for environment: $ENVIRONMENT"
echo ""
echo "Log file: $LOG_FILE"
echo ""
echo "Next steps:"
echo "  1. Review what-if output above"
echo "  2. Deploy with: ./scripts/deploy.sh $ENVIRONMENT"
echo ""
