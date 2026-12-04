# First run on the real Fedora laptop

Containers have already run steps 10, 20, 25, 30 and 50 on Fedora 43, and step 40 ran on an
Ubuntu runner VM. What they **cannot** check is the real machine. This is the checklist for
that first run. Anything that fails: record it in `docs/` (symptom, cause, fix, Fedora version).

## Before

- Fedora version: `cat /etc/os-release | head -3`. Tested: 43. MEGA RPM URLs were checked for 43, 44
  and 45 only; on another version the MEGA download may 404 (the other apps still install).
- COSMIC version: `cosmic-comp --version`. The COSMIC dotfiles were written on Pop!_OS'
  COSMIC (1.x pre-release builds); Fedora's may differ.
- Secure Boot state: `mokutil --sb-state` (see [secure-boot-fedora.md](secure-boot-fedora.md)).
- `sudo` works, network works, `git` installed (`sudo dnf install -y git`).

## Run

```bash
git clone https://github.com/villoro/linux-workstation.git ~/GIT/linux-workstation
cd ~/GIT/linux-workstation
./bootstrap.sh --dry-run          # see the steps
./bootstrap.sh                    # logs to logs/bootstrap-<timestamp>.log (gitignored)
```

Needs a terminal: step 20 asks for your git name and email. Then open a **new shell**
(PATH/nvm/aliases). Each step is safe to re-run, and a failing app in step 50 doesn't stop
the others; it is listed at the end.

## Check

| Step | Check |
|---|---|
| 10 | `git --version && gh --version && btop --version && 7z i | head -3` |
| 20 | `chezmoi --version && cat ~/.config/chezmoi/chezmoi.toml` |
| 25 | `type up claude codex cdg` after `chezmoi apply` (aliases come from the dotfiles) |
| 30 | `uv --version && node --version && claude --version && codex --version && prek --version` |
| 40 | `flatpak list --user --app` shows Slack, Obsidian, Spotify, Dropbox, VLC |
| 50 | `rpm -q docker-ce brave-browser google-chrome-stable sublime-text sublime-merge tailscale megasync tabby-terminal` |

Docker without sudo: `sudo usermod -aG docker $USER`, log out and in, `docker run --rm hello-world`.

## Dotfiles (review first!)

```bash
chezmoi diff        # read it
chezmoi apply       # changes the live COSMIC desktop immediately
```

Expect on the first apply: keyboard layout `es` / variant `cat` (override
`xkb_layout` / `xkb_variant` under `[data]` in `~/.config/chezmoi/chezmoi.toml` if this
laptop's keyboard differs), panel/dock layout, pinned apps (apps not installed yet show
no icon), terminal and clock settings.

## Risks checked on the first real run (Fedora 45): all OK

These were unverified before the run; outcome in bold.

- **MEGA** (step 50): its rpm runs `sysctl` in a scriptlet (shimmed in the container). **OK on
  real Fedora 45:** installed; only the harmless rpm keyring-lock messages below.
  If a future install reports a failed transaction, check `rpm -q megasync` before assuming
  the package is missing.
- **Flatpak** (step 40): per-user Flathub remote (`flatpak remote-add --user`), to avoid
  Fedora's filtered system remote. **OK:** step 40 completed and the apps were installed.
- **COSMIC config** on Fedora's COSMIC build: **OK**, confirmed by the repo owner after
  `chezmoi apply` (panel, dock, keyboard and settings all as expected). If it ever misbehaves,
  `chezmoi forget` the offending path.

## Findings from the first real run (Fedora 45 COSMIC, Dec 2026)

All six steps completed and every package/app checked above was installed.

- **`git` missing on a fresh install**: `git: command not found` on the clone. Fix:
  `sudo dnf install -y git` first (now in the README).
- **rpm "keyring lock" errors for Chrome and MEGA**: during install the log shows
  `error: can't create keyring lock on /usr/lib/sysimage/rpm/.keyring.lock` and
  `key 1 import failed`. Cause: the packages' `%post` scriptlets try to import their own
  signing key while dnf holds the rpm lock. Harmless: the transaction completes and the
  repo keys are imported by dnf from the `.repo` file (Fedora 45).
- **`codex` / `node` not found right after bootstrap**: they live under nvm; open a new shell.
- **docker and tailscaled were not enabled**: step 50 now runs
  `systemctl enable --now docker tailscaled` (skipped in containers).
- **Firefox is the default browser** on Fedora COSMIC: step 50 now runs
  `xdg-settings set default-web-browser brave-browser.desktop` once Brave is installed.
- **Brave asks to "Choose password for new keyring"** on first run: that is the system
  keyring (`gnome-keyring`, pulled in by the Tabby rpm) holding Brave's local encryption key.
  Passwords live in KeePassXC only, so step 50 writes a per-user
  `~/.local/share/applications/brave-browser.desktop` that launches Brave with
  `--password-store=basic` (no keyring). If the prompt already appeared: cancel it and
  restart Brave.
- **Broken Dropbox tray icon** (COSMIC panel, Fedora 45): the Dropbox flatpak sets the tray
  icon theme path to `/app/extra/...`, which only exists inside the sandbox, so the panel
  can't find `dropboxstatus-*`. Fix: copy its `hicolor` icons to `~/.local/share/icons`
  (`install_dropbox_tray_icons` in `scripts/lib.sh`, run by steps 40 and 90); restart Dropbox.

- **Orca asks to "Choose password for new keyring"** (twice) on first launch: same cause as
  Brave (Electron/Chromium use the system keyring for their encryption key). Step 50 now writes
  a per-user `~/.local/share/applications/orca-ide.desktop` with `--password-store=basic`
  (shared `no_keyring_launcher` helper). Cancel the prompts, quit Orca, start it from the launcher.
- **`!` prefix**: `! cmd` only works inside Claude Code; in a normal terminal bash
  history expansion swallows it and nothing runs.

## What to send back if something fails

`logs/latest.log`, `cat /etc/os-release`, `cosmic-comp --version`, `mokutil --sb-state`, and
the exact failing command.
