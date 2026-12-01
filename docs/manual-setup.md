# Manual steps after bootstrap

This repo is public and holds **no secrets**. Restore these by hand on a new machine:

| What | How |
|---|---|
| SSH keys | restore from password manager / backup into `~/.ssh` (`chmod 700 ~/.ssh`, keys `600`) |
| GitHub CLI | `gh auth login` |
| Git author | asked by `chezmoi init` (stored in `~/.config/chezmoi/chezmoi.toml`) |
| Claude Code / codex | run `claude` / `codex` and log in |
| KeePassXC database | comes with the file sync below; open it from KeePassXC |
| Dropbox / MEGA | start the apps and sign in |
| Tailscale | `sudo tailscale up` |
| Docker without sudo | `sudo usermod -aG docker $USER`, then log out and in |

Dotfiles are not applied automatically: run `chezmoi diff`, then `chezmoi apply`.
