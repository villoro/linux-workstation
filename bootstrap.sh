#!/usr/bin/env bash
# Entry point: detects the distro and runs the install steps.
# Usage: ./bootstrap.sh [--dry-run]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        -h|--help) sed -n '2,3p' "${BASH_SOURCE[0]}"; exit 0 ;;
        *) die "Unknown argument: $arg" ;;
    esac
done

[[ $EUID -ne 0 ]] || die "Do not run as root; sudo is used where needed."

detect_distro
log "Detected distro: $DISTRO_ID (package manager: $PKG_MANAGER)"
export ROOT DRY_RUN

# Install steps are added here by later PRs, e.g.:
#   "$ROOT/scripts/10-packages.sh"
shopt -s nullglob
for step in "$ROOT"/scripts/[0-9][0-9]-*.sh; do
    log "Running $(basename "$step")"
    if (( DRY_RUN )); then
        echo "(dry-run) would run $step"
    else
        "$step"
    fi
done

log "Done."
