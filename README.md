# linux-workstation

Everything needed to take a fresh Linux machine to my working setup: install scripts,
portable config files and troubleshooting docs.

## Supported systems

| Distro | Package manager | Machine | Tested |
|---|---|---|---|
| Pop!_OS 26.04 (COSMIC) | apt + flatpak | workstation (GTX 1070) | in a Ubuntu 26.04 container |
| Pop!_OS 26.04 (COSMIC) | apt + flatpak | mini PC (Geekom AS6), not installed yet | in a Ubuntu 26.04 container |
| Pop!_OS 24.04 (COSMIC) | apt + flatpak | work laptop | by hand: `IMAGE=ubuntu:24.04 tests/docker-test.sh ubuntu` |
| Fedora 45 COSMIC | dnf + flatpak | old work laptop (locked BIOS, Secure Boot) | in a Fedora 45 container, and a full real run on a fresh Fedora 45 install (all steps OK, see [docs/fedora-first-run.md](docs/fedora-first-run.md)) |

The flatpak step (40) and desktop pieces (COSMIC, Secure Boot, drivers) can't be tested in
containers. See [docs/testing.md](docs/testing.md).

## Usage

On a fresh Fedora, `git` is not installed yet: `sudo dnf install -y git` first.
Run everything in a normal terminal (not through an AI agent): sudo asks for your password
and step 20 asks for your git name and email.

```bash
git clone https://github.com/villoro/linux-workstation.git ~/GIT/linux-workstation
cd ~/GIT/linux-workstation
./bootstrap.sh --dry-run      # list the steps, change nothing
./bootstrap.sh                # run everything (asks for sudo when needed)
./bootstrap.sh --only 10,20   # run only some steps (by number)
```

Re-running is safe: each step skips what is already installed.
Every run is logged to `logs/bootstrap-<timestamp>.log` (gitignored; `logs/latest.log` is the newest), and `up` to
`logs/upgrade-<timestamp>.log`. Logs are mandatory: if the log can't be written, the script stops before the first step.
Send that file when something fails.

| Step | Script | Does |
|---|---|---|
| 10 | `scripts/10-packages.sh` | base CLI tools from `packages/apt.txt` / `dnf.txt` |
| 15 | `scripts/15-gpu.sh` | GPU driver chosen from the hardware (NVIDIA Pascal/GTX 10xx on apt; no-op elsewhere) |
| 16 | `scripts/16-boot-menu.sh` | Windows + Linux machines (Pop!_OS or Fedora): boot menu for 30 s, then Windows (no-op without Windows, or with BitLocker) |
| 20 | `scripts/20-chezmoi.sh` | installs chezmoi, points it at `dotfiles/` (does **not** apply) |
| 25 | `scripts/25-shell.sh` | makes `~/.bashrc` load `~/.bashrc.d/` (where the dotfiles put my aliases) |
| 30 | `scripts/30-dev.sh` | uv, nvm + Node, Claude Code, codex, prek |
| 35 | `scripts/35-agents.sh` | clones or updates my private agent config (`vagents-config`) and links it into Claude Code and Codex; skipped until GitHub login works |
| 36 | `scripts/36-secrets.sh` | sops + age into `~/.local/bin` (no sudo) and your age key; **save the key in KeePass** |
| 40 | `scripts/40-flatpak.sh` | Flathub + apps from `packages/flatpak.txt`; VLC set as default video player |
| 50 | `scripts/50-vendor-apps.sh` | Docker, Brave, Chrome, Sublime, Tailscale, MEGA, Orca |
| 60 | `scripts/60-nas.sh` | NAS SMB shares from `packages/nas.txt` mounted at `/mnt/vnas/<share>` (fstab automount, over Tailscale); login read from the vnas repo's encrypted secrets |
| 70 | `scripts/70-repos.sh` | clones my repos (list in `packages/repos.txt`) into `~/GIT`: HTTPS first, SSH for private ones. Restores the desktop account picture from `vnas` when available |
| 75 | `scripts/75-nas-ssh.sh` | SSH access to the NAS (`ssh vnas`), with the key from the vnas repo's encrypted secrets; only warns if the repo, the age key or Tailscale is missing |
| 90 | `scripts/90-upgrade.sh` | upgrades system packages and flatpaks (same as the `up` shell command) |

After bootstrap, apply the dotfiles (git config, shell aliases, COSMIC settings) yourself, and do the
[manual steps](docs/manual-setup.md) (logins, keys):

```bash
chezmoi diff     # review first: apply overwrites and changes the live desktop
chezmoi apply
```

## Layout

```
bootstrap.sh     # entry point: detects distro, runs scripts/NN-*.sh in order
scripts/         # install steps (bash, idempotent) + lib.sh helpers
packages/        # apt.txt, dnf.txt, flatpak.txt, nas.txt, repos.txt - package names, NAS shares and repos as data
dotfiles/        # chezmoi source directory (gitconfig, shell aliases, COSMIC settings)
tests/           # docker-test.sh: run bootstrap in a clean container
docs/            # setup notes, testing, Fedora Secure Boot, COSMIC
```

## Docs

- [docs/README.md](docs/README.md): index
- [docs/testing.md](docs/testing.md): container tests, linting
- [docs/dev-environment.md](docs/dev-environment.md), [docs/cosmic.md](docs/cosmic.md),
  [docs/manual-setup.md](docs/manual-setup.md), [docs/nas.md](docs/nas.md),
  [docs/secure-boot-fedora.md](docs/secure-boot-fedora.md)

## Principles

- **Bash only**, no dependencies beyond what a fresh install has (plus git and curl).
- **Idempotent**: re-running any script is safe.
- **No root**: scripts call `sudo` only where needed.
- **Data separate from logic**: package lists live in `packages/` (vendor-repo apps in
  step 50 are the documented exception).
- **Public repo: no secrets, ever.** Keys and tokens are restored by hand.
- Dotfiles use [chezmoi](https://www.chezmoi.io/); per-machine differences are templates.
- Vendor installers (`curl | sh`, vendor repos) are used on purpose; each is listed in the
  scripts so they can be reviewed.

## Contributing (to myself)

`main` is protected: changes go through PRs, squash-merge only, and `shellcheck` must
pass. The Docker distro tests also run on every PR (not required yet). See
[AGENTS.md](AGENTS.md).

## License

[MIT](LICENSE)
