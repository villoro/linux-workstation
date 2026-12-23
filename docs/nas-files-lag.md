# COSMIC Files lags while a NAS share is mounted (open problem)

Status: **not solved.** Written 2026-12-21 so it can be picked up later. Everything below is measured on the tower
(Pop!_OS, COSMIC, cosmic-files 1.12.0) unless it says "idea".

## Symptom

With `/mnt/vnas/nas_media` and/or `/mnt/vnas/nas_ssd` mounted (step 60), COSMIC Files is very slow: it freezes when
opened, even on a local folder such as Documents, and folders open slowly. **With both shares unmounted it is
perfectly fast.** With only `nas_ssd` mounted (small downloads folder) it is still laggy, so folder size is not the
cause.

## Setup involved

- Mount: kernel CIFS, `vers=3.1.1`, fstab entries from `packages/nas.txt` (step 60), originally `x-systemd.automount`.
- The NAS only serves SMB over Tailscale: smbd listens on loopback and `tailscale serve --tcp 445` forwards the tailnet
  port to it (see the vnas repo, `docs/shares.md`). The tower reaches it on the tailnet address with a *direct* path
  (not relayed), so SMB goes through WireGuard and a TCP proxy on the NAS.
- The tower is on Wi-Fi: Realtek rtw89_8852be, `Modem Family` 5 GHz channel 100 (a DFS channel), signal about 55-65%.
  Its Ethernet port (`eno1`) has no cable.

## What was verified

- **NAS side is healthy.** Wired 1 Gb full duplex, no errors, ~1 ms to the router, CPU about half idle (even while Plex
  was scanning), memory fine. Not the cause.
- **DNS is fine.** `getent hosts vnas` takes 0.00 s; `resolvectl` sends only the tailnet suffix to 100.100.100.100.
  The only DNS failure seen was at boot, before Tailscale was up (`mount error: could not resolve address for vnas`).
- **Wi-Fi latency is poor.** `ping` to the router with default power saving: average 200-320 ms, spikes to 700 ms.
  With `802-11-wireless.powersave = 2` (off): average 50-70 ms, worst about 250 ms. Better, still spiky.
- **COSMIC Files polls the pinned mount points on its UI thread.** `strace -f -T -e trace=%stat cosmic-files` showed
  `statx` on `/mnt/vnas/nas_media`, `/mnt/vnas/nas_ssd`, their parent and the open folder about 8 times per second
  (119 calls in 14 s), from the main thread. With the favorites removed there were no `statx` calls on `/mnt/vnas`.
- **Cold folder listing is slow.** `ls` of the 946-entry movies folder: 1.3 s cold, 0.00 s warm (attribute cache).
- **Removing the sidebar pins alone did not fix the lag** (the shares were mounted then), so polling pinned paths is
  not the only trigger: *a mounted CIFS share is enough*.

## What was tried (and the result)

| Change | Result |
|---|---|
| Thumbnail cap (`thumb_cfg`, `max_size_mb: 10`) | No visible effect. Removed again. |
| Remove the NAS favorites from the sidebar | No fix while a share was mounted. |
| Wi-Fi power saving off for the connection | A little better, still laggy. |
| No automount: `noauto` + a timer (`nas-mounts`) that mounts when port 445 answers, plus `actimeo=30` | Better for a while, still laggy. |
| Mount only `nas_ssd` | Still laggy. |
| Nothing mounted | Fast. |

Rejected on purpose: a system-wide Wi-Fi power-saving setting in this repo (the laptops would pay for it).

## Not yet checked: what to try next

1. **Find who touches the mount.** With a share mounted and the favorites removed, run
   `strace -f -T -tt -e trace=statfs,statx,newfstatat,openat,getdents64 cosmic-files` for ~15 s and look for any call
   on `/mnt/vnas` or a slow `statfs`. Also look at `gvfs-udisks2-volume-monitor`, `gvfsd` and `cosmic-files-applet`
   (they list mounts and may call `statfs` on each). `cat /proc/fs/cifs/Stats` before and after shows how many SMB
   requests an idle Files window generates (an idle window made ~135 per 30 s, the first run 708).
2. **Is it COSMIC-specific?** Install Thunar or Nautilus, mount a share, check whether it lags too. If not, it is a
   cosmic-files bug: report it at github.com/pop-os/cosmic-files with the strace evidence.
3. **Let GIO mount it instead of the kernel.** `gio mount smb://vnas/nas_ssd` (needs `gvfs-smb`) shows the share
   under "Networks" and file managers treat it as slow remote storage, not a local path they can stat freely.
4. **A different protocol.** NFS, sshfs or an `rclone mount` of the NAS (the NAS has SSH on port 7017).
5. **The File Browser web UI on the NAS** (`http://vnas:5050`, vnas repo) moves files without any mount. It may be
   enough for the "move downloads to the media disk" job.
6. **Mount options.** `cache=loose`, a larger `actimeo` (e.g. 120), `echo_interval`, `vers=3.0`, `noserverino`,
   `nosharesock`. None was tried beyond `actimeo=30`.
7. **Take Tailscale out of the SMB path** (vnas repo decision: SMB on the LAN as well, limited to the home subnet).
   Removes WireGuard and the `tailscale serve` proxy from every request.
8. **Take Wi-Fi out of the path.** A cable, or a non-DFS 5 GHz channel after the planned router change. If the lag is
   gone with a cable, the cause is link latency and the mount design only needs to be more tolerant.

## Current state on the tower

NAS mounts are disabled by hand (fstab lines commented out with `# DISABLED TEST:`), no NAS pins in the sidebar, Wi-Fi
power saving at its default. Re-running step 60 from `main` brings the automount lines back.

Update 2026-12-23: the `nas_ssd` pin is back (SSD share). `nas_media` stays unpinned so the sidebar does not wake the
HDD. The polling measured above still applies to `nas_ssd`.
