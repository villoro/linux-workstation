#!/usr/bin/env bash
# Entry point: detects the distro and runs the install steps.
# Usage: ./bootstrap.sh [--dry-run] [--only 10,20,...]   (--only = step number prefixes)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

DRY_RUN=0
ONLY=""
while (( $# )); do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --only) [[ -n "${2:-}" ]] || die "--only needs a value"; ONLY=",$2,"; shift ;;
        -h|--help) sed -n '2,3p' "${BASH_SOURCE[0]}"; exit 0 ;;
        *) die "Unknown argument: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "Do not run as root; sudo is used where needed."

# Log everything to logs/bootstrap-<timestamp>.log (gitignored); logs/latest.log points at it.
# Skipped for --dry-run and when logs/ is read-only (container tests). sudo and chezmoi prompts still work (they use the terminal directly).
if (( ! DRY_RUN )) && mkdir -p "$ROOT/logs" 2>/dev/null && [[ -w "$ROOT/logs" ]]; then
    LOG_FILE="$ROOT/logs/bootstrap-$(date +%Y%m%d-%H%M%S).log"
    ln -sf "$(basename "$LOG_FILE")" "$ROOT/logs/latest.log"
    exec > >(tee -a "$LOG_FILE") 2>&1
    log "Logging to $LOG_FILE"
fi

detect_distro
log "Detected distro: $DISTRO_ID (package manager: $PKG_MANAGER)"
export ROOT DRY_RUN

# Install steps are added here by later PRs, e.g.:
#   "$ROOT/scripts/10-packages.sh"
shopt -s nullglob
for step in "$ROOT"/scripts/[0-9][0-9]-*.sh; do
    num="$(basename "$step")"; num="${num%%-*}"
    [[ -z "$ONLY" || "$ONLY" == *",$num,"* ]] || continue
    log "Running $(basename "$step")"
    if (( DRY_RUN )); then
        echo "(dry-run) would run $step"
    else
        "$step"
    fi
done

log "Done."
