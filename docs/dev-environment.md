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

## Agent config

`scripts/35-agents.sh` clones my private `vagents-config` repo to `~/GIT/vagents-config` and runs its
`install.sh`. That script symlinks my global agent instructions and skills into `~/.claude`, `~/.codex`
and `~/.agents/skills`; the repo's README has the details.
If the repo is already cloned and on `main`, the step pulls it first, so `./bootstrap.sh --only 35` also updates a
machine to the latest rules and skills.

The repo is private, so a fresh machine can't clone it until `gh auth login` is done
([manual step 3](manual-setup.md)). Until then the step warns and skips without failing. Run
`./bootstrap.sh --only 35` afterwards. It is not in the container tests for the same reason.

Bump `NVM_VERSION` / `NODE_VERSION` in the script when upgrading.
