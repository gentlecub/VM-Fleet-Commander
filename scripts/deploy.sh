#!/bin/bash
# =============================================================================
# VM Fleet Commander - Deployment Script
# =============================================================================
# Purpose: Deploy infrastructure to Azure with validation and confirmation
# Usage:   ./scripts/deploy.sh <environment> [--auto-approve]
# Example: ./scripts/deploy.sh dev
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
readonly EXIT_DEPLOYMENT_ERROR=6

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
VALID_ENVIRONMENTS=("dev" "test" "prod")
DEPLOYMENT_NAME="vmfleet-$(date +%Y%m%d-%H%M%S)"

# Logging configuration
LOG_DIR="${PROJECT_ROOT}/logs"
LOG_FILE="${LOG_DIR}/deploy-$(date +%Y%m%d-%H%M%S).log"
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
        print_error "Script failed with exit code: $exit_code"
        print_info "Check log file: $LOG_FILE"
        print_info "Check deployment status: az deployment sub list --query \"[?starts_with(name, 'vmfleet')]\" -o table"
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

    # File logging (structured)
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
# Retry Function (FINDING-002)
# -----------------------------------------------------------------------------

retry_command() {
    local max_attempts=${RETRY_MAX:-3}
    local delay=${RETRY_DELAY:-5}
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        if "$@"; then
            return 0
        fi

        if [[ $attempt -lt $max_attempts ]]; then
            print_warning "Attempt $attempt/$max_attempts failed. Retrying in ${delay}s..."
            sleep $delay
            delay=$((delay * 2))
        fi
        attempt=$((attempt + 1))
    done

    print_error "Command failed after $max_attempts attempts"
    return 1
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
# Azure Error Handler (FINDING-005)
# -----------------------------------------------------------------------------

handle_azure_error() {
    local output=$1
    local operation=$2

    if echo "$output" | grep -q "AuthorizationFailed"; then
        print_error "$operation failed: Permission denied"
        print_info "Ensure you have Contributor role on the subscription"
        return $EXIT_AUTH_ERROR
    elif echo "$output" | grep -q "QuotaExceeded"; then
        print_error "$operation failed: Resource quota exceeded"
        print_info "Request quota increase or try different region"
        return $EXIT_DEPLOYMENT_ERROR
    elif echo "$output" | grep -q "InvalidTemplate"; then
        print_error "$operation failed: Template validation error"
        return $EXIT_VALIDATION_ERROR
    else
        print_error "$operation failed with error:"
        echo "$output" | tail -10 >&2
        return $EXIT_DEPLOYMENT_ERROR
    fi
}

# -----------------------------------------------------------------------------
# Input Validation (FINDING-010)
# -----------------------------------------------------------------------------

validate_location() {
    local location=$1
    local valid_pattern='^[a-z0-9]+$'

    if [[ ! $location =~ $valid_pattern ]]; then
        print_error "Invalid location format: $location"
        exit $EXIT_ARG_ERROR
    fi
}

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

show_usage() {
    echo "Usage: $0 <environment> [--auto-approve]"
    echo ""
    echo "Environments:"
    echo "  dev   - Development environment"
    echo "  test  - Testing environment"
    echo "  prod  - Production environment"
    echo ""
    echo "Options:"
    echo "  --auto-approve  Skip confirmation prompt"
    echo ""
    echo "Environment Variables:"
    echo "  VMFLEET_SSH_KEY  - Path to SSH public key (optional)"
    echo "  RETRY_MAX        - Max retry attempts (default: 3)"
    echo "  RETRY_DELAY      - Initial retry delay in seconds (default: 5)"
    echo ""
    echo "Example:"
    echo "  $0 dev"
    echo "  $0 prod --auto-approve"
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
# Parse Arguments
# -----------------------------------------------------------------------------

ENVIRONMENT=""
AUTO_APPROVE=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --auto-approve)
            AUTO_APPROVE=true
            shift
            ;;
        -h|--help)
            show_usage
            ;;
        *)
            if [[ -z "$ENVIRONMENT" ]]; then
                ENVIRONMENT=$1
            fi
            shift
            ;;
    esac
done

# -----------------------------------------------------------------------------
# Main Script
# -----------------------------------------------------------------------------

print_header "VM Fleet Commander - Deployment"

# Check arguments
if [[ -z "${ENVIRONMENT:-}" ]]; then
    print_error "Environment not specified"
    show_usage
fi

# Validate environment
if ! validate_environment "$ENVIRONMENT"; then
    print_error "Invalid environment: $ENVIRONMENT"
    echo "Valid environments: ${VALID_ENVIRONMENTS[*]}"
    exit $EXIT_ARG_ERROR
fi

print_info "Environment: $ENVIRONMENT"
print_info "Deployment name: $DEPLOYMENT_NAME"
print_info "Project root: $PROJECT_ROOT"

cd "$PROJECT_ROOT"

# -----------------------------------------------------------------------------
# Step 1: Pre-flight Checks
# -----------------------------------------------------------------------------

print_header "Step 1: Pre-flight Checks"

# Check Azure login
if ! az account show &> /dev/null; then
    print_error "Not logged in to Azure. Run: az login"
    exit $EXIT_AUTH_ERROR
fi
print_success "Azure authentication verified"

