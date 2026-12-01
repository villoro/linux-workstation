# Shell setup

Personal aliases and functions live in `dotfiles/dot_bashrc.d/50-personal.sh.tmpl`
and are applied by chezmoi to `~/.bashrc.d/50-personal.sh`.

- `scripts/25-shell.sh` makes sure `~/.bashrc` loads `~/.bashrc.d/*.sh`. Fedora's default
  `.bashrc` already does; Ubuntu/Pop!_OS's does not, so one guarded block is appended
  (only if `.bashrc` doesn't already mention `bashrc.d`). Nothing else in `.bashrc` is touched.
- `up` is templated: apt + flatpak on Debian/Ubuntu/Pop!_OS, dnf + flatpak on Fedora.
- `claude --yolo` / `codex --yolo` skip permission prompts. Intentional; use with care.

**Not managed:** lines that installers add to `~/.bashrc` themselves (nvm, `~/.local/bin/env`,
the Orca shim). Their installers add them again on a new machine.

**On an existing machine:** your current `.bashrc` already defines these aliases. After
`chezmoi apply` they are defined twice (harmless). You can delete the old copies from `.bashrc`.

`tests/docker-test.sh` applies the dotfiles and checks that a fresh interactive shell
has `up`, `claude`, `codex` and `cdg` on both distros.
