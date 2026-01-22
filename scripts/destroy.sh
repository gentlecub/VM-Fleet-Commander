#!/bin/bash
# =============================================================================
# VM Fleet Commander - Destroy Script
# =============================================================================
# Purpose: Safely destroy deployed infrastructure
# Usage:   ./scripts/destroy.sh <environment> [--auto-approve]
# Example: ./scripts/destroy.sh dev
# =============================================================================

set -euo pipefail  # Strict mode: exit on error, undefined vars, pipe failures

# -----------------------------------------------------------------------------
# Exit Codes
# -----------------------------------------------------------------------------

readonly EXIT_SUCCESS=0
readonly EXIT_ARG_ERROR=2
readonly EXIT_AUTH_ERROR=3
readonly EXIT_TIMEOUT_ERROR=7
readonly EXIT_CANCELLED=8

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
VALID_ENVIRONMENTS=("dev" "test" "prod")

# Timeout configuration (FINDING-007)
MAX_WAIT_SECONDS=${DESTROY_TIMEOUT:-1800}  # 30 minutes default

# Logging configuration
LOG_DIR="${PROJECT_ROOT}/logs"
LOG_FILE="${LOG_DIR}/destroy-$(date +%Y%m%d-%H%M%S).log"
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

    if [[ $exit_code -ne 0 && $exit_code -ne $EXIT_CANCELLED ]]; then
        echo ""
        print_error "Script failed with exit code: $exit_code"
        print_info "Check log file: $LOG_FILE"
        print_info "Check resource group status: az group show --name \$RESOURCE_GROUP"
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
    echo -e "\n${RED}════════════════════════════════════════════════════════════${NC}"
    echo -e "${RED}  $1${NC}"
    echo -e "${RED}════════════════════════════════════════════════════════════${NC}\n"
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
    echo "  --auto-approve  Skip confirmation prompt (DANGEROUS)"
    echo ""
    echo "Environment Variables:"
    echo "  DESTROY_TIMEOUT  - Max wait time in seconds (default: 1800)"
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

print_header "VM Fleet Commander - DESTROY"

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

# Check Azure login
if ! az account show &> /dev/null; then
    print_error "Not logged in to Azure. Run: az login"
    exit $EXIT_AUTH_ERROR
fi

# Get naming parameters (FINDING-003: POSIX-compatible parsing)
PROJECT_NAME=$(sed -n "s/.*param projectName = '\([^']*\)'.*/\1/p" "$PROJECT_ROOT/environments/${ENVIRONMENT}.bicepparam")
PROJECT_NAME=${PROJECT_NAME:-vmfleet}

LOCATION=$(sed -n "s/.*param location = '\([^']*\)'.*/\1/p" "$PROJECT_ROOT/environments/${ENVIRONMENT}.bicepparam")
LOCATION=${LOCATION:-eastus}
validate_location "$LOCATION"

# Derive resource group name (matching naming module logic)
case $LOCATION in
    eastus) REGION_SHORT="eus" ;;
    eastus2) REGION_SHORT="eus2" ;;
    westus) REGION_SHORT="wus" ;;
    westus2) REGION_SHORT="wus2" ;;
    westeurope) REGION_SHORT="weu" ;;
    northeurope) REGION_SHORT="neu" ;;
    *) REGION_SHORT="${LOCATION:0:4}" ;;
esac

RESOURCE_GROUP="rg-${PROJECT_NAME}-${ENVIRONMENT}-${REGION_SHORT}-001"

print_info "Environment: $ENVIRONMENT"
print_info "Resource Group: $RESOURCE_GROUP"

# -----------------------------------------------------------------------------
# Step 1: Check if Resource Group Exists
# -----------------------------------------------------------------------------

print_header "Step 1: Checking Resource Group"

if az group show --name "$RESOURCE_GROUP" &> /dev/null; then
    print_warning "Resource Group '$RESOURCE_GROUP' EXISTS"

    # List resources
    echo ""
    echo "Resources in this group:"
    az resource list \
        --resource-group "$RESOURCE_GROUP" \
        --query "[].{Name:name, Type:type}" \
        --output table
    echo ""
else
    print_info "Resource Group '$RESOURCE_GROUP' does not exist"
    print_success "Nothing to destroy"
    exit 0
fi

# -----------------------------------------------------------------------------
# Step 2: Check for Delete Lock (Production)
# -----------------------------------------------------------------------------

print_header "Step 2: Checking for Locks"

