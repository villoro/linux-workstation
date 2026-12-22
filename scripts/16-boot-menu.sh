#!/usr/bin/env bash
# Dual boot menu for machines with Windows + Linux: show the menu for MENU_TIMEOUT seconds, then
# start Windows. Works with systemd-boot (Pop!_OS) and GRUB (Fedora, also with Secure Boot).
# Decided from what is on the machine, not from its name: a no-op without Windows.
# Machines with BitLocker are skipped unless BOOT_MENU_ALLOW_BITLOCKER=1. Safe to re-run.
# See docs/dual-boot.md.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
detect_distro

MENU_TIMEOUT=30
EFIVARS="${EFIVARS:-/sys/firmware/efi/efivars}"
GRUB_DEFAULTS="${GRUB_DEFAULTS:-/etc/default/grub}"
GRUB_CFG="${GRUB_CFG:-/boot/grub2/grub.cfg}"
ESP_TYPE=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
BOOTMGR=EFI/Microsoft/Boot/bootmgfw.efi
MARKER=EFI/Microsoft/linux-workstation-copy.txt   # present = the folder is our copy, not the original

# Print a systemd-boot EFI variable (4 bytes of attributes, then UTF-16); empty if unset.
loader_var() {
    local file="$EFIVARS/$1-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
    [[ -r "$file" ]] || return 0
    tail -c +5 "$file" | tr -d '\0'
}

# Which boot loader is this? Sets loader, esp (mount point), esp_uuid (partition) and
# loader_path (lowercase start of its path in the firmware entries).
if [[ "$(loader_var LoaderInfo)" == systemd-boot* ]]; then
    loader=systemd-boot
    needs=(bootctl efibootmgr lsblk)
    loader_path='\efi\systemd\systemd-boot'
elif [[ -d "$EFIVARS" && $PKG_MANAGER == dnf ]] && have grub2-mkconfig; then
    loader=grub
    needs=(grub2-probe grub2-editenv os-prober efibootmgr lsblk findmnt)
    loader_path="\\efi\\$DISTRO_ID\\shim"
else
    log "boot menu: no supported boot loader (systemd-boot, or GRUB on Fedora), nothing to do"
    exit 0
fi
for cmd in "${needs[@]}"; do
    have "$cmd" || sudo sh -c 'command -v "$1"' sh "$cmd" >/dev/null \
        || die "boot menu: $cmd is missing: run step 10 first (./bootstrap.sh --only 10)"
done
if [[ $loader == systemd-boot ]]; then
    esp="$(sudo bootctl --print-esp-path)"
    esp_uuid="$(loader_var LoaderDevicePartUUID)"
else
    esp="${ESP:-/boot/efi}"
    esp_uuid="$(lsblk -no PARTUUID "$(findmnt -no SOURCE -t vfat "$esp")")"
fi
esp_uuid="${esp_uuid,,}"
[[ -n "$esp" && -n "$esp_uuid" ]] || die "boot menu: cannot find the EFI partition in use"

tmp="$(mktemp -d)"
cleanup() {
    if mountpoint -q "$tmp"; then sudo umount "$tmp"; fi
    rm -f "$tmp.grub" "$tmp.orig"
    rmdir "$tmp"
}
trap cleanup EXIT

# Find Windows: win_part is its EFI partition; source_dir is where that is mounted, or empty when
# Windows shares the EFI partition of Linux. Other partitions are only ever mounted read-only.
win_part=""
source_dir=""
mapfile -t parts < <(lsblk -rnpo PATH,PARTTYPE,PARTUUID | awk -v type="$ESP_TYPE" -v own="$esp_uuid" \
    'tolower($2) == type { print (tolower($3) == own ? "own" : "other"), $1 }')
for line in "${parts[@]}"; do
    part="${line#* }"
    if [[ $line == own* ]]; then
        if sudo test -f "$esp/$BOOTMGR" && ! sudo test -f "$esp/$MARKER"; then win_part="${win_part:-$part}"; fi
        continue
    fi
    [[ -z "$source_dir" ]] || continue
    dir="$(lsblk -rno MOUNTPOINT "$part" | head -n 1)"
    if [[ -z "$dir" ]]; then
        sudo mount -o ro "$part" "$tmp" || { warn "boot menu: cannot read $part, skipping it"; continue; }
        dir="$tmp"
    fi
    if sudo test -f "$dir/$BOOTMGR"; then
        source_dir="$dir"
        win_part="$part"
    elif [[ "$dir" == "$tmp" ]]; then
        sudo umount "$tmp"
    fi
done
if [[ -z "$win_part" ]]; then
    log "boot menu: no Windows on this machine, nothing to do"
    exit 0
fi

# Starting Windows through another loader changes the TPM measurements: BitLocker would ask for
# its recovery key, which is a bad surprise for whoever just wants to use Windows.
if grep -qx BitLocker <<< "$(lsblk -rno FSTYPE)"; then
    if [[ "${BOOT_MENU_ALLOW_BITLOCKER:-0}" != 1 ]]; then
        warn "boot menu: BitLocker partition found, leaving the boot setup alone (see docs/dual-boot.md)"
        exit 0
    fi
    warn "boot menu: BitLocker partition found, continuing because BOOT_MENU_ALLOW_BITLOCKER=1"
