#!/usr/bin/env bash
# Mount the NAS SMB shares listed in packages/nas.txt (the Linux equivalent of a Windows
# mapped drive) at /mnt/<host>/<share>, through /etc/fstab with systemd automount: nothing is
# mounted until first access, and boot never waits on the network or Tailscale.
# Credentials, if the shares need them, are never in the repo: put them by hand in
# /etc/samba/credentials-<host> (see docs/nas.md). Without that file the shares mount as guest.
# Idempotent: rewrites only its own marked block in /etc/fstab. See docs/nas.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

FSTAB=/etc/fstab
BEGIN="# >>> linux-workstation nas >>>"
END="# <<< linux-workstation nas <<<"

have mount.cifs || die "cifs-utils is missing: run step 10 first (./bootstrap.sh --only 10)"

uid="$(id -u)"; gid="$(id -g)"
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
