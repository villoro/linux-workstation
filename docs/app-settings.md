# App settings (Sublime Text, Tabby)

Managed by chezmoi under `dotfiles/dot_config/`.

| App | File | Mode |
|---|---|---|
| Sublime Text | `Packages/User/Preferences.sublime-settings` | managed: `chezmoi apply` restores it |
| Sublime Text | `Packages/User/Package Control.sublime-settings` | `create_`: seeded once |
| Tabby | `config.yaml` | `create_`: seeded once |

**`create_` files** (chezmoi prefix) are written only if the file doesn't exist yet, and never
overwritten afterwards. Used for files the app rewrites itself (Package Control updates its
package list; Tabby saves its config), so `chezmoi apply` can't clobber live changes. The
package list in `Package Control.sublime-settings` makes Sublime install those packages the
first time it starts on a new machine.

To update the repo copy after changing settings in the app, copy the file back into
`dotfiles/dot_config/...` (keep the `create_` prefix) and open a PR.

## Checked before committing
- No tokens, hosts, usernames or emails in the Tabby config (no SSH profiles; config sync empty).
- Sublime's license (`Local/License.sublime_license`) and session files are **not** managed.
- Sublime Merge has no user settings.
- Tabby's profile/SSH data, if you add any later, would end up in `config.yaml`: review before
  copying it back into this public repo.