fi

# systemd-boot only finds Windows on its own EFI partition, so copy the Windows loader there.
# An original (no marker) is never touched. Our copy is refreshed only when the source is newer:
# Windows may update the copy itself, and then the source is the stale one.
# Settings go into EFI variables because kernelstub rewrites loader.conf.
setup_systemd_boot() {
    local default=auto-windows   # systemd-boot's own id for the Windows it finds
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
    [[ "$(loader_var LoaderConfigTimeout)" == "$MENU_TIMEOUT" ]] || sudo bootctl set-timeout "$MENU_TIMEOUT"
    [[ "$(loader_var LoaderEntryDefault)" == "$default" ]] || sudo bootctl set-default "$default"
}

# set_key <file> <KEY> <value>: set KEY=value in a shell-style config file.
set_key() {
    if grep -q "^$2=" "$1"; then sed -i "s|^$2=.*|$2=$3|" "$1"; else echo "$2=$3" >> "$1"; fi
}

# GRUB finds Windows by itself (os-prober) on any EFI partition. The default is a fixed entry id,
# not "saved": Fedora moves the saved entry to each new kernel.
# The new grub.cfg is generated and checked on the side; on failure nothing changes.
setup_grub() {
    local id new="$GRUB_CFG.linux-workstation-new" backup="$GRUB_DEFAULTS.bak-linux-workstation"
    id="osprober-efi-$(sudo grub2-probe --device "$win_part" --target=fs_uuid)"
    sudo cat "$GRUB_DEFAULTS" | tee "$tmp.orig" > "$tmp.grub"
    set_key "$tmp.grub" GRUB_TIMEOUT "$MENU_TIMEOUT"
    set_key "$tmp.grub" GRUB_TIMEOUT_STYLE menu
    set_key "$tmp.grub" GRUB_DISABLE_OS_PROBER false
    set_key "$tmp.grub" GRUB_DEFAULT "$id"

    if sudo cmp -s "$tmp.grub" "$GRUB_DEFAULTS" \
        && sudo grep -qF "set default=\"$id\"" "$GRUB_CFG" \
        && sudo grep -qF "'$id'" "$GRUB_CFG"; then
        log "boot menu: GRUB is already set up"
    else
        log "boot menu: updating $GRUB_DEFAULTS and $GRUB_CFG"
        # Keep the first backup: later runs would replace it with our own version.
        sudo test -e "$backup" || sudo cp -p "$GRUB_DEFAULTS" "$backup"
        sudo install -m 644 -o root -g root "$tmp.grub" "$GRUB_DEFAULTS"
        if ! sudo grub2-mkconfig -o "$new" || ! sudo grep -qF "'$id'" "$new"; then
            sudo install -m 644 -o root -g root "$tmp.orig" "$GRUB_DEFAULTS"
            sudo rm -f "$new"
            warn "boot menu: GRUB did not produce a Windows entry; the boot setup was left as it was"
            exit 0
        fi
        sudo cp -p "$GRUB_CFG" "$GRUB_CFG.bak-linux-workstation"
        sudo mv "$new" "$GRUB_CFG"
    fi
    # Fedora hides the menu after a successful boot unless this is unset.
    if grep -q '^menu_auto_hide=' <<< "$(sudo grub2-editenv - list)"; then
        sudo grub2-editenv - unset menu_auto_hide
    fi
}

# Make the firmware start our boot loader before Windows. Problems only warn (and return 1): a
# locked BIOS must not stop the rest of the bootstrap.
set_boot_order() {
    local entries entry order new id
    local -a ids
    entries="$(efibootmgr -v)"
    # ENVIRON, not -v: awk would interpret the backslashes.
    entry="$(UUID="$esp_uuid" LOADER="$loader_path" awk '{ line = tolower($0) }
        line ~ /^boot[0-9a-f]+\*/ && index(line, ENVIRON["UUID"]) && index(line, ENVIRON["LOADER"]) && !found {
            print substr($1, 5, 4); found = 1 }' <<< "$entries")"
    order="$(sed -n 's/^BootOrder: //p' <<< "$entries")"
    if [[ -z "$entry" ]]; then
        warn "boot menu: no firmware entry for $loader; check 'efibootmgr -v'"
        return 1
    fi
    if [[ "${order%%,*}" == "$entry" ]]; then
        log "boot menu: $loader is already first in the firmware boot order"
        return 0
    fi
    new="$entry"
    IFS=, read -ra ids <<< "$order"
    for id in "${ids[@]}"; do [[ "$id" == "$entry" ]] || new+=",$id"; done
    log "boot menu: firmware boot order $order -> $new (undo: sudo efibootmgr -o $order)"
    if ! sudo efibootmgr -q -o "$new" \
        || [[ "$(efibootmgr | sed -n 's/^BootOrder: //p')" != "$new" ]]; then
        warn "boot menu: the firmware did not accept the new boot order (locked BIOS?)"
        return 1
    fi
}

if [[ $loader == systemd-boot ]]; then setup_systemd_boot; else setup_grub; fi
# Last, once the menu is ready.
if set_boot_order; then log "boot menu: ready, ${MENU_TIMEOUT}s and then Windows"; fi
