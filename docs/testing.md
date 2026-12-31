# Testing

## Containers (no spare machine needed)

```bash
tests/docker-test.sh ubuntu          # Ubuntu 24.04, steps 10,20,30,50
tests/docker-test.sh fedora          # Fedora 43, same steps
tests/docker-test.sh fedora --only 10   # just the base packages
IMAGE=fedora:44 tests/docker-test.sh fedora
```

Needs docker. CI (`.github/workflows/distro-tests.yml`) runs this for both distros on every PR and every Monday,
to find what breaks without a change here (renamed packages, dead URLs). GitHub disables the weekly run after 60 days
without activity in the repo: enable it again with `gh workflow enable distro-tests.yml`. The repo is mounted read-only and the run is as a non-root sudo user,
like a real machine. Takes several minutes (it really downloads and installs).

**Not covered by containers:** step 40 (flatpak; it has its own CI job, `.github/workflows/flatpak-test.yml`, on a runner VM: only on flatpak-related PRs and on demand), systemd services, the desktop
(COSMIC), drivers and Secure Boot. The Fedora image shims `sysctl` because some rpms
(megasync) write kernel settings that containers forbid.

## Quick checks

```bash
./bootstrap.sh --dry-run            # lists the steps, changes nothing
./bootstrap.sh --only 10,20         # run only some steps
shellcheck $(git ls-files '*.sh')   # CI runs this too (required to merge)
# no shellcheck installed? use docker:
docker run --rm -v "$PWD:/mnt:ro" -w /mnt koalaman/shellcheck:stable $(git ls-files '*.sh')
```

## On a real machine

Re-running is safe: every step skips what is already installed. For a clean test of
the dotfiles step without touching your home, use a scratch `HOME`
(`HOME=$(mktemp -d) ./scripts/20-chezmoi.sh`).
