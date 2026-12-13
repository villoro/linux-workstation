# Shell setup

Personal aliases and functions live in `dotfiles/dot_bashrc.d/50-personal.sh.tmpl`
and are applied by chezmoi to `~/.bashrc.d/50-personal.sh`.

- `scripts/25-shell.sh` makes sure `~/.bashrc` loads `~/.bashrc.d/*.sh`. Fedora's default
  `.bashrc` already does; Ubuntu/Pop!_OS's does not, so one guarded block is appended
  (only if `.bashrc` doesn't already mention `bashrc.d`). Nothing else in `.bashrc` is touched.
- `up` is a shell function that runs this repo's `scripts/90-upgrade.sh` (system packages incl.
  vendor repos, flatpaks, cleanup, optional Docker prune). It is a function, not an alias, so a
  clone path with spaces works, and the path comes from chezmoi's source dir, so the repo can
  live anywhere.
- `claude --yolo` / `codex --yolo` skip permission prompts. Intentional; use with care.
- Git (`dotfiles/dot_gitconfig.tmpl`): `fetch` and `pull` prune remote branches and tags deleted
  on GitHub. `git gone` also deletes local branches whose remote branch is gone. It uses `-D`,
  since squash merges don't look merged to git, so a branch deleted on GitHub without merging
  loses its local commits too. Branches that were never pushed are kept.

**Not managed:** lines that installers add to `~/.bashrc` themselves (nvm, `~/.local/bin/env`,
the Orca shim). Their installers add them again on a new machine.

**On an existing machine:** your current `.bashrc` may already define these aliases (including
an old `alias up="sudo apt update ..."`). The managed file loads after them (step 25 appends
the loader at the end), redefines them identically, and runs `unalias up` first, because an
alias and a function of the same name is a syntax error. So it is safe; you can still delete
the old copies from `.bashrc`.

`tests/docker-test.sh` applies the dotfiles and checks that a fresh interactive shell
has `up`, `claude`, `codex` and `cdg` on both distros.
