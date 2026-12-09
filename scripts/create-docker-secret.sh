#!/bin/bash
#
# secure_key_writer.sh
# Writes a private key to a protected directory with controlled permissions
#
# Usage: ./secure_key_writer.sh <key_string> <filename> <directory>
#
# The directory must already exist with chmod 600 permissions.
# The script temporarily elevates permissions to write, then restores 600.
#

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

# Cleanup function to restore permissions on failure
cleanup_on_failure() {
    if [[ -n "$TARGET_DIR" ]]; then
        log_warn "Restoring directory permissions..."
        sudo chmod 600 "$TARGET_DIR" 2>/dev/null || true
        # Try to remove the file if partially written
        if [[ -f "$FULL_PATH" ]]; then
            sudo rm -f "$FULL_PATH" 2>/dev/null || true
        fi
    fi
}

# Trap to ensure cleanup on script exit/failure
trap 'if [[ $? -ne 0 ]]; then cleanup_on_failure; fi' EXIT

# Validate arguments
validate_args() {
    if [[ $# -ne 3 ]]; then
        log_error "Usage: $0 <key_string> <filename> <directory>"
        log_error "Example: $0 \"-----BEGIN RSA PRIVATE KEY-----...\" \"mykey\" \"/secure/storage\""
        exit 1
    fi

    KEY_STRING="$1"
    FILENAME="$2"
    TARGET_DIR="$3"

    # Validate key string is not empty
    if [[ -z "$KEY_STRING" ]]; then
        log_error "Key string cannot be empty"
        exit 1
    fi

    # Validate filename is not empty and doesn't contain path separators
    if [[ -z "$FILENAME" ]]; then
        log_error "Filename cannot be empty"
        exit 1
    fi

    if [[ "$FILENAME" == */* ]] || [[ "$FILENAME" == *..* ]]; then
        log_error "Filename must be a simple name without path components"
        exit 1
    fi

    # Validate directory exists
    if [[ ! -d "$TARGET_DIR" ]]; then
        log_error "Directory '$TARGET_DIR' does not exist"
        exit 1
    fi

    # Get absolute path
    TARGET_DIR="$(realpath "$TARGET_DIR")"
    FULL_PATH="${TARGET_DIR}/${FILENAME}.txt"
}

# Check current permissions
check_permissions() {
    log_info "Checking directory permissions..."
    CURRENT_PERMS=$(stat -c %a "$TARGET_DIR" 2>/dev/null)
    log_info "Current directory permissions: $CURRENT_PERMS"

    if [[ "$CURRENT_PERMS" != "600" ]]; then
        log_warn "Directory permissions are not 600 (currently $CURRENT_PERMS)"
        log_warn "Script expects 600 permissions as per your specification"
        read -p "Continue anyway? [y/N] " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
}

# Write the key to the file
write_key() {
    log_info "Writing key to $FULL_PATH"
    log_info "Temporarily modifying directory permissions for write access..."

    # Temporarily grant execute permission to enter directory and write
    # Note: chmod 700 allows owner to traverse and write
    sudo chmod 700 "$TARGET_DIR" || {
        log_error "Failed to modify directory permissions"
        exit 1
    }

    # Write the key to file with restricted permissions
    echo "$KEY_STRING" | sudo tee "$FULL_PATH" > /dev/null || {
        log_error "Failed to write key to file"
        exit 1
    }

    # Set restrictive permissions on the file itself
    sudo chmod 600 "$FULL_PATH" || {
        log_warn "Warning: Could not set file permissions to 600"
    }

    log_info "Key successfully written to $FULL_PATH"
}

# Restore directory permissions
restore_permissions() {
    log_info "Restoring directory permissions to 600..."
    sudo chmod 600 "$TARGET_DIR" || {
        log_error "Failed to restore directory permissions"
        exit 1
    }

    # Verify restoration
    RESTORED_PERMS=$(stat -c %a "$TARGET_DIR" 2>/dev/null)
    if [[ "$RESTORED_PERMS" == "600" ]]; then
        log_info "Permissions restored successfully: $RESTORED_PERMS"
    else
        log_warn "Permission restoration may have failed: $RESTORED_PERMS"
    fi
}

# Main execution
main() {
    log_info "=== Secure Key Writer ==="
    log_info "Target Directory: $TARGET_DIR"
    log_info "Output File: ${FILENAME}.txt"

    validate_args "$@"
    check_permissions
    write_key
    restore_permissions

    trap - EXIT  # Remove cleanup trap on success

    log_info "=== Operation completed successfully ==="
    echo ""
    log_info "Summary:"
    log_info "  - Key stored at: $FULL_PATH"
    log_info "  - File permissions: 600 (owner read/write only)"
    log_info "  - Directory permissions: 600"
    log_info ""
    log_info "WARNING: Ensure you securely delete any traces of the key from shell history:"
    log_info "  - Run: history -d \$((HISTCMD-1))  # Delete this command from history"
    log_info "  - Or disable history for this session: unset HISTFILE"
}

# Parse arguments
KEY_STRING=""
FILENAME=""
TARGET_DIR=""

main "$@"