# Check SSH key (FINDING-006: Check multiple paths)
if SSH_KEY_PATH=$(find_ssh_key); then
    print_success "SSH public key found: $SSH_KEY_PATH"
else
    print_error "No SSH public key found"
    print_info "Checked: ~/.ssh/id_ed25519.pub, ~/.ssh/id_rsa.pub, ~/.ssh/id_ecdsa.pub"
    print_info "Set VMFLEET_SSH_KEY environment variable for custom path"
    print_info "Generate with: ssh-keygen -t ed25519 -C 'vmfleet@azure'"
    exit $EXIT_PREREQ_ERROR
fi

# Get location from parameter file (FINDING-003: POSIX-compatible parsing)
LOCATION=$(sed -n "s/.*param location = '\([^']*\)'.*/\1/p" "environments/${ENVIRONMENT}.bicepparam")
LOCATION=${LOCATION:-eastus}
validate_location "$LOCATION"
print_info "Deployment location: $LOCATION"

# -----------------------------------------------------------------------------
# Step 2: Validate Template
# -----------------------------------------------------------------------------

print_header "Step 2: Validating Template"

print_info "Building Bicep template..."
build_output=$(az bicep build --file main.bicep 2>&1) || {
    print_error "Template has syntax errors"
    echo "$build_output" >&2
    exit $EXIT_VALIDATION_ERROR
}
print_success "Template syntax valid"

print_info "Validating against Azure..."
validation_output=$(az deployment sub validate \
    --location "$LOCATION" \
    --template-file main.bicep \
    --parameters "environments/${ENVIRONMENT}.bicepparam" \
    --parameters adminSshPublicKey="$(cat "$SSH_KEY_PATH")" 2>&1) || {
    print_error "Azure validation failed"
    handle_azure_error "$validation_output" "Validation"
    exit $?
}
print_success "Azure validation passed"

# -----------------------------------------------------------------------------
# Step 3: What-If Analysis
# -----------------------------------------------------------------------------

print_header "Step 3: What-If Analysis"

print_info "Analyzing changes..."
az deployment sub what-if \
    --location "$LOCATION" \
    --template-file main.bicep \
    --parameters "environments/${ENVIRONMENT}.bicepparam" \
    --parameters adminSshPublicKey="$(cat "$SSH_KEY_PATH")"

# -----------------------------------------------------------------------------
# Step 4: Confirmation
# -----------------------------------------------------------------------------

print_header "Step 4: Deployment Confirmation"

if [[ "$ENVIRONMENT" == "prod" ]]; then
    print_warning "WARNING: You are deploying to PRODUCTION!"
fi

echo ""
echo "Deployment Details:"
echo "  Environment:     $ENVIRONMENT"
echo "  Location:        $LOCATION"
echo "  Deployment Name: $DEPLOYMENT_NAME"
echo ""

if [[ "$AUTO_APPROVE" == false ]]; then
    read -p "Do you want to proceed with deployment? (yes/no): " CONFIRM
    if [[ "$CONFIRM" != "yes" ]]; then
        print_warning "Deployment cancelled"
        exit 0
    fi
else
    print_info "Auto-approve enabled, proceeding..."
fi

# -----------------------------------------------------------------------------
# Step 5: Deploy
# -----------------------------------------------------------------------------

print_header "Step 5: Deploying Infrastructure"

print_info "Starting deployment..."
print_info "Log file: $LOG_FILE"
START_TIME=$(date +%s)

# Deploy with retry for transient failures (FINDING-002)
deployment_output=$(retry_command az deployment sub create \
    --location "$LOCATION" \
    --template-file main.bicep \
    --parameters "environments/${ENVIRONMENT}.bicepparam" \
    --parameters adminSshPublicKey="$(cat "$SSH_KEY_PATH")" \
    --name "$DEPLOYMENT_NAME" 2>&1) || {
    print_error "Deployment failed"
    handle_azure_error "$deployment_output" "Deployment"
    exit $?
}

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

print_success "Deployment completed in ${DURATION} seconds"

# -----------------------------------------------------------------------------
# Step 6: Show Outputs
# -----------------------------------------------------------------------------

print_header "Step 6: Deployment Outputs"

# Output display with validation (FINDING-008)
display_output() {
    local label=$1
    local query=$2
    local value

    value=$(az deployment sub show \
        --name "$DEPLOYMENT_NAME" \
        --query "$query" \
        --output tsv 2>/dev/null) || true

    if [[ -n "$value" && "$value" != "null" ]]; then
        echo "$label:"
        echo "$value"
    else
        print_warning "$label: Not available"
    fi
    echo ""
}

display_output "Resource Group" "properties.outputs.resourceGroupName.value"
display_output "VM Names" "properties.outputs.vmNames.value"
display_output "Public IP Addresses" "properties.outputs.publicIpAddresses.value"
display_output "SSH Commands" "properties.outputs.sshCommands.value[]"

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------

print_header "Deployment Summary"

print_success "Infrastructure deployed successfully!"
echo ""
echo "Deployment: $DEPLOYMENT_NAME"
echo "Duration:   ${DURATION} seconds"
echo "Log file:   $LOG_FILE"
echo ""
echo "Next steps:"
echo "  1. Connect to VMs using SSH commands above"
echo "  2. Verify resources in Azure Portal"
echo "  3. To destroy: ./scripts/destroy.sh $ENVIRONMENT"
echo ""
