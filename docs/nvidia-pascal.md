# NVIDIA GTX 1070: nouveau causes blank/frozen Brave, Orca, Tabby

- **Machine / distro:** the desktop (the only machine with a GTX 1070, a Pascal GPU),
  Pop!_OS 26.04, COSMIC on Wayland, kernel 7.2. The AMD iGPU is also present but has no
  monitor attached; the screen is on the 1070's HDMI.
- **Symptom:** Chromium/Electron apps (Brave, Orca, Tabby) open blank or ghosted, or draw a
  page that never reacts. Intermittent, worst right after login. `--disable-gpu` fixed it,
  which points at the GPU path.
- **Cause:** no proprietary driver was installed, so the 1070 ran on **nouveau**, which is
  slow and unstable on Pascal. The Chromium GPU process hangs on it. (Checked with
  `/sys/class/drm/card*/device/driver`: the connected output was on `nouveau`.)
- **Fix:** install `nvidia-driver-580` and reboot. `./bootstrap.sh --only 15` does it
  (`scripts/15-gpu.sh`, package in `packages/nvidia-legacy-apt.txt`); it only acts when
  `lspci` shows a Pascal card, so the other machines are untouched.
- **Why 580 and not the "recommended" one:** NVIDIA dropped Pascal after the 580 branch.
  `system76-driver-nvidia` prefers `nvidia-driver-595`, which would not bind to the card, and
  `nvidia-driver-580-open` is a transitional package to 595-open. `ubuntu-drivers devices`
  lists exactly what a card supports; check it before changing the pin.
- **Secure Boot:** disabled on this machine, so the DKMS module loads unsigned. With it on,
  the module needs MOK enrollment (as on the Fedora laptop, see
  [secure-boot-fedora.md](secure-boot-fedora.md)).
- **Verify:** after reboot, `nvidia-smi` works and `lsmod | grep nvidia` shows the module.
- **Rollback:** `sudo apt purge 'nvidia-*' && sudo apt autoremove`, reboot (back to nouveau).
- **Open risk:** 580 is a legacy branch; its DKMS module must keep building on new kernels.
  If an update breaks it, boot still works (nouveau) and the symptom above returns.
