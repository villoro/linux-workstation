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

# Logs are mandatory: this stops here if the log can't be written. --dry-run changes nothing, so it has none.
# sudo and chezmoi prompts still work (they use the terminal directly).
(( DRY_RUN )) || start_log bootstrap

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
