# Dual boot: menu with Windows as the default

- **Machines / distro:** Windows + Pop!_OS machines (systemd-boot) and the old laptop with
  Windows + Fedora (GRUB, Secure Boot, locked BIOS). First case: the desktop,
  Pop!_OS 26.04, systemd 259, Windows and Pop on the same disk with one EFI partition each.
- **Symptom:** the machine starts Windows directly; choosing Linux needs the BIOS.
- **Cause:** the firmware has Windows first in its boot order. Also, systemd-boot only
  auto-detects Windows on its own EFI partition, so its menu would not list it.
- **Fix:** `./bootstrap.sh --only 16` (`scripts/16-boot-menu.sh`), then reboot. It sets a
  30 s menu that ends in Windows and puts the Linux boot loader first in the firmware order.
  - **systemd-boot:** copies the Windows boot loader to Pop's EFI partition (the original is not modified).
  - **GRUB:** sets the timeout and default in `/etc/default/grub`, rebuilds `grub.cfg` (backups:
    `*.bak-linux-workstation`) and turns off Fedora's `menu_auto_hide`.

## What it does on each machine

| Machine | Result |
|---|---|
| Windows + Pop!_OS | menu for 30 s, then Windows |
| Pop!_OS only | nothing: no Windows found |
| Windows + Fedora | same, with GRUB; **not yet tested on the laptop** |
| Windows with BitLocker | nothing, with a warning (see below) |

## Notes

- Any arrow key stops the countdown. Rebooting from Pop also ends in Windows unless you choose.
- systemd-boot: the timeout and default are EFI variables (`bootctl set-timeout`, `set-default`), not
  `loader.conf`: kernelstub rewrites that file, and the variables take priority over it.
- `bootctl list` shows Windows only after a reboot: automatic entries are reported by the boot
  loader when it starts.
- **Windows is first again** (a Windows or BIOS update can do it), **or its menu entry fails:**
  re-run step 16. The copy is refreshed only if the original is newer; to force a fresh one, delete
  `/boot/efi/EFI/Microsoft`, but only if it contains `linux-workstation-copy.txt` (without that
  file it is the original). The original loader is still in the BIOS boot menu.
- **Locked BIOS:** the boot order is changed from Linux, which the firmware may refuse or reset.
  The script warns if it is refused; if it is reset at reboot, Windows is still first.
- GRUB's default is the Windows entry id, not `saved`, because Fedora moves the saved entry to each
  new kernel.
- **BitLocker:** starting Windows through another boot loader changes what the TPM measures, so Windows
  would ask for the recovery key. The script leaves those machines alone. If Windows
  already starts fine from the Linux menu, or you have the recovery key at hand, run
  `BOOT_MENU_ALLOW_BITLOCKER=1 ./bootstrap.sh --only 16`. "Device encryption" in
  Windows 11 Home is BitLocker too.
- **Undo:** `sudo efibootmgr -o <old order>` (the script prints it) goes straight to Windows again.
  `sudo bootctl set-timeout ""` and `sudo bootctl set-default ""` clear the systemd-boot menu
  settings. On Fedora, copy `/etc/default/grub.bak-linux-workstation` back over
  `/etc/default/grub` and run `sudo grub2-mkconfig -o /boot/grub2/grub.cfg`.
