#!/usr/bin/env bash
# Set the current desktop account's picture using AccountsService.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

[[ $EUID -ne 0 ]] || die "Run this as the desktop user."
[[ $# -eq 1 ]] || die "Usage: $0 IMAGE"
[[ -f $1 && -r $1 ]] || die "Cannot read the account picture"

# Stage the picture where AccountsService can copy it even if the home
# directory is mounted in a way that prevents access by the service.
staged="$(mktemp /var/tmp/workstation-account-picture.XXXXXXXX)"
trap 'unlink "$staged"' EXIT
cat -- "$1" > "$staged"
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
