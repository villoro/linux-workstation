# Agent guide

Repo purpose and layout: see [README.md](README.md). This file is for AI agents
(and humans) making changes.

## Rules

- Work on a branch and open a PR; never push to `main` (except the initial commit).
- **Never commit secrets or personal data.** The repo is public.
- Scripts: bash, `set -euo pipefail`, idempotent, no running as root,
  must pass `shellcheck`.
- Must work on both Pop!_OS (apt) and Fedora (dnf). Detect via `/etc/os-release`;
  don't assume one distro.
- Package names are data: put them in `packages/`, not inline in scripts.
- Dotfiles live in `dotfiles/` (chezmoi source). Machine-specific values use
  chezmoi templates, not forked files.
- Document non-obvious fixes in `docs/` (symptom, cause, fix, distro/version),
  so the next person doesn't rediscover them.
- Keep changes small and focused: one topic per PR.

## Environment notes

- Main machine: Pop!_OS 24.04, COSMIC desktop, bash.
- Old laptop: Fedora COSMIC; BIOS locked, Secure Boot on (affects third-party
  kernel modules/drivers).
