# Dev environment

Installed by `scripts/30-dev.sh` (idempotent; each tool is skipped if present).

| Tool | Method | Notes |
|---|---|---|
| uv | astral.sh installer | to `~/.local/bin` |
| nvm + Node | nvm install script (pinned `NVM_VERSION`) | Node major set by `NODE_VERSION`; installer appends nvm init to your shell rc |
| Claude Code | claude.ai native installer | self-updates |
| codex | `npm install -g @openai/codex` | lives under the nvm Node's global bin |
| prek | `uv tool install prek` | |

Not scripted:
- **Orca IDE** (stablyai/orca): installed by step 50 from the latest GitHub release (rpm/deb, `orca-ide`, in `/opt/Orca`); it updates itself afterwards.
- **Docker**: needs the vendor apt/dnf repo; handled in the apps PR.

Bump `NVM_VERSION` / `NODE_VERSION` in the script when upgrading.
