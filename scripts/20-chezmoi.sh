#!/usr/bin/env bash
# Install chezmoi and point it at dotfiles/. Does NOT apply: run
# `chezmoi diff` then `chezmoi apply` yourself so nothing is overwritten blindly.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
export PATH="$BIN_DIR:$PATH"

if ! have chezmoi; then
    log "Installing chezmoi to $BIN_DIR (official installer)"
    mkdir -p "$BIN_DIR"
    curl -fsLS https://get.chezmoi.io | sh -s -- -b "$BIN_DIR"
fi

if [[ -f "$HOME/.config/chezmoi/chezmoi.toml" ]]; then
    log "chezmoi already initialised"
else
    log "Initialising chezmoi with source $ROOT/dotfiles"
    args=(--source "$ROOT/dotfiles")
    # Non-interactive (CI/containers): supply answers via env instead of the prompts.
    if [[ -n "${CHEZMOI_NAME:-}" && -n "${CHEZMOI_EMAIL:-}" ]]; then
        args+=(--promptString "Git author name=$CHEZMOI_NAME,Git author email=$CHEZMOI_EMAIL")
    elif [[ ! -t 0 ]]; then
        die "No TTY: set CHEZMOI_NAME and CHEZMOI_EMAIL to run non-interactively"
    fi
    chezmoi init "${args[@]}"
fi

log "Next: chezmoi diff, then chezmoi apply"
