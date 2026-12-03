#!/usr/bin/env bash
# Install Flatpak, enable Flathub (per-user) and install packages/flatpak.txt.
# Safe to re-run. Honors FLATPAK_USER_DIR / FLATPAK_LIST for testing.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro

LIST="${FLATPAK_LIST:-$ROOT/packages/flatpak.txt}"
[[ -r "$LIST" ]] || die "Missing list: $LIST"

if ! have flatpak; then
    log "Installing flatpak"
    case "$PKG_MANAGER" in
        apt) sudo apt-get update && sudo apt-get install -y flatpak ;;
        dnf) sudo dnf install -y flatpak ;;
    esac
fi

# --user: no root needed. On Fedora this also avoids its filtered system Flathub remote.
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

mapfile -t apps < <(read_list "$LIST")
for app in "${apps[@]}"; do
    if flatpak info --user "$app" >/dev/null 2>&1; then
        log "$app: already installed"
    else
        log "$app: installing"
        flatpak install --user --noninteractive flathub "$app"
    fi
done

install_dropbox_tray_icons
