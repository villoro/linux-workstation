# Agent guide

Repo purpose and layout: see [README.md](README.md). This file is for AI agents
(and humans) making changes.

## Rules

- Work on a branch and open a PR. `main` is protected (squash-merge only, `shellcheck`
  must pass); direct pushes are rejected. Branch from `main`, not from another PR's
  branch: a stacked PR merges into its base branch and never reaches `main`.
- **Never commit secrets or personal data.** The repo is public.
- Scripts: bash, `set -euo pipefail`, idempotent, no running as root,
  must pass `shellcheck`.
- Must work on both Pop!_OS (apt) and Fedora (dnf). Detect via `/etc/os-release`;
  don't assume one distro.
- **Logs are mandatory** (traceability): anything that changes the machine calls `start_log` (`scripts/lib.sh`)
  first and stops if the log can't be written. Never skip the log to make something work.
- Package names are data: put them in `packages/`, not inline in scripts.
- Dotfiles live in `dotfiles/` (chezmoi source). Machine-specific values use
  chezmoi templates, not forked files.
- **No scheduled CI runs** (`schedule:` in a workflow): they consume quota. CI runs on PRs and on demand.
- Document non-obvious fixes in `docs/` (symptom, cause, fix, distro/version),
  so the next person doesn't rediscover them.
- Keep changes small and focused: one topic per PR.

## Environment notes

- Workstation: Pop!_OS 26.04, COSMIC desktop, bash, GTX 1070 (see `docs/nvidia-pascal.md`).
- Work laptop: Pop!_OS 24.04, COSMIC desktop, bash.
- Mini PC (Geekom AS6): will get the latest Pop!_OS, not installed yet.
- Old laptop: Fedora COSMIC; BIOS locked, Secure Boot on (affects third-party
  kernel modules/drivers).
