#!/usr/bin/env bash
# Personal AI agent config (Claude Code, Codex): clones (or updates) my private vagents-config repo and runs
# its install.sh, which symlinks it into ~/.claude, ~/.codex and ~/.agents.
# The repo is private, so cloning needs GitHub access (manual step: `gh auth login`). Without it,
# this step warns and skips; re-run it with `./bootstrap.sh --only 35` after logging in.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

AGENTS_REPO="${AGENTS_REPO:-git@github.com:villoro/vagents-config.git}"
AGENTS_DIR="${AGENTS_DIR:-$HOME/GIT/vagents-config}"

have git || die "git is required (run 10-packages.sh first)"

if [[ -d "$AGENTS_DIR/.git" ]]; then
    # Update it, or a machine would keep the old rules and skills forever. Never touches a branch or local changes.
    if [[ "$(git -C "$AGENTS_DIR" branch --show-current)" == main ]] &&
        GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes" git -C "$AGENTS_DIR" pull -q --ff-only; then
        log "vagents-config: up to date at $AGENTS_DIR"
    else
        warn "vagents-config: not updated (not on main, local changes or no GitHub access). Installing it as it is"
    fi
else
    log "vagents-config: cloning into $AGENTS_DIR"
    mkdir -p "$(dirname "$AGENTS_DIR")"
    # Never prompt: on a fresh machine there are no GitHub credentials yet.
    if ! GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" \
        git clone -q "$AGENTS_REPO" "$AGENTS_DIR"; then
        warn "vagents-config: cannot clone (no GitHub access yet?). Run 'gh auth login', then: ./bootstrap.sh --only 35"
        exit 0
    fi
fi

"$AGENTS_DIR/install.sh"
