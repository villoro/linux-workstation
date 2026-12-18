#!/usr/bin/env bash
# sops + age, used to read the secrets of the vnas NAS repo (SMB login, stack passwords) and to edit them.
# Installs both into ~/.local/bin (pinned versions, sha256-verified, no sudo) and creates your age key
# (~/.config/sops/age/keys.txt) if it does not exist. The PRIVATE key must be saved in KeePass: the
# script says so and, in a terminal, waits until you type "saved". See docs/nas.md.
# Idempotent: skips what is already there.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

SOPS_VERSION="3.13.3"
SOPS_SHA256="e5bec3346a873ae91d871550f3e698c1aad962aff462a080e40f25fde17fef6b"
AGE_VERSION="1.4.0"
AGE_SHA256="63d2f666efd5456eff86c956449ecb322f2b6eb6c5a5af4714ebb318650867cd"

[[ "$(uname -m)" == x86_64 ]] || die "This step only knows the linux amd64 downloads (found $(uname -m))"
have curl || die "curl is required (run 10-packages.sh first)"

BIN="$HOME/.local/bin"
mkdir -p "$BIN"
export PATH="$BIN:$PATH"

# fetch_verified <url> <sha256> <dest>: download, check the hash, remove the file if it is wrong.
fetch_verified() {
    fetch -o "$3" "$1"
    echo "$2  $3" | sha256sum -c --quiet - || { rm -f "$3"; die "Checksum mismatch for $1"; }
}

if have sops && [[ "$(sops --version 2>/dev/null)" == *"$SOPS_VERSION"* ]]; then
    log "sops $SOPS_VERSION: already installed"
else
    log "sops $SOPS_VERSION: installing into $BIN"
    tmp="$(mktemp)"
    fetch_verified "https://github.com/getsops/sops/releases/download/v$SOPS_VERSION/sops-v$SOPS_VERSION.linux.amd64" "$SOPS_SHA256" "$tmp"
    install -m 755 "$tmp" "$BIN/sops"
    rm -f "$tmp"
fi

if have age-keygen && [[ "$(age --version 2>/dev/null)" == *"$AGE_VERSION"* ]]; then
    log "age $AGE_VERSION: already installed"
else
    log "age $AGE_VERSION: installing into $BIN"
    tmp="$(mktemp -d)"
    fetch_verified "https://github.com/FiloSottile/age/releases/download/v$AGE_VERSION/age-v$AGE_VERSION-linux-amd64.tar.gz" "$AGE_SHA256" "$tmp/age.tgz"
    tar -xzf "$tmp/age.tgz" -C "$tmp"
    install -m 755 "$tmp/age/age" "$tmp/age/age-keygen" "$BIN/"
    rm -rf "$tmp"
fi

key="$HOME/.config/sops/age/keys.txt"
if [[ -f "$key" ]]; then
    log "age key: $key exists (public key: $(age-keygen -y "$key"))"
    exit 0
fi

mkdir -p "$(dirname "$key")"
chmod 700 "$(dirname "$key")"
age-keygen -o "$key" 2>/dev/null
chmod 600 "$key"
{
    echo "################################################################"
    echo "ACTION REQUIRED (you): a NEW age PRIVATE key was created:"
    echo "  $key"
    echo "Save the whole file in KeePass NOW. It cannot be recovered, and"
    echo "without it you cannot read the NAS secrets. Show it with:"
    echo "  cat $key"
    echo "If you already have this key in KeePass, restore that one to the"
    echo "same path instead (delete the new file first)."
    echo "################################################################"
} >&2
log "age public key (not secret): $(age-keygen -y "$key")"

if [[ -t 0 ]]; then
    answer=""
    while [[ "$answer" != "saved" ]]; do
        read -rp 'Type "saved" once the key is in KeePass: ' answer
    done
fi
