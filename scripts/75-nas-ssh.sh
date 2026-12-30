#!/usr/bin/env bash
# SSH access to the NAS: runs scripts/ssh-setup.sh of the private vnas repo (cloned by step 70), which takes the SSH key
# from that repo's encrypted secrets. Needs your age key (step 36) and Tailscale up. If something is missing it only warns:
# re-run this step later. Idempotent. See docs/nas.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

setup="$HOME/GIT/vnas/scripts/ssh-setup.sh"
if [[ ! -x "$setup" ]]; then
    warn "nas-ssh: $setup not found: clone or update the vnas repo (step 70), then re-run step 75"
elif ! "$setup"; then
    warn "nas-ssh: no SSH access to the NAS yet (see the error above). Fix it, then re-run step 75"
fi
