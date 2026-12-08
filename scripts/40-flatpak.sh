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

# VLC as the default video player (mp4, mkv, wmv, ...). Rewrites only these MIME types in
# ~/.config/mimeapps.list, so it is safe to re-run and leaves other defaults alone.
if have xdg-mime && flatpak info --user org.videolan.VLC >/dev/null 2>&1; then
    while read -r mime; do
        xdg-mime default org.videolan.VLC.desktop "$mime"
    done < <(read_list "$ROOT/packages/video-mimes.txt")
    log "VLC: set as default for video types"
fi
