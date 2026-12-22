# Sublime Text settings

Managed by chezmoi under `dotfiles/private_dot_config/`.

| App | File | Mode |
|---|---|---|
| Sublime Text | `Packages/User/Preferences.sublime-settings` | managed: `chezmoi apply` restores it |
| Sublime Text | `Packages/User/Package Control.sublime-settings` | `create_`: seeded once |

**`create_` files** (chezmoi prefix) are written only if the file doesn't exist yet, and never
overwritten afterwards. Package Control updates its own list, so the `create_` prefix
preserves those updates. Sublime installs the packages listed in
`Package Control.sublime-settings` the first time it starts on a new machine.

To update the repo copy after changing settings in the app, copy the file back into
`dotfiles/private_dot_config/...` (keep the `create_` prefix) and open a PR.

## Checked before committing
- Sublime's license (`Local/License.sublime_license`) and session files are **not** managed.
- Sublime Merge has no user settings.
