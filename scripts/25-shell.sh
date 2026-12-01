#!/usr/bin/env bash
# Make ~/.bashrc load ~/.bashrc.d/*.sh (where chezmoi puts my aliases/functions).
# Fedora's default .bashrc already does this; Ubuntu/Pop!_OS's does not, so add one
# guarded line there. Idempotent; leaves everything else in .bashrc untouched.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

RC="$HOME/.bashrc"
touch "$RC"
if grep -q 'bashrc\.d' "$RC"; then
    log "$RC already loads ~/.bashrc.d"
else
    log "Adding ~/.bashrc.d loader to $RC"
    cat >> "$RC" <<'EOT'

# >>> linux-workstation >>>
for _f in "$HOME"/.bashrc.d/*.sh; do [ -r "$_f" ] && . "$_f"; done
unset _f
# <<< linux-workstation <<<
EOT
fi
