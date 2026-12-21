#!/usr/bin/env bash
# Mount the NAS SMB shares listed in packages/nas.txt (the Linux equivalent of a Windows
# mapped drive) at /mnt/<host>/<share>, through /etc/fstab entries that are NOT mounted at boot (noauto) and NOT
# automounts: a small systemd timer (nas-mounts, see packages/nas-mounts/) mounts them once the NAS answers on port
# 445 and retries every minute.
# Why not x-systemd.automount: file managers stat the mount point (sidebar pins, polling), and on an automount that
# blocks the whole app until the SMB mount succeeds or times out. A plain local folder (not mounted yet) or a mounted
# share both answer at once. See docs/nas.md.
# Credentials are never in this repo. For host vnas they are read from the encrypted secrets of the vnas repo
# (~/GIT/vnas/secrets/samba.sops.env, decrypted with sops and your age key, see step 36) and stored in
# /etc/samba/credentials-<host> (root only, mode 600). For other hosts, or if that fails, the first run asks
# for the NAS login. Empty answer = mount as guest.
# Idempotent: rewrites only its own marked block in /etc/fstab. See docs/nas.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

FSTAB=/etc/fstab
BEGIN="# >>> linux-workstation nas >>>"
END="# <<< linux-workstation nas <<<"

have mount.cifs || die "cifs-utils is missing: run step 10 first (./bootstrap.sh --only 10)"
export PATH="$HOME/.local/bin:$PATH"

# Fills <creds> from the vnas repo's encrypted secrets. Fails (returns 1) if they are not available yet.
VNAS_SECRETS="$HOME/GIT/vnas/secrets/samba.sops.env"
creds_from_sops() {
    local creds="$1" t
    [[ -f "$VNAS_SECRETS" ]] && have sops || return 1
    t="$(mktemp)"
    # shellcheck disable=SC2016  # the variables are meant to be expanded by sops exec-env, not here
    if ! sops exec-env "$VNAS_SECRETS" 'printf "username=%s\npassword=%s\n" "$SMB_USER" "$SMB_PASSWORD"' > "$t" 2>/dev/null \
        || ! grep -q '^password=.' "$t"; then
        rm -f "$t"; return 1
    fi
    sudo mkdir -p /etc/samba
    sudo install -m 600 -o root -g root "$t" "$creds"
    rm -f "$t"
}

# Ask for the NAS login once per host (only in a terminal, only if the file is missing).
# The password is read silently and goes through a private temp file, never argv or history.
ensure_credentials() {
    local host="$1" creds="/etc/samba/credentials-$1" user pass t
    sudo test -e "$creds" && return 0
    if [[ "$1" == vnas ]] && creds_from_sops "$creds"; then log "nas: login for $1 read from the vnas secrets"; return 0; fi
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
    # Tailscale must be up first; actimeo=30 caches file attributes for 30 s (default 1 s) so a file manager that
    # polls the share does not hit the network every second over a slow link.
    opts+=",x-systemd.requires=tailscaled.service,x-systemd.mount-timeout=15,actimeo=30"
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
if have systemctl && [[ -d /run/systemd/system ]]; then
    # Old layout: automount units. Stop them so nothing keeps polling a lazy mount.
    for point in "${mounts[@]}"; do sudo systemctl stop "$(systemd-escape -p --suffix=automount "$point")" 2>/dev/null || true; done
    sudo systemctl daemon-reload
    # The mounter: a oneshot service run by a timer (packages/nas-mounts/).
    sudo install -m 755 -o root -g root "$ROOT/packages/nas-mounts/nas-mounts" /usr/local/sbin/nas-mounts
    sudo install -m 644 -o root -g root "$ROOT/packages/nas-mounts/nas-mounts.service" /etc/systemd/system/nas-mounts.service
    sudo install -m 644 -o root -g root "$ROOT/packages/nas-mounts/nas-mounts.timer" /etc/systemd/system/nas-mounts.timer
    sudo systemctl daemon-reload
    sudo systemctl enable --now nas-mounts.timer
    sudo systemctl start nas-mounts.service || warn "the NAS is not reachable now: the timer mounts the shares when it is"
fi
log "nas: shares at ${mounts[*]} (mounted when the NAS answers, retried every minute)"
