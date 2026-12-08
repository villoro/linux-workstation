# NAS shares (tnas)

The NAS is reached over Tailscale as `tnas` (MagicDNS), so it only works while Tailscale is
up (manual step 7). Its SMB shares are the Linux equivalent of Windows mapped drives:
`\\tnas\public` becomes `/mnt/tnas/public`, `\\tnas\public2` becomes `/mnt/tnas/public2`.

## How it works

- `packages/nas.txt` lists `<host> <share>` pairs; `scripts/60-nas.sh` (step 60) turns them
  into a marked block in `/etc/fstab` (backup: `/etc/fstab.bak-linux-workstation`).
- Entries use `x-systemd.automount`: a share mounts on first access and unmounts after 5 min
  idle. Boot never waits for the network, and a down Tailscale only makes the folder error
  until it is back.
- Files appear owned by your user (`uid`/`gid` mount options), mode 664/775.
- `cifs-utils` comes from `packages/apt.txt` / `dnf.txt` (step 10). Same on Pop!_OS and Fedora.

## Credentials

Never in the repo. If the shares need a login, create the file by hand (values in KeePassXC),
then re-run step 60 so fstab switches from guest to the credentials file:

```bash
sudo install -m 600 /dev/null /etc/samba/credentials-tnas
sudo tee /etc/samba/credentials-tnas >/dev/null <<'EOT'
username=YOUR_NAS_USER
password=YOUR_NAS_PASSWORD
EOT
./bootstrap.sh --only 60
```

Without that file the shares are mounted as `guest`.

## Add or change a share

Edit `packages/nas.txt`, then `./bootstrap.sh --only 60`.

## Troubleshooting

- `ls /mnt/tnas/public` hangs or fails: `tailscale status` (is `tnas` online?), then
  `journalctl -u mnt-tnas-public.mount -b`.
- `mount error(13) Permission denied`: wrong/missing credentials file, or the share is not
  guest-accessible.
- Not tested in containers (needs fstab, systemd and a real NAS); step 60 is not in the
  default docker-test steps.
