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
| 8 | **age key in KeePassXC** | step 36 creates `~/.config/sops/age/keys.txt` the first time. **Save the whole file in KeePassXC** (`cat ~/.config/sops/age/keys.txt`); it cannot be recovered. On a rebuild, restore it from KeePassXC to the same path before running step 36 (see [nas.md](nas.md)) |
| 9 | NAS shares | `./bootstrap.sh --only 36,70` then `./bootstrap.sh --only 10,60`: the NAS login is read from the vnas repo's encrypted secrets, nothing to type (see [nas.md](nas.md)) |
| 10 | SSH to the NAS | `./bootstrap.sh --only 75`, after steps 6, 8 and 9: the key is read from the vnas repo's encrypted secrets, nothing to export (see [nas.md](nas.md#ssh)) |
| - | Git author | asked by `chezmoi init` (stored in `~/.config/chezmoi/chezmoi.toml`) |

Step 70 also restores the [desktop account picture](cosmic.md#account-picture) from the private `vnas` checkout.

Dotfiles are not applied automatically: run `chezmoi diff`, then `chezmoi apply`.

Until step 3 is done, nothing can be pushed from the new machine. Commits made before then
stay local.
