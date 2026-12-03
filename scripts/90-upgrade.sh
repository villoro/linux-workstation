#!/usr/bin/env bash
# Upgrade everything: system packages (incl. the vendor repos added by step 50) and flatpaks.
# Last step of bootstrap, and also what the `up` alias runs. Not part of the container tests
# (tests/docker-test.sh lists its steps explicitly): a full upgrade there is slow and pointless.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro

case "$PKG_MANAGER" in
    apt) sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y ;;
    dnf) sudo dnf upgrade -y && sudo dnf autoremove -y ;;
esac

if have flatpak; then
    flatpak update -y
    # Updates leave old runtime versions behind (GBs); remove the ones nothing uses.
    flatpak uninstall --unused -y
    install_dropbox_tray_icons
fi

log "Upgrade done."
