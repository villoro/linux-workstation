# dotfiles (chezmoi source)

Managed with [chezmoi](https://www.chezmoi.io/). Naming: `dot_foo` -> `~/.foo`,
`*.tmpl` files are templates. Personal values (name, email) are asked on first
`chezmoi init` and stored in `~/.config/chezmoi/chezmoi.toml`, not in git.

## Everyday use

```bash
chezmoi diff            # what would change in $HOME
chezmoi apply           # apply it (overwrites differing files - read the diff first!)
chezmoi add ~/.foo      # start managing a file (review it for secrets first; repo is public)
chezmoi edit ~/.foo     # edit the source copy
```

Per-distro differences: use `{{ if eq .chezmoi.osRelease.id "fedora" }}` in templates.

## Directory permissions

chezmoi sets managed directories to `0777 & ~umask` (775 with the default umask 002), so
`~/.config` (normally 700) and Sublime/Tabby's dirs would be loosened on `chezmoi apply`.
Those source dirs carry the `private_` prefix (`private_dot_config`, `private_sublime-text`,
`private_tabby`, ...) to keep them at 700. Keep that prefix if you rename or add such dirs.
