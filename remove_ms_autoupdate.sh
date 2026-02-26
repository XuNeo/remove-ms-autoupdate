#!/bin/bash
#
# remove_ms_autoupdate.sh
# Completely remove Microsoft AutoUpdate from macOS.
#
# Usage:
#   chmod +x remove_ms_autoupdate.sh
#   sudo ./remove_ms_autoupdate.sh
#
# Must be run as root (sudo) because some files live in /Library.

set -euo pipefail

# ── Colors ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m' # No Color

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; }

# ── Preflight ───────────────────────────────────────────────────────────────
if [[ "$(uname -s)" != "Darwin" ]]; then
    error "This script only runs on macOS."
    exit 1
fi

if [[ $EUID -ne 0 ]]; then
    error "Please run with sudo:  sudo $0"
    exit 1
fi

# Resolve the real home dir of the invoking user (not root).
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(dscl . -read "/Users/${REAL_USER}" NFSHomeDirectory 2>/dev/null | awk '{print $2}')
if [[ -z "$REAL_HOME" || ! -d "$REAL_HOME" ]]; then
    REAL_HOME="/Users/${REAL_USER}"
fi

info "Running as root. Target user: ${REAL_USER} (${REAL_HOME})"

# ── Counters ────────────────────────────────────────────────────────────────
removed=0
skipped=0

remove_path() {
    local target="$1"
    if [[ -e "$target" || -L "$target" ]]; then
        rm -rf "$target"
        info "Removed: $target"
        ((removed++)) || true
    else
        ((skipped++)) || true
    fi
}

# ── 1. Kill running processes ───────────────────────────────────────────────
info "Killing Microsoft AutoUpdate processes..."
for proc in "Microsoft AutoUpdate" "Microsoft Update Assistant" "com.microsoft.autoupdate"; do
    pkill -f "$proc" 2>/dev/null && warn "Killed: $proc" || true
done
# Give processes a moment to die
sleep 1

# ── 2. Unload LaunchAgents / LaunchDaemons ──────────────────────────────────
info "Unloading launch agents and daemons..."

LAUNCH_PLISTS=(
    "${REAL_HOME}/Library/LaunchAgents/com.microsoft.update.agent.plist"
    "/Library/LaunchAgents/com.microsoft.update.agent.plist"
    "/Library/LaunchDaemons/com.microsoft.autoupdate.helper.plist"
)

for plist in "${LAUNCH_PLISTS[@]}"; do
    if [[ -f "$plist" ]]; then
        launchctl unload -w "$plist" 2>/dev/null && info "Unloaded: $plist" || warn "Could not unload: $plist (may already be unloaded)"
    fi
done

# ── 3. Remove files ────────────────────────────────────────────────────────
info "Removing Microsoft AutoUpdate files..."

# Main application bundle
remove_path "/Library/Application Support/Microsoft/MAU2.0"

# LaunchAgent / LaunchDaemon plists
for plist in "${LAUNCH_PLISTS[@]}"; do
    remove_path "$plist"
done

# Privileged helper
remove_path "/Library/PrivilegedHelperTools/com.microsoft.autoupdate.helper"

# User-level preferences
PREFS=(
    "${REAL_HOME}/Library/Preferences/com.microsoft.autoupdate2.plist"
    "${REAL_HOME}/Library/Preferences/com.microsoft.autoupdate.fba.plist"
)
for p in "${PREFS[@]}"; do
    remove_path "$p"
done

# Caches, logs, cookies (glob patterns)
while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find "${REAL_HOME}/Library/Caches" -maxdepth 1 -iname "com.microsoft.autoupdate*" -print0 2>/dev/null || true)

while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find "${REAL_HOME}/Library/Logs" -maxdepth 2 -ipath "*/Microsoft/autoupdate*" -print0 2>/dev/null || true)

while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find "${REAL_HOME}/Library/Cookies" -maxdepth 1 -iname "com.microsoft.autoupdate*" -print0 2>/dev/null || true)

# Group containers and Application Scripts
while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find "${REAL_HOME}/Library/Group Containers" -maxdepth 1 -iname "*autoupdate*" -print0 2>/dev/null || true)

while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find "${REAL_HOME}/Library/Application Scripts" -maxdepth 1 -iname "*autoupdate*" -print0 2>/dev/null || true)

# Receipts (installer records)
while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find /var/db/receipts -maxdepth 1 -iname "com.microsoft.autoupdate*" -print0 2>/dev/null || true)
while IFS= read -r -d '' f; do
    remove_path "$f"
done < <(find /var/db/receipts -maxdepth 1 -iname "com.microsoft.package.Microsoft_AutoUpdate*" -print0 2>/dev/null || true)

# ── 4. Forget installer packages ───────────────────────────────────────────
info "Cleaning installer package receipts..."
for pkg in $(pkgutil --pkgs 2>/dev/null | grep -i "autoupdate" | grep -i "microsoft" || true); do
    pkgutil --forget "$pkg" 2>/dev/null && info "Forgot package: $pkg" || true
done

# ── 5. Verify ──────────────────────────────────────────────────────────────
info "Verifying removal..."
leftover=0

if pgrep -f "Microsoft AutoUpdate" >/dev/null 2>&1; then
    warn "Process still running: Microsoft AutoUpdate"
    ((leftover++)) || true
fi

if [[ -d "/Library/Application Support/Microsoft/MAU2.0" ]]; then
    warn "Directory still exists: /Library/Application Support/Microsoft/MAU2.0"
    ((leftover++)) || true
fi

# ── Summary ─────────────────────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
info "Removed:  ${removed} item(s)"
info "Skipped:  ${skipped} item(s) (not found)"
if [[ $leftover -gt 0 ]]; then
    warn "Leftovers: ${leftover} — a reboot may be needed."
else
    info "Microsoft AutoUpdate has been completely removed. ✓"
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
