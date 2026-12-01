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
