#!/usr/bin/env bash
# Clones my other repos (packages/repos.txt) into ~/GIT. Existing working trees are left untouched.
# Tries HTTPS first (works for public repos before any GitHub login), then SSH (private repos,
# once your SSH key is on GitHub). Never prompts. A repo that can't be cloned either way is a
# warning, not a failure (log in with `gh auth login` or add your SSH key, then re-run this step).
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
        if GIT_TERMINAL_PROMPT=0 git clone -q "https://github.com/$repo.git" "$dest" 2>/dev/null; then
            :
        elif GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" \
            git clone -q "git@github.com:$repo.git" "$dest"; then
            log "$repo: cloned over SSH"
        else
            warn "$repo: clone failed over HTTPS and SSH (private? run 'gh auth login' or add your SSH key, then re-run step 70)"
        fi
    fi
done < <(read_list "$ROOT/packages/repos.txt")

# vnas already supplies the workstation's encrypted settings after GitHub login.
if [[ -d "$GIT_DIR_BASE/vnas/.git" ]]; then
    "$ROOT/scripts/apply-account-picture.sh" "$GIT_DIR_BASE/vnas" ||
        warn "Could not restore the account picture"
fi
