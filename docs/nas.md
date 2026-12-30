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

Only `nas_ssd` is pinned in the COSMIC Files sidebar. `nas_media` is not, so the sidebar does not wake the NAS
HDD. **Known problem:** on the tower, COSMIC Files lags whenever a share is
mounted, so step 60's mounts are disabled there by hand. Read [nas-files-lag.md](nas-files-lag.md) before changing
anything here.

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

## SSH

`./bootstrap.sh --only 75` gives this machine SSH access to the NAS (`ssh vnas`), for me and for the agents running on it. It
runs `scripts/ssh-setup.sh` of the vnas repo, which reads the key from its encrypted secrets. **The age key is the only thing
to restore from KeePass.** It needs steps 36 and 70 done, and Tailscale up. If something is missing it only warns.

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

See [nas-files-lag.md](nas-files-lag.md).
