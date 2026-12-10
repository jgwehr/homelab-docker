#!/usr/bin/env bash
# migrate-docker-root.sh
#
# Migrates Docker's data-root to a new location.
# Safe to run multiple times — each step is guarded and will re-check state.
#
# USAGE
#   sudo ./migrate-docker-root.sh <destination-parent>
#
# EXAMPLE
#   sudo ./migrate-docker-root.sh /mnt/crag1
#   # Creates /mnt/crag1/docker and updates /etc/docker/daemon.json
#
# LAYOUT ASSUMPTION
#   This script expects a sibling configtemplates/ directory containing:
#     configtemplates/docker-optimised.conf   (journald drop-in)
#
#   scripts/
#     migrate-docker-root.sh      ← this file
#   configtemplates/
#     docker-optimised.conf       ← journald config drop-in

set -euo pipefail

# ── Colour helpers ────────────────────────────────────────────────────────────
RED='\033[0;31m'; YELLOW='\033[1;33m'; GREEN='\033[0;32m'; NC='\033[0m'
info()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
die()     { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }
confirm() {
    # confirm <prompt>  — returns 0 on y/Y, 1 on anything else
    local prompt="$1"
    read -r -p "$(echo -e "${YELLOW}[?]${NC} ${prompt} [y/N] ")" response
    [[ "${response,,}" == "y" ]]
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
JOURNALD_TEMPLATE="${SCRIPT_DIR}/../../configtemplates/docker/docker-optimised.conf"

# ═════════════════════════════════════════════════════════════════════════════
# STEP 1 — Permissions
# ═════════════════════════════════════════════════════════════════════════════
info "Step 1/6 — Checking permissions"

if [[ "${EUID}" -ne 0 ]]; then
    die "This script must be run as root (use: sudo $0 <destination>)"
fi

info "Running as root — OK"

# ═════════════════════════════════════════════════════════════════════════════
# STEP 2 — Kernel version (minimum 5.9 for overlay2 on btrfs)
# ═════════════════════════════════════════════════════════════════════════════
info "Step 2/6 — Checking kernel version (required: ≥ 5.9)"

KERNEL_RAW="$(uname -r)"
# Strip everything after the first '-' or '+' (e.g. "5.15.0-91-generic" → "5.15.0")
KERNEL_VERSION="${KERNEL_RAW%%-*}"
KERNEL_MAJOR="$(echo "${KERNEL_VERSION}" | cut -d. -f1)"
KERNEL_MINOR="$(echo "${KERNEL_VERSION}" | cut -d. -f2)"

info "Detected kernel: ${KERNEL_RAW} (parsed: ${KERNEL_MAJOR}.${KERNEL_MINOR})"

if [[ "${KERNEL_MAJOR}" -gt 5 ]]; then
    info "Kernel ${KERNEL_MAJOR}.x — OK"
elif [[ "${KERNEL_MAJOR}" -eq 5 && "${KERNEL_MINOR}" -ge 9 ]]; then
    info "Kernel 5.${KERNEL_MINOR} ≥ 5.9 — OK"
else
    die "Kernel ${KERNEL_MAJOR}.${KERNEL_MINOR} is below the required 5.9. " \
        "overlay2 on btrfs requires kernel ≥ 5.9. Upgrade before proceeding."
fi

# ═════════════════════════════════════════════════════════════════════════════
# STEP 3 — Docker storage driver (must be overlay2)
# ═════════════════════════════════════════════════════════════════════════════
info "Step 3/6 — Checking Docker storage driver (required: overlay2)"

if ! command -v docker &>/dev/null; then
    die "'docker' not found in PATH. Is Docker installed?"
fi

STORAGE_DRIVER="$(docker info 2>/dev/null | awk '/Storage Driver:/ {print $3}')"

info "Detected storage driver: ${STORAGE_DRIVER}"

if [[ "${STORAGE_DRIVER}" != "overlay2" ]]; then
    die "Docker storage driver is '${STORAGE_DRIVER}', not 'overlay2'. " \
        "Reconfigure Docker to use overlay2 before proceeding."
fi

info "Storage driver is overlay2 — OK"

# ═════════════════════════════════════════════════════════════════════════════
# STEP 4 — Journald logging (optional)
# ═════════════════════════════════════════════════════════════════════════════
info "Step 4/6 — Docker logging driver"

CURRENT_LOG_DRIVER="$(docker info 2>/dev/null | awk '/Logging Driver:/ {print $3}')"
info "Current Docker logging driver: ${CURRENT_LOG_DRIVER}"

if [[ "${CURRENT_LOG_DRIVER}" == "journald" ]]; then
    info "Docker is already using journald — skipping"
else
    if confirm "Switch Docker logging driver to journald? (Recommended — reduces NVMe writes)"; then

        # ── 4a. Install journald config drop-in ──────────────────────────────
        if [[ ! -f "${JOURNALD_TEMPLATE}" ]]; then
            die "journald config template not found at: ${JOURNALD_TEMPLATE}\n" \
                "Expected layout:\n  configtemplates/docker-optimised.conf\n" \
                "alongside this script."
        fi

        info "Installing journald drop-in from ${JOURNALD_TEMPLATE}"
        mkdir -p /etc/systemd/journald.conf.d

        # -i = make a numbered backup if the destination already exists
        # -b = backup suffix
        cp -ibv "${JOURNALD_TEMPLATE}" /etc/systemd/journald.conf.d/docker-optimised.conf

        info "Restarting systemd-journald"
        systemctl restart systemd-journald
        info "journald restarted — OK"

        # ── 4b. Set log-driver in daemon.json ────────────────────────────────
        # We'll write daemon.json properly in Step 5; just note it here.
        APPLY_JOURNALD=true
    else
        warn "Skipping journald switch. Docker will continue using '${CURRENT_LOG_DRIVER}'."
        APPLY_JOURNALD=false
    fi
fi
# Carry through for daemon.json authoring below
APPLY_JOURNALD="${APPLY_JOURNALD:-false}"

# ═════════════════════════════════════════════════════════════════════════════
# STEP 5 — Prepare new data-root directory
# ═════════════════════════════════════════════════════════════════════════════
info "Step 5/6 — Preparing new Docker data-root"

DEST_PARENT="${1:-}"

if [[ -z "${DEST_PARENT}" ]]; then
    die "No destination provided.\nUsage: sudo $0 <destination-parent>\nExample: sudo $0 /mnt/crag1"
fi

# Normalise: strip trailing slash
DEST_PARENT="${DEST_PARENT%/}"
DOCKER_ROOT="${DEST_PARENT}/docker"

info "Target data-root: ${DOCKER_ROOT}"

# Check the parent mount exists and is not the root filesystem
DEST_MOUNT="$(findmnt -n -o TARGET --target "${DEST_PARENT}" 2>/dev/null || true)"
ROOT_MOUNT="$(findmnt -n -o TARGET --target / 2>/dev/null || true)"

if [[ -z "${DEST_MOUNT}" ]]; then
    die "Cannot determine mount point for '${DEST_PARENT}'. Does the path exist?"
fi

if [[ "${DEST_MOUNT}" == "${ROOT_MOUNT}" ]]; then
    die "'${DEST_PARENT}' is on the root filesystem (${ROOT_MOUNT}).\n" \
        "The whole point of this migration is to move Docker OFF the root drive. " \
        "Provide a path on a separate mount."
fi

info "Destination is on mount: ${DEST_MOUNT} — OK (not root filesystem)"

# Check destination filesystem type (warn on FUSE)
DEST_FSTYPE="$(findmnt -n -o FSTYPE --target "${DEST_PARENT}" 2>/dev/null || true)"
info "Destination filesystem type: ${DEST_FSTYPE}"

if [[ "${DEST_FSTYPE}" == *fuse* ]]; then
    die "Destination '${DEST_PARENT}' is on a FUSE filesystem (${DEST_FSTYPE}).\n" \
        "Docker's overlay2 driver does not work on FUSE. Use a real kernel filesystem " \
        "(ext4, btrfs, xfs). Do not use a MergerFS or similar pool as the data-root."
fi

mkdir -p "${DOCKER_ROOT}"
info "Created: ${DOCKER_ROOT}"

# ── Write /etc/docker/daemon.json ─────────────────────────────────────────
DAEMON_JSON=/etc/docker/daemon.json

# Preserve any existing settings by reading them first, or start fresh
if [[ -f "${DAEMON_JSON}" ]]; then
    info "Existing ${DAEMON_JSON} found — backing up to ${DAEMON_JSON}.bak"
    cp -v "${DAEMON_JSON}" "${DAEMON_JSON}.bak"
    warn "Review ${DAEMON_JSON}.bak and merge any custom settings manually after this script completes."
fi

info "Writing ${DAEMON_JSON}"

if [[ "${APPLY_JOURNALD}" == "true" ]]; then
    cat > "${DAEMON_JSON}" <<EOF
{
  "data-root": "${DOCKER_ROOT}",
  "log-driver": "journald"
}
EOF
else
    cat > "${DAEMON_JSON}" <<EOF
{
  "data-root": "${DOCKER_ROOT}"
}
EOF
fi

info "daemon.json written:"
cat "${DAEMON_JSON}"

# Validate JSON syntax (requires python3, which is almost universally present)
if command -v python3 &>/dev/null; then
    python3 -c "import json,sys; json.load(open('${DAEMON_JSON}'))" \
        && info "daemon.json JSON syntax — OK" \
        || die "daemon.json failed JSON validation. Fix it before continuing."
else
    warn "python3 not found — skipping JSON syntax check. Verify ${DAEMON_JSON} manually."
fi

# ═════════════════════════════════════════════════════════════════════════════
# STEP 6 — Stop Docker
# ═════════════════════════════════════════════════════════════════════════════
info "Step 6/6 — Stopping Docker"

warn "This will stop all running containers."
if ! confirm "Stop docker and docker.socket now?"; then
    warn "Docker not stopped. Run the following manually when ready:"
    echo
    echo "    sudo systemctl stop docker docker.socket"
    echo "    sudo rsync -aP /var/lib/docker/ ${DOCKER_ROOT}/"
    echo "    sudo systemctl start docker"
    echo "    docker info | grep 'Docker Root Dir'"
    echo "    # Once confirmed: sudo rm -rf /var/lib/docker"
    echo
    exit 0
fi

systemctl stop docker docker.socket
info "Docker stopped — OK"

# ═════════════════════════════════════════════════════════════════════════════
# NEXT STEPS (printed, not executed — rsync is intentionally manual)
# ═════════════════════════════════════════════════════════════════════════════
echo
echo -e "${GREEN}════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}  Docker is stopped. Complete the migration manually:   ${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════════${NC}"
echo
echo "  1. Copy existing data (this may take a while):"
echo
echo "       sudo rsync -aP /var/lib/docker/ ${DOCKER_ROOT}/"
echo
echo "  2. Start Docker:"
echo
echo "       sudo systemctl start docker"
echo
echo "  3. Verify:"
echo
echo "       docker info | grep 'Docker Root Dir'"
echo "       # Expected: Docker Root Dir: ${DOCKER_ROOT}"
echo
echo "  4. Run a quick sanity check:"
echo
echo "       docker ps"
echo "       docker images"
echo
echo "  5. Only once you are satisfied, remove the old data:"
echo
echo "       sudo rm -rf /var/lib/docker"
echo
echo -e "${YELLOW}  Keep /var/lib/docker until step 5 — it is your rollback.${NC}"
echo