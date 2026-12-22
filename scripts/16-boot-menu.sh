#!/usr/bin/env bash
# Dual boot menu for machines with Windows + Pop!_OS (systemd-boot): show the menu for
# MENU_TIMEOUT seconds, then start Windows. Decided from what is on the machine, not from its
# name: a no-op without Windows, and on machines that boot with another loader (Fedora's GRUB).
# Settings go into EFI variables because kernelstub rewrites loader.conf. Safe to re-run.
# See docs/dual-boot.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

MENU_TIMEOUT=30
MENU_DEFAULT=auto-windows   # systemd-boot's own id for the Windows it finds on its EFI partition
EFIVARS="${EFIVARS:-/sys/firmware/efi/efivars}"
ESP_TYPE=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
BOOTMGR=EFI/Microsoft/Boot/bootmgfw.efi
MARKER=EFI/Microsoft/linux-workstation-copy.txt   # present = the folder is our copy, not the original

# Print a systemd-boot EFI variable (4 bytes of attributes, then UTF-16); empty if unset.
loader_var() {
    local file="$EFIVARS/$1-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
    [[ -r "$file" ]] || return 0
    tail -c +5 "$file" | tr -d '\0'
}

if [[ "$(loader_var LoaderInfo)" != systemd-boot* ]]; then
    log "boot menu: this machine does not boot with systemd-boot, nothing to do"
    exit 0
fi
for cmd in bootctl efibootmgr lsblk; do
    have "$cmd" || die "boot menu: $cmd is missing"
done

esp="$(sudo bootctl --print-esp-path)"
esp_uuid="$(loader_var LoaderDevicePartUUID)"
esp_uuid="${esp_uuid,,}"
[[ -n "$esp" && -n "$esp_uuid" ]] || die "boot menu: cannot find the EFI partition in use"

# Look for Windows on the other EFI partitions. The original is only ever mounted read-only.
tmp="$(mktemp -d)"
cleanup() {
    if mountpoint -q "$tmp"; then sudo umount "$tmp"; fi
    rmdir "$tmp"
}
trap cleanup EXIT
source_dir=""
mapfile -t parts < <(lsblk -rnpo PATH,PARTTYPE,PARTUUID | awk -v type="$ESP_TYPE" -v own="$esp_uuid" \
    'tolower($2) == type && tolower($3) != own { print $1 }')
for part in "${parts[@]}"; do
    dir="$(lsblk -rno MOUNTPOINT "$part" | head -n 1)"
    if [[ -z "$dir" ]]; then
        sudo mount -o ro "$part" "$tmp" || { warn "boot menu: cannot read $part, skipping it"; continue; }
        dir="$tmp"
    fi
    if sudo test -f "$dir/$BOOTMGR"; then source_dir="$dir"; break; fi
    if [[ "$dir" == "$tmp" ]]; then sudo umount "$tmp"; fi
done

if [[ -z "$source_dir" ]] && { ! sudo test -f "$esp/$BOOTMGR" || sudo test -f "$esp/$MARKER"; }; then
    log "boot menu: no Windows on this machine, nothing to do"
    exit 0
fi

# Starting Windows through another loader changes the TPM measurements: BitLocker would ask for
# its recovery key, which is a bad surprise for whoever just wants to use Windows.
if grep -qx BitLocker <<< "$(lsblk -rno FSTYPE)"; then
    warn "boot menu: BitLocker partition found, leaving the boot setup alone (see docs/dual-boot.md)"
    exit 0
fi

# systemd-boot only finds Windows on its own EFI partition, so copy the Windows loader there.
# An original (no marker) is never touched. Our copy is refreshed only when the source is newer:
# Windows may update the copy itself, and then the source is the stale one.
if [[ -n "$source_dir" ]]; then
    if ! sudo test -e "$esp/EFI/Microsoft" \
        || { sudo test -f "$esp/$MARKER" && sudo test "$source_dir/$BOOTMGR" -nt "$esp/$BOOTMGR"; }; then
        log "boot menu: copying the Windows boot loader to $esp"
        sudo rm -rf "$esp/EFI/Microsoft.new"
        sudo cp -r --preserve=timestamps "$source_dir/EFI/Microsoft" "$esp/EFI/Microsoft.new"
        echo "Copied by linux-workstation (scripts/16-boot-menu.sh)" \
            | sudo tee "$esp/EFI/Microsoft.new/${MARKER##*/}" >/dev/null
        sudo rm -rf "$esp/EFI/Microsoft"
        sudo mv "$esp/EFI/Microsoft.new" "$esp/EFI/Microsoft"
        sudo sync -f "$esp"
    else
        log "boot menu: Windows boot loader already on $esp"
    fi
fi

if [[ "$(loader_var LoaderConfigTimeout)" != "$MENU_TIMEOUT" ]]; then
    sudo bootctl set-timeout "$MENU_TIMEOUT"
fi
if [[ "$(loader_var LoaderEntryDefault)" != "$MENU_DEFAULT" ]]; then
    sudo bootctl set-default "$MENU_DEFAULT"
fi

# Last, once the menu is ready: make the firmware start systemd-boot before Windows.
entries="$(efibootmgr -v)"
entry="$(awk -v uuid="$esp_uuid" '{ line = tolower($0) }
    line ~ /^boot[0-9a-f]+\*/ && index(line, uuid) && index(line, "\\efi\\systemd\\systemd-boot") && !found {
        print substr($1, 5, 4); found = 1 }' <<< "$entries")"
order="$(sed -n 's/^BootOrder: //p' <<< "$entries")"
[[ -n "$entry" ]] || die "boot menu: no firmware entry for systemd-boot; check 'efibootmgr -v'"
if [[ "${order%%,*}" == "$entry" ]]; then
    log "boot menu: systemd-boot is already first in the firmware boot order"
else
    new="$entry"
    IFS=, read -ra ids <<< "$order"
    for id in "${ids[@]}"; do [[ "$id" == "$entry" ]] || new+=",$id"; done
    log "boot menu: firmware boot order $order -> $new (undo: sudo efibootmgr -o $order)"
    sudo efibootmgr -q -o "$new"
fi
log "boot menu: ready, ${MENU_TIMEOUT}s and then Windows"
