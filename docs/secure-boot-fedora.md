# Fedora laptop: locked BIOS + Secure Boot

The old work laptop has a locked BIOS and Secure Boot enabled, so Pop!_OS could not
be used there and Fedora (COSMIC) was installed instead (it boots with Secure Boot).

**Consequence:** with Secure Boot on, the kernel only loads *signed* modules. Anything
that ships an out-of-tree module (NVIDIA proprietary driver, DKMS/akmod packages,
VirtualBox) will install but fail to load until its module is signed with a key you
enrol (MOK) or it is installed from a signed source.

- Check state: `mokutil --sb-state`
- Check why a module did not load: `sudo dmesg | grep -i -E 'module|signature'`
- Enrol a key (general flow): `sudo mokutil --import <key.der>`, reboot, then
  confirm in the blue MokManager screen (you set a one-time password).

> Status: written from general knowledge, **not yet verified on this laptop**.
> When something actually fails there, record symptom / cause / fix / Fedora version
> here (see the template in `docs/README.md`).

Nothing the bootstrap installs today (CLI tools, flatpaks, vendor apps) needs a
kernel module. Docker and Tailscale use the stock kernel.
