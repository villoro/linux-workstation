# Manual steps after bootstrap

This repo is public and holds **no secrets**. Restore these by hand on a new machine.
**Order matters**: the passwords live in KeePassXC, whose database comes through Dropbox,
so nothing that needs a login works until steps 1 and 2 are done.

| # | What | How |
|---|---|---|
| 1 | Dropbox | start the Dropbox flatpak and sign in (browser login); wait for the KeePassXC database to sync. It starts at login after `chezmoi apply` (`~/.config/autostart/com.dropbox.Client.desktop`) |
| 2 | KeePassXC database | open the synced `.kdbx` from KeePassXC; now you have every other password |
| 3 | GitHub CLI | `gh auth login` (SSH, web browser): it also generates `~/.ssh/id_ed25519` and uploads it to GitHub, so git over SSH works right away. If you chose HTTPS instead, run `gh auth setup-git` so `git push` works |
| 4 | Old SSH keys | only if you need them for other hosts (servers): restore from KeePassXC / backup into `~/.ssh` (`chmod 700 ~/.ssh`, keys `600`). Not needed for GitHub |
| 5 | Claude Code / codex | run `claude` / `codex` and log in |
| 6 | MEGA | start the app and sign in |
| 7 | Tailscale | `sudo tailscale up` |
| 8 | Docker without sudo | `sudo usermod -aG docker $USER`, then log out and in |
| 9 | NAS login | only if the shares are not guest: create `/etc/samba/credentials-tnas`, then `./bootstrap.sh --only 60` (see [nas.md](nas.md)) |
| - | Git author | asked by `chezmoi init` (stored in `~/.config/chezmoi/chezmoi.toml`) |

Dotfiles are not applied automatically: run `chezmoi diff`, then `chezmoi apply`.

Until step 3 is done, nothing can be pushed from the new machine. Commits made before then
stay local.
