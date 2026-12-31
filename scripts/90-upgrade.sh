#!/usr/bin/env bash
# Upgrade everything: system packages (incl. the vendor repos added by step 50) and flatpaks.
# Last step of bootstrap, and also what the `up` shell command runs. Not part of the container tests
# (tests/docker-test.sh lists its steps explicitly): a full upgrade there is slow and pointless.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
start_log upgrade   # for `up`: in a bootstrap run there is already a log
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro

case "$PKG_MANAGER" in
    apt) sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y ;;
    dnf) sudo dnf upgrade -y && sudo dnf autoremove -y ;;
esac

if have flatpak; then
    flatpak update --user -y
    # --user: our apps are all in the per-user Flathub remote (step 40). Plain `flatpak update`
    # also queries the system "fedora" remote, which can hang for minutes.
    # Updates leave old runtime versions behind (GBs); remove the ones nothing uses.
    flatpak uninstall --user --unused -y
fi

# Docker: show what is using space and let docker ask before pruning (stopped containers,
# unused networks, dangling images). Interactive only; never deletes without a yes.
if have docker && [[ -t 0 ]] && docker info >/dev/null 2>&1; then
    log "Docker disk usage"
    docker system df
    docker system prune || true   # prompts [y/N] itself
fi

log "Upgrade done."
