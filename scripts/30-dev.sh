#!/usr/bin/env bash
# Dev tooling that is not in distro repos: uv, nvm + Node, Claude Code, codex, prek.
# Each step is skipped if already present, so re-running is safe.
# These use the vendors' official installers (curl | sh); review versions below.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

NVM_VERSION="v0.41.0"
NODE_VERSION="24"   # major version installed via nvm

export PATH="$HOME/.local/bin:$PATH"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

have curl || die "curl is required (run 10-packages.sh first)"

if have uv; then
    log "uv: already installed"
else
    log "uv: installing"
    run_remote_script https://astral.sh/uv/install.sh sh
fi

if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    log "nvm: already installed"
else
    log "nvm $NVM_VERSION: installing"
    run_remote_script "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" bash
fi
# nvm.sh is not safe under `set -u`.
set +u
# shellcheck disable=SC1091
. "$NVM_DIR/nvm.sh"
if nvm ls "$NODE_VERSION" >/dev/null 2>&1; then
    log "node $NODE_VERSION: already installed"
else
    log "node $NODE_VERSION: installing"
    nvm install "$NODE_VERSION"
fi
nvm use "$NODE_VERSION" >/dev/null
set -u

if have claude; then
    log "claude: already installed"
else
    log "claude: installing (native installer)"
    run_remote_script https://claude.ai/install.sh bash
fi

if have codex; then
    log "codex: already installed"
else
    log "codex: installing via npm"
    npm install -g @openai/codex
fi

if have prek; then
    log "prek: already installed"
else
    log "prek: installing via uv"
    uv tool install prek
fi

log "Dev tools ready. Open a new shell so PATH/nvm changes apply."
