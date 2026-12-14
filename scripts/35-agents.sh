#!/usr/bin/env bash
# Personal AI agent config (Claude Code, Codex): clones my private vagents-config repo and runs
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
    log "vagents-config: already cloned at $AGENTS_DIR"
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
