#!/usr/bin/env bash
# Mount the NAS SMB shares listed in packages/nas.txt (the Linux equivalent of a Windows
# mapped drive) at /mnt/<host>/<share>, through /etc/fstab with systemd automount: nothing is
# mounted until first access, and boot never waits on the network or Tailscale.
# Credentials are never in the repo: the first run asks for the NAS login and stores it in
# /etc/samba/credentials-<host> (root only, mode 600). Empty answer = mount as guest.
# Idempotent: rewrites only its own marked block in /etc/fstab. See docs/nas.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

FSTAB=/etc/fstab
BEGIN="# >>> linux-workstation nas >>>"
END="# <<< linux-workstation nas <<<"

have mount.cifs || die "cifs-utils is missing: run step 10 first (./bootstrap.sh --only 10)"

# Ask for the NAS login once per host (only in a terminal, only if the file is missing).
# The password is read silently and goes through a private temp file, never argv or history.
ensure_credentials() {
    local host="$1" creds="/etc/samba/credentials-$1" user pass t
    sudo test -e "$creds" && return 0
    [[ -t 0 ]] || return 0
    read -rp "NAS login for $host (user, empty = mount as guest): " user
    [[ -n "$user" ]] || return 0
    read -rsp "Password for $user@$host: " pass; echo
    t="$(mktemp)"
    printf 'username=%s\npassword=%s\n' "$user" "$pass" > "$t"
    sudo mkdir -p /etc/samba
    sudo install -m 600 -o root -g root "$t" "$creds"
    rm -f "$t"
}

uid="$(id -u)"; gid="$(id -g)"
# Hosts go into an array first: a `while read` loop would take over stdin and the prompts
# (and the `-t 0` terminal check) would not see the keyboard.
mapfile -t hosts < <(read_list "$ROOT/packages/nas.txt" | awk '{print $1}' | sort -u)
for host in "${hosts[@]}"; do ensure_credentials "$host"; done
block=""
mounts=()
while read -r host share; do
    [[ -n "$host" && -n "$share" ]] || continue
    point="/mnt/$host/$share"
    creds="/etc/samba/credentials-$host"
    if sudo test -r "$creds"; then auth="credentials=$creds"; else auth="guest"; warn "no $creds: $host/$share mounts as guest"; fi
    opts="$auth,uid=$uid,gid=$gid,file_mode=0664,dir_mode=0775,_netdev,noauto,nofail"
    opts+=",x-systemd.automount,x-systemd.idle-timeout=300,x-systemd.mount-timeout=15"
    block+="//$host/$share $point cifs $opts 0 0"$'\n'
    mounts+=("$point")
done < <(read_list "$ROOT/packages/nas.txt")

(( ${#mounts[@]} )) || { log "nas: packages/nas.txt is empty, nothing to do"; exit 0; }

for point in "${mounts[@]}"; do sudo mkdir -p "$point"; done

# Replace our block (if any) with the fresh one; leave the rest of fstab untouched.
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
sed "/^$BEGIN\$/,/^$END\$/d" "$FSTAB" > "$tmp"
printf '%s\n%s%s\n' "$BEGIN" "$block" "$END" >> "$tmp"
if cmp -s "$tmp" "$FSTAB"; then
    log "nas: $FSTAB already up to date"
else
    log "nas: updating $FSTAB"
    sudo cp "$FSTAB" "$FSTAB.bak-linux-workstation"
    sudo install -m 644 -o root -g root "$tmp" "$FSTAB"
    if have systemctl && [[ -d /run/systemd/system ]]; then sudo systemctl daemon-reload; fi
fi
# Start the automount units now (no-op if already active) so no reboot is needed.
if have systemctl && [[ -d /run/systemd/system ]]; then
    for point in "${mounts[@]}"; do
        sudo systemctl start "$(systemd-escape -p --suffix=automount "$point")" || warn "could not start automount for $point"
    done
fi
log "nas: shares at ${mounts[*]} (mount on first access)"
