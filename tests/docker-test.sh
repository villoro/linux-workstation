#!/usr/bin/env bash
# Run bootstrap.sh in a clean container to test a distro without a spare machine.
# Usage: tests/docker-test.sh <ubuntu|fedora> [--only 10,20,...]
# Default steps (10,20,25,30,50) skip 40 (flatpak: needs user namespaces and big installs that
# containers don't give; it has its own CI job on a runner VM) and 90 (upgrade: a full system
# upgrade is slow and pointless in a fresh container). Needs docker. The repo is mounted read-only,
# except logs/: bootstrap.sh needs it. The log of the test is saved here, in logs/test-<distro>/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOGS="$ROOT/logs/test-${1:-}"
case "${1:-}" in
    ubuntu) IMAGE="${IMAGE:-ubuntu:24.04}"
            PREP='userdel -r ubuntu 2>/dev/null; apt-get update -qq && apt-get install -y -qq sudo curl ca-certificates >/dev/null' ;;
    fedora) IMAGE="${IMAGE:-fedora:45}"
            # sysctl shim: some rpms (megasync) write kernel settings in %post, which containers forbid
            # shellcheck disable=SC2016  # $(...) must expand inside the container, not here
            PREP='dnf install -y -q sudo curl util-linux procps-ng >/dev/null && printf "#!/bin/sh\nexit 0\n" > "$(command -v sysctl)"' ;;
    *) echo "Usage: $0 <ubuntu|fedora> [--only 10,20,...]" >&2; exit 2 ;;
esac
shift
ARGS=("$@")
[[ " ${ARGS[*]} " == *" --only "* ]] || ARGS+=(--only "10,20,25,30,50")

# Same uid as the repo owner so the (possibly 0700) mount stays readable.
UID_HOST="$(id -u)"
mkdir -p "$LOGS"
docker run --rm -v "$ROOT:/repo:ro" -v "$LOGS:/repo/logs" -e CHEZMOI_NAME="Test User" -e CHEZMOI_EMAIL="test@example.com" "$IMAGE" bash -c "
    set -e
    $PREP
    useradd -u $UID_HOST -m tester
    echo 'tester ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/tester
    su tester -c 'cd /repo && ./bootstrap.sh ${ARGS[*]}'
    if [[ ' ${ARGS[*]} ' =~ [\ ,]25[\ ,] ]]; then
        echo '==> Verifying dotfiles apply and the shell loads them'
        su tester -c 'export PATH=\$HOME/.local/bin:\$PATH
            chezmoi apply --force
            bash -ic \"type -t up claude codex && alias cdg && type up | grep -q /repo/scripts/90-upgrade.sh\"'
    fi
"
