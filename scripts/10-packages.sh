#!/usr/bin/env bash
# Install base packages from packages/<apt|dnf>.txt. Safe to re-run.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro

list="$ROOT/packages/$PKG_MANAGER.txt"
[[ -r "$list" ]] || die "Missing package list: $list"
mapfile -t pkgs < <(read_list "$list")
(( ${#pkgs[@]} )) || { log "No packages listed in $list"; exit 0; }

log "Installing ${#pkgs[@]} packages with $PKG_MANAGER"
case "$PKG_MANAGER" in
    apt)
        sudo apt-get update
        sudo apt-get install -y "${pkgs[@]}"
        ;;
    dnf)
        sudo dnf install -y "${pkgs[@]}"
        ;;
    *) die "Unsupported package manager: $PKG_MANAGER" ;;
esac
