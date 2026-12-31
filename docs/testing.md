# Testing

## Containers (no spare machine needed)

```bash
tests/docker-test.sh ubuntu          # Ubuntu 26.04, steps 10,20,30,50
tests/docker-test.sh fedora          # Fedora 45, same steps
tests/docker-test.sh fedora --only 10   # just the base packages
IMAGE=ubuntu:24.04 tests/docker-test.sh ubuntu   # another version, like the one of the work laptop
```

Needs docker. CI (`.github/workflows/distro-tests.yml`) runs this for both distros on every PR. The repo is mounted read-only, except
`logs/`: the log of each test is saved in `logs/test-<distro>/`. And the run is as a non-root sudo user,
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
