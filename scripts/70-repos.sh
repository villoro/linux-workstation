#!/usr/bin/env bash
# Clones my other repos (packages/repos.txt) into ~/GIT. Existing clones are left untouched.
# Uses HTTPS so it works before GitHub login; a private repo that can't be cloned is a
# warning, not a failure (log in with `gh auth login`, then re-run this step).
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

have git || die "git is required (run 10-packages.sh first)"

GIT_DIR_BASE="$HOME/GIT"
mkdir -p "$GIT_DIR_BASE"

while read -r repo; do
    dest="$GIT_DIR_BASE/${repo##*/}"
    if [[ -d "$dest/.git" ]]; then
        log "$repo: already cloned"
    elif [[ -e "$dest" ]]; then
        warn "$repo: $dest exists but is not a git repo, skipping"
    else
        log "$repo: cloning into $dest"
        GIT_TERMINAL_PROMPT=0 git clone "https://github.com/$repo.git" "$dest" \
            || warn "$repo: clone failed (private? run 'gh auth login' and re-run step 70)"
    fi
done < <(read_list "$ROOT/packages/repos.txt")
