# NAS shares (tnas)

The NAS is reached over Tailscale as `tnas` (MagicDNS), so it only works while Tailscale is
up (manual step 6). Its SMB shares are the Linux equivalent of Windows mapped drives:
`\\tnas\public` becomes `/mnt/tnas/public`, `\\tnas\public2` becomes `/mnt/tnas/public2`.

## How it works

- `packages/nas.txt` lists `<host> <share>` pairs; `scripts/60-nas.sh` (step 60) turns them
  into a marked block in `/etc/fstab` (backup: `/etc/fstab.bak-linux-workstation`).
- Entries use `x-systemd.automount`: a share mounts on first access and unmounts after 5 min
  idle. Boot never waits for the network, and a down Tailscale only makes the folder error
  until it is back.
- Files appear owned by your user (`uid`/`gid` mount options), mode 664/775.
- `cifs-utils` comes from `packages/apt.txt` / `dnf.txt` (step 10). Same on Pop!_OS and Fedora.

`/mnt/tnas` is pinned in the COSMIC Files sidebar by the chezmoi favorites
(`dotfiles/dot_config/cosmic/com.system76.CosmicFiles/v1/favorites.tmpl`): run `chezmoi apply`.
Opening it lists the shares, which mount on first click.

## Credentials

Never in the repo. Just run the step in a terminal:

```bash
./bootstrap.sh --only 10,60
```

It asks for the NAS user and password once (password hidden, not saved in shell history) and
stores them in `/etc/samba/credentials-tnas`, root-only (mode 600). Press Enter at the user
prompt to mount as guest instead. Keep the password in KeePassXC, and use a dedicated NAS
account limited to these shares.

To change the login later: `sudo rm /etc/samba/credentials-tnas` and re-run step 60.

## Add or change a share

Edit `packages/nas.txt`, then `./bootstrap.sh --only 60`.

## Troubleshooting

- `ls /mnt/tnas/public` hangs or fails: `tailscale status` (is `tnas` online?), then
  `journalctl -u mnt-tnas-public.mount -b`.
- `mount error(13) Permission denied`: wrong login (see Credentials to redo it), or the share
  is not guest-accessible.
- Not tested in containers (needs fstab, systemd and a real NAS); step 60 is not in the
  default docker-test steps.
