#!/usr/bin/env bash
# Set the current desktop account's picture using AccountsService.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

[[ $EUID -ne 0 ]] || die "Run this as the desktop user."
[[ $# -eq 1 ]] || die "Usage: $0 VNAS_CHECKOUT"

repo="$1"
asset=secrets/workstation-account-picture.jpg.age
identity="${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"
export PATH="$HOME/.local/bin:$PATH"

[[ -r $identity ]] || exit 0
have age || die "age is required to restore the account picture (run step 36)."

# Keep the plaintext outside private home directories and /tmp namespaces so
# AccountsService can copy it. mktemp keeps it readable only by the caller.
staged="$(mktemp /var/tmp/workstation-account-picture.XXXXXXXX)"
trap 'unlink "$staged"' EXIT

if [[ -f "$repo/$asset" ]]; then
    age --decrypt --identity "$identity" "$repo/$asset" > "$staged"
else
    # An existing checkout can be older than the picture. Read the encrypted
    # blob from the remote-tracking ref without changing the working tree.
    if ! git -C "$repo" cat-file -e "origin/main:$asset" 2>/dev/null; then
        GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" \
            git -C "$repo" fetch -q origin refs/heads/main:refs/remotes/origin/main || exit 0
        git -C "$repo" cat-file -e "origin/main:$asset" 2>/dev/null || exit 0
    fi
    git -C "$repo" show "origin/main:$asset" | age --decrypt --identity "$identity" > "$staged"
fi
size="$(stat -c '%s' "$staged")"
(( size > 0 && size <= 1048576 )) || die "The account picture must be at most 1 MiB."

accounts=org.freedesktop.Accounts
user_interface="$accounts.User"
user_path="$(busctl --system --json=short call "$accounts" /org/freedesktop/Accounts \
    "$accounts" FindUserById x "$EUID" | jq -er '.data[0]')"
current="$(busctl --system --json=short get-property "$accounts" "$user_path" \
    "$user_interface" IconFile | jq -er '.data')"

if cmp -s -- "$staged" "$current"; then
    log "Account picture is already up to date"
    exit 0
fi

busctl --system --allow-interactive-authorization=no call "$accounts" "$user_path" \
    "$user_interface" SetIconFile s "$staged"
log "Account picture updated"
