# NAS shares (vnas)

The NAS is reached over Tailscale as `vnas` (MagicDNS), so it only works while Tailscale is up
(manual step 6). Its SMB shares are the Linux equivalent of Windows mapped drives:

| Share | NAS folder | Mounted at |
|---|---|---|
| `nas_media` | `/srv/media` (the data HDD) | `/mnt/vnas/nas_media` |
| `nas_ssd` | `/srv/ssd/share` (downloads and torrent watch folder on the SSD) | `/mnt/vnas/nas_ssd` |

The NAS itself is set up by the [vnas](https://github.com/villoro/vnas) repo (Samba is bound to Tailscale only).

## How it works

- `packages/nas.txt` lists `<host> <share>` pairs; `scripts/60-nas.sh` (step 60) turns them
  into a marked block in `/etc/fstab` (backup: `/etc/fstab.bak-linux-workstation`).
- Entries are `noauto` (not mounted at boot) and are **not** systemd automounts. `packages/nas-mounts/` installs a
  small timer (`nas-mounts.timer`, every minute) that mounts a share once the NAS answers on port 445 and skips it
  while Tailscale or Wi-Fi is down. Until then `/mnt/vnas/...` is a plain empty local folder, so nothing waits on it.
  `actimeo=30` caches file attributes for 30 s (the default is 1 s).
- Files appear owned by your user (`uid`/`gid` mount options), mode 664/775.
- `cifs-utils` comes from `packages/apt.txt` / `dnf.txt` (step 10). Same on Pop!_OS and Fedora.

`/mnt/vnas/nas_media` and `/mnt/vnas/nas_ssd` are pinned in the COSMIC Files sidebar by the chezmoi favorites
(`dotfiles/private_dot_config/cosmic/com.system76.CosmicFiles/v1/favorites.tmpl`): run `chezmoi apply`.
They are mounted within a minute of the NAS becoming reachable (`systemctl status nas-mounts.timer`).

## Credentials

You never type the NAS password. It lives encrypted in the vnas repo (`secrets/samba.sops.env`, SOPS + age),
and step 60 reads it with your age key and stores it in `/etc/samba/credentials-vnas` (root only, mode 600).
That needs three things, in this order:

```bash
./bootstrap.sh --only 36,70    # 36: sops + age + your age key. 70: clones ~/GIT/vnas
./bootstrap.sh --only 10,60    # mounts the shares, reading the login from the vnas secrets
```

**Manual, important:** step 36 creates your age **private** key (`~/.config/sops/age/keys.txt`) if it does not
exist, and tells you to save it in KeePass. Without that key (and the NAS one) the secrets cannot be read.
On a rebuild, restore the key from KeePass to the same path *before* running step 36.

If the vnas secrets are not available yet (repo not cloned, key not authorized), step 60 falls back to asking
for a login in the terminal. Press Enter to mount as guest instead.

To redo the login: `sudo rm /etc/samba/credentials-vnas` and re-run step 60.

## Add or change a share

Edit `packages/nas.txt`, then `./bootstrap.sh --only 60`.

## Troubleshooting

- `ls /mnt/vnas/nas_media` hangs or fails: `tailscale status` (is `vnas` online?), then
  `journalctl -u mnt-vnas-nas_media.mount -b`.
- `mount error(13) Permission denied`: wrong login (see Credentials to redo it), or the secrets changed
  on the NAS (re-decrypt: remove the credentials file and re-run step 60).
- Not tested in containers (needs fstab, systemd and a real NAS); step 60 is not in the
  default docker-test steps.

## Slow folders on the NAS

**Symptom.** COSMIC Files freezes when opened (even on a local folder) while the NAS shares are mounted. With the
shares unmounted it is fast.

**Cause (best understanding, not fully proven).** Two things add up:

1. A slow Wi-Fi link. With Wi-Fi power saving on, a Realtek rtw89 adapter had 200-320 ms average ping to the router
   (spikes of 700 ms) instead of a few ms. Every SMB request pays that.
2. File managers poll mount points. A sidebar pin makes COSMIC Files `stat` `/mnt/vnas/...` on its UI thread, at startup
   and every second or two, and the CIFS attribute cache lasts only 1 s by default, so each poll can go to the network.
   On a `x-systemd.automount` entry the same `stat` also blocks until a lazy mount succeeds or times out. The same
   pattern is reported for Plasma, Thunar and Dolphin.

**Fixes.**
- Wi-Fi power saving off: `nmcli connection modify "<ssid>" 802-11-wireless.powersave 2`, then reconnect (average ping
  dropped from ~300 ms to ~50 ms). Or system-wide: `wifi.powersave = 2` in `/etc/NetworkManager/conf.d/`.
- No automount: the `nas-mounts` timer described above, plus `actimeo=30`.
- A cable, or a clean 5 GHz channel, beats both. Check the link first: `ping -c 20 <router>`.

`dotfiles/.../CosmicFiles/v1/thumb_cfg` also caps thumbnails at `max_size_mb: 10` so opening a NAS folder does not read
every video just to draw an icon (applies to local folders too).
