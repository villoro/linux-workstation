#!/usr/bin/env bash
# GPU drivers, picked from the hardware actually present, so it is a no-op on machines
# without a matching card (laptops, containers). Safe to re-run.
# Handled: NVIDIA Pascal (GTX 10xx) on apt distros. See docs/nvidia-pascal.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro

if ! have lspci; then
    log "gpu: lspci not available, skipping"
    exit 0
fi

# One line per NVIDIA display device, e.g. "... GP104 [GeForce GTX 1070] (rev a1)".
mapfile -t nvidia < <(lspci -d 10de: | grep -Ei 'vga|3d controller|display' || true)
if (( ${#nvidia[@]} == 0 )); then
    log "gpu: no NVIDIA card, nothing to do"
    exit 0
fi

# Already on the proprietary driver (any branch): leave it alone.
if lsmod 2>/dev/null | grep -q '^nvidia '; then
    log "gpu: NVIDIA proprietary driver already loaded"
    exit 0
fi

if [[ ${nvidia[0]} != *GP10[0-9]* ]]; then
    warn "gpu: NVIDIA card not handled by this script (only Pascal/GTX 10xx): ${nvidia[0]#*: }"
    warn "gpu: install its driver by hand and add the case here"
    exit 0
fi

if [[ $PKG_MANAGER != apt ]]; then
    warn "gpu: Pascal card on $PKG_MANAGER is not scripted (needs RPM Fusion akmod-nvidia-580xx)"
    exit 0
fi

mapfile -t pkgs < <(read_list "$ROOT/packages/nvidia-legacy-apt.txt")
log "gpu: Pascal card (${nvidia[0]#*: }): installing ${pkgs[*]}"
sudo apt-get update
sudo apt-get install -y "${pkgs[@]}"
log "gpu: REBOOT needed to switch from nouveau to the NVIDIA driver."
