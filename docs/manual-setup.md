# Manual steps after bootstrap

This repo is public and holds **no secrets**. Restore these by hand on a new machine.
**Order matters**: the passwords live in KeePassXC, whose database comes through MEGA,
so nothing that needs a login works until steps 1 and 2 are done.

| # | What | How |
|---|---|---|
| 1 | MEGA | start the app and sign in; wait for the KeePassXC database to sync |
| 2 | KeePassXC database | open the synced `.kdbx` from KeePassXC; now you have every other password |
| 3 | GitHub CLI | `gh auth login` (SSH, web browser): it also generates `~/.ssh/id_ed25519` and uploads it to GitHub, so git over SSH works right away. If you chose HTTPS instead, run `gh auth setup-git` so `git push` works |
| 4 | Old SSH keys | only if you need them for other hosts (servers): restore from KeePassXC / backup into `~/.ssh` (`chmod 700 ~/.ssh`, keys `600`). Not needed for GitHub |
| 5 | Claude Code / codex | run `claude` / `codex` and log in. If step 35 skipped (no GitHub login yet), run `./bootstrap.sh --only 35` to install my agent config (see [dev-environment.md](dev-environment.md#agent-config)) |
| 6 | Tailscale | `sudo tailscale up` |
| 7 | Docker without sudo | `sudo usermod -aG docker $USER`, then log out and in |
| 8 | NAS login | `./bootstrap.sh --only 60` asks for the NAS user/password once (see [nas.md](nas.md)) |
| - | Git author | asked by `chezmoi init` (stored in `~/.config/chezmoi/chezmoi.toml`) |

Dotfiles are not applied automatically: run `chezmoi diff`, then `chezmoi apply`.

Until step 3 is done, nothing can be pushed from the new machine. Commits made before then
stay local.