LOCK_NAME="${RESOURCE_GROUP}-delete-lock"
if az lock show --name "$LOCK_NAME" --resource-group "$RESOURCE_GROUP" &> /dev/null; then
    print_warning "Delete lock found: $LOCK_NAME"

    if [[ "$AUTO_APPROVE" == false ]]; then
        read -p "Remove delete lock? (yes/no): " REMOVE_LOCK
        if [[ "$REMOVE_LOCK" == "yes" ]]; then
            print_info "Removing delete lock..."
            az lock delete --name "$LOCK_NAME" --resource-group "$RESOURCE_GROUP"
            print_success "Lock removed"
        else
            print_error "Cannot delete Resource Group with lock in place"
            exit $EXIT_CANCELLED
        fi
    else
        print_info "Auto-approve: Removing delete lock..."
        az lock delete --name "$LOCK_NAME" --resource-group "$RESOURCE_GROUP"
        print_success "Lock removed"
    fi
else
    print_success "No delete lock found"
fi

# -----------------------------------------------------------------------------
# Step 3: Confirmation
# -----------------------------------------------------------------------------

print_header "Step 3: Destruction Confirmation"

echo -e "${RED}"
echo "╔═══════════════════════════════════════════════════════════════╗"
echo "║                        WARNING                                 ║"
echo "║                                                                ║"
echo "║  This action will PERMANENTLY DELETE all resources in:        ║"
echo "║  Resource Group: $RESOURCE_GROUP"
echo "║                                                                ║"
echo "║  This action CANNOT be undone!                                ║"
echo "╚═══════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

if [[ "$ENVIRONMENT" == "prod" ]]; then
    echo -e "${RED}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${RED}║          YOU ARE ABOUT TO DELETE PRODUCTION!                  ║${NC}"
    echo -e "${RED}╚═══════════════════════════════════════════════════════════════╝${NC}"
fi

if [[ "$AUTO_APPROVE" == false ]]; then
    echo ""
    read -p "Type the resource group name to confirm deletion: " CONFIRM_NAME

    if [[ "$CONFIRM_NAME" != "$RESOURCE_GROUP" ]]; then
        print_error "Resource group name does not match. Aborting."
        exit $EXIT_CANCELLED
    fi

    if [[ "$ENVIRONMENT" == "prod" ]]; then
        read -p "Type 'DELETE PRODUCTION' to confirm: " CONFIRM_PROD
        if [[ "$CONFIRM_PROD" != "DELETE PRODUCTION" ]]; then
            print_error "Confirmation failed. Aborting."
            exit $EXIT_CANCELLED
        fi
    fi
else
    print_warning "Auto-approve enabled, proceeding with deletion..."
fi

# -----------------------------------------------------------------------------
# Step 4: Delete Resource Group
# -----------------------------------------------------------------------------

print_header "Step 4: Deleting Resources"

print_info "Deleting Resource Group: $RESOURCE_GROUP"
print_info "This may take several minutes..."
print_info "Timeout: ${MAX_WAIT_SECONDS}s"

START_TIME=$(date +%s)

az group delete \
    --name "$RESOURCE_GROUP" \
    --yes \
    --no-wait

print_info "Deletion initiated (running in background)"
print_info "Waiting for deletion to complete..."

# Wait for deletion with timeout (FINDING-007)
ELAPSED=0
while az group show --name "$RESOURCE_GROUP" &> /dev/null; do
    if [[ $ELAPSED -ge $MAX_WAIT_SECONDS ]]; then
        echo ""
        print_error "Deletion timeout exceeded (${MAX_WAIT_SECONDS}s)"
        print_info "Resource group may still be deleting in background"
        print_info "Check status: az group show --name $RESOURCE_GROUP"
        print_info "Set DESTROY_TIMEOUT environment variable for longer timeout"
        exit $EXIT_TIMEOUT_ERROR
    fi

    printf "\r  Waiting... %ds elapsed (timeout: %ds)" $ELAPSED $MAX_WAIT_SECONDS
    sleep 10
    ELAPSED=$((ELAPSED + 10))
done
echo ""

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

print_success "Resource Group deleted in ${DURATION} seconds"

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------

print_header "Destruction Summary"

print_success "All resources destroyed successfully!"
echo ""
echo "Deleted:   $RESOURCE_GROUP"
echo "Duration:  ${DURATION} seconds"
echo "Log file:  $LOG_FILE"
echo ""
echo "To redeploy: ./scripts/deploy.sh $ENVIRONMENT"
echo ""
