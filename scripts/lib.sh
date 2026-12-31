#!/usr/bin/env bash
# Shared helpers. Source this file; do not execute it.

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# start_log <name>: copy all the output to logs/<name>-<timestamp>.log (gitignored); logs/latest.log points at it.
# Without a log there is no traceability, so it stops the script if the log can't be written. Call it before any change.
# Does nothing in a step started by bootstrap.sh, which is already logged. Needs ROOT.
start_log() {
    [[ -z "${WORKSTATION_LOG:-}" ]] || return 0
    local dir="$ROOT/logs"
    WORKSTATION_LOG="$dir/$1-$(date +%Y%m%d-%H%M%S).log"
    { mkdir -p "$dir" && : > "$WORKSTATION_LOG" && ln -sf "$(basename "$WORKSTATION_LOG")" "$dir/latest.log"; } 2>/dev/null \
        || die "Cannot write the log in $dir. Logs are mandatory, so nothing was run."
    export WORKSTATION_LOG
    exec > >(tee -a "$WORKSTATION_LOG") 2>&1
    log "Logging to $WORKSTATION_LOG"
}

have() { command -v "$1" >/dev/null 2>&1; }

# Sets DISTRO_ID and PKG_MANAGER (apt|dnf) from /etc/os-release.
detect_distro() {
    [[ -r /etc/os-release ]] || die "Cannot read /etc/os-release"
    # shellcheck disable=SC1091
    . /etc/os-release
    DISTRO_ID="${ID:-unknown}"
    local family=" ${ID:-} ${ID_LIKE:-} "
    case "$family" in
        *" debian "*|*" ubuntu "*) PKG_MANAGER=apt ;;
        *" fedora "*|*" rhel "*)   PKG_MANAGER=dnf ;;
        *) die "Unsupported distro: ${PRETTY_NAME:-$DISTRO_ID}" ;;
    esac
    export DISTRO_ID PKG_MANAGER
}

# Print entries of a package list file: strips comments and blank lines.
read_list() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"
}

# resolve_apt_alternative <entry>: an entry may list alternatives as "new-name|old-name" (for
# packages renamed between releases). Print the first one apt can install; if none can, print
# the first name so apt reports the error.
resolve_apt_alternative() {
    local entry="$1" name
    local -a names
    IFS='|' read -ra names <<< "$entry"
    for name in "${names[@]}"; do
        if apt-cache policy "$name" 2>/dev/null | grep -q 'Candidate: [^(]'; then
            printf '%s\n' "$name"
            return 0
        fi
    done
    printf '%s\n' "${names[0]}"
}

# curl with retries, for flaky networks (CI runners, vendor mirrors).
fetch() { curl -fsSL --retry 4 --retry-delay 3 --retry-all-errors "$@"; }

# run_remote_script <url> <sh|bash> [args...]: download to a file (with retries), then run it.
# Safer than `curl | sh`: a dropped connection can't execute a truncated script.
run_remote_script() {
    local url="$1" shell="$2" tmp
    shift 2
    tmp="$(mktemp)"
    fetch -o "$tmp" "$url" || { rm -f "$tmp"; die "Download failed: $url"; }
    "$shell" "$tmp" "$@"
    local rc=$?
    rm -f "$tmp"
    return $rc
}
