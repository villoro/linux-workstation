# linux-workstation

Everything needed to take a fresh Linux machine to my working setup:
install scripts, portable config files and troubleshooting docs.

> Status: scaffolding. Scripts and configs are added incrementally via PRs.

## Supported systems

| Distro | Package manager | Machine |
|---|---|---|
| Pop!_OS 24.04 (COSMIC) | apt + flatpak | main work machine |
| Fedora COSMIC | dnf + flatpak | old work laptop (locked BIOS, Secure Boot) |

## Planned layout

```
bootstrap.sh     # single entry point; detects distro, dispatches
scripts/         # idempotent install steps (bash)
packages/        # apt.txt, dnf.txt, flatpak.txt - data, not logic
dotfiles/        # chezmoi source directory
docs/            # setup notes, troubleshooting, decisions
```

## Principles

- **Bash only**, no dependencies beyond what a fresh install has (plus git).
- **Idempotent**: re-running any script is safe.
- **No root**: scripts call `sudo` only where needed.
- **Data separate from logic**: package lists live in `packages/`.
- **Public repo: no secrets, ever.** Keys and tokens are restored manually
  (see `docs/`).
- Dotfiles are managed with [chezmoi](https://www.chezmoi.io/) so
  per-machine/per-distro differences use templates.

## Usage

Not available yet. Once `bootstrap.sh` exists:

```bash
git clone https://github.com/villoro/linux-workstation.git ~/GIT/linux-workstation
cd ~/GIT/linux-workstation && ./bootstrap.sh
```

## Contributing (to myself)

`main` only gets this initial scaffold directly; all further changes go
through pull requests. See [AGENTS.md](AGENTS.md).

## License

[MIT](LICENSE)
