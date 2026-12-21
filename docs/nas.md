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
- Entries use `x-systemd.automount`: a share mounts on first access and unmounts after 5 min
  idle. Boot never waits for the network, and a down Tailscale only makes the folder error
  until it is back.
- Files appear owned by your user (`uid`/`gid` mount options), mode 664/775.
- `cifs-utils` comes from `packages/apt.txt` / `dnf.txt` (step 10). Same on Pop!_OS and Fedora.

`/mnt/vnas/nas_media` and `/mnt/vnas/nas_ssd` are deliberately NOT pinned in the COSMIC Files sidebar: a favorite makes the app poll the path on its UI thread and freeze whenever
the share is unmounted or the link is slow (see [Slow folders on the NAS](#slow-folders-on-the-nas)). Open them
with `Ctrl+L` and the path. The first access mounts the share (automount).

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

**Symptom.** COSMIC Files freezes when opened (even on a local folder such as Documents) and feels slow in general.
Only on a machine with the NAS shares mounted, worst on Wi-Fi or right after boot.

**Cause.** A sidebar favorite pointing at `/mnt/vnas/...` makes COSMIC Files `stat` that path on its UI thread, at
startup and again every second or two (found with `strace -f -T -e trace=%stat cosmic-files`). On an automount, a `stat`
that finds the share unmounted (after boot, after 5 idle minutes, or Tailscale not up yet) blocks until the SMB mount
succeeds or times out (`x-systemd.mount-timeout=15`), so the whole window stops responding. Over a bad link every
refresh is slow even when mounted.

**Fix.** The NAS shares are **not** pinned in the COSMIC Files sidebar. Open them with `Ctrl+L` and type
`/mnt/vnas/nas_media` (or `/mnt/vnas/nas_ssd`). Verified: with the favorites removed, COSMIC Files makes no `stat` call
on `/mnt/vnas` at all.

Also in place, and harmless: `dotfiles/private_dot_config/cosmic/com.system76.CosmicFiles/v1/thumb_cfg` caps thumbnails
at `max_size_mb: 10`, so opening a NAS folder does not read every video just to draw an icon.

If the NAS is still slow in a folder, measure the link first (`ping -c 10 <router>`): a Wi-Fi hop with high latency makes
every SMB request slow no matter what. Cable, or a clean 5 GHz channel, is the fix.
