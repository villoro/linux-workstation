#!/usr/bin/env bash
# Apps that come from vendor repos or direct downloads: Docker, Brave, Chrome,
# Sublime Text/Merge, Tailscale, MEGAsync, Tabby, Orca. Works on apt and dnf distros.
# Each app is skipped if its main package is already installed, so re-running
# is safe. Adding a repo means trusting that vendor's signing key.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
[[ -n "${PKG_MANAGER:-}" ]] || detect_distro
# shellcheck disable=SC1091
. /etc/os-release

TABBY_VERSION="1.0.238"
# Ubuntu codename for apt repos (Pop!_OS sets UBUNTU_CODENAME).
CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
KEYRINGS=/etc/apt/keyrings
FAILED=()   # apps whose install failed; reported at the end so one failure doesn't block the rest
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

is_installed() {
    case "$PKG_MANAGER" in
        apt) dpkg -s "$1" >/dev/null 2>&1 ;;
        dnf) rpm -q "$1" >/dev/null 2>&1 ;;
    esac
}
pkg_install() {
    case "$PKG_MANAGER" in
        apt) sudo apt-get update && sudo apt-get install -y "$@" ;;
        dnf) sudo dnf install -y "$@" ;;
    esac
}
# Local package files: no `apt-get update` (a just-installed vendor package such
# as megasync may add its own repo, and refreshing it can fail on key setup).
pkg_install_file() {
    case "$PKG_MANAGER" in
        apt) sudo apt-get install -y "$@" ;;
        dnf) sudo dnf install -y "$@" ;;
    esac
}
# fetch_key <name> <url>: stores the key in $KEYRINGS and sets KEY_PATH.
# apt needs the extension to match the format: .asc = armored, .gpg = binary.
fetch_key() {
    local ext=gpg
    fetch -o "$TMP/$1.key" "$2"
    grep -q 'BEGIN PGP PUBLIC KEY BLOCK' "$TMP/$1.key" && ext=asc
    KEY_PATH="$KEYRINGS/$1.$ext"
    sudo install -d -m 0755 "$KEYRINGS"
    sudo install -m 0644 "$TMP/$1.key" "$KEY_PATH"
}
# apt_source <name> <uri> <suite> [components]: writes a deb822 source file
# (uses KEY_PATH from the preceding fetch_key)
apt_source() {
    local name="$1" uri="$2" suite="$3" comps="${4:-}"
    {
        echo "Types: deb"
        echo "URIs: $uri"
        echo "Suites: $suite"
        [[ -z "$comps" ]] || echo "Components: $comps"
        echo "Signed-By: $KEY_PATH"
    } | sudo tee "/etc/apt/sources.list.d/$name.sources" >/dev/null
}
# yum_repo <name> <url-of-.repo-file>
yum_repo() { fetch "$2" | sudo tee "/etc/yum.repos.d/$1.repo" >/dev/null; }

# vendor_app <label> <check-pkg> <install-pkgs...>; needs repo_<label> defined first
vendor_app() {
    local label="$1" check="$2"; shift 2
    if is_installed "$check"; then log "$label: already installed"; return; fi
    log "$label: adding repo and installing"
    ( "repo_$label" && pkg_install "$@" ) || { warn "$label: failed"; FAILED+=("$label"); }
}

repo_docker() {
    if [[ $PKG_MANAGER == apt ]]; then
        fetch_key docker https://download.docker.com/linux/ubuntu/gpg
        apt_source docker https://download.docker.com/linux/ubuntu "$CODENAME" stable
    else
        yum_repo docker https://download.docker.com/linux/fedora/docker-ce.repo
    fi
}
repo_brave() {
    if [[ $PKG_MANAGER == apt ]]; then
        fetch_key brave https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
        apt_source brave https://brave-browser-apt-release.s3.brave.com stable main
    else
        yum_repo brave https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo
    fi
}
repo_chrome() {
    if [[ $PKG_MANAGER == apt ]]; then
        fetch_key chrome https://dl.google.com/linux/linux_signing_key.pub
        apt_source chrome https://dl.google.com/linux/chrome/deb/ stable main
    else
        printf '%s\n' '[google-chrome]' 'name=google-chrome' \
            'baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64' \
            'enabled=1' 'gpgcheck=1' 'gpgkey=https://dl.google.com/linux/linux_signing_key.pub' |
            sudo tee /etc/yum.repos.d/google-chrome.repo >/dev/null
    fi
}
repo_sublime() {
    if [[ $PKG_MANAGER == apt ]]; then
        fetch_key sublime https://download.sublimetext.com/sublimehq-pub.gpg
        apt_source sublime https://download.sublimetext.com/ apt/stable/
    else
        sudo rpm --import https://download.sublimetext.com/sublimehq-rpm-pub.gpg
        yum_repo sublime https://download.sublimetext.com/rpm/stable/x86_64/sublime-text.repo
    fi
}
repo_tailscale() {
    if [[ $PKG_MANAGER == apt ]]; then
        fetch_key tailscale "https://pkgs.tailscale.com/stable/ubuntu/$CODENAME.noarmor.gpg"
        apt_source tailscale https://pkgs.tailscale.com/stable/ubuntu "$CODENAME" main
    else
        yum_repo tailscale https://pkgs.tailscale.com/stable/fedora/tailscale.repo
    fi
}

vendor_app docker docker-ce docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
vendor_app brave brave-browser brave-browser
vendor_app chrome google-chrome-stable google-chrome-stable
vendor_app sublime sublime-text sublime-text sublime-merge
vendor_app tailscale tailscale tailscale

# --- Direct package downloads (no repo added by us) ---
install_url() { # <label> <check-pkg> <url> <file>
    if is_installed "$2"; then log "$1: already installed"; return; fi
    log "$1: downloading $3"
    ( fetch -o "$TMP/$4" "$3" && pkg_install_file "$TMP/$4" ) || { warn "$1: failed"; FAILED+=("$1"); }
}

if [[ $PKG_MANAGER == apt ]]; then
    # MEGA's installed package also adds its own apt repo for updates.
    install_url megasync megasync \
        "https://mega.nz/linux/repo/xUbuntu_${VERSION_ID}/amd64/megasync-xUbuntu_${VERSION_ID}_amd64.deb" megasync.deb
    install_url tabby tabby-terminal \
        "https://github.com/Eugeny/tabby/releases/download/v${TABBY_VERSION}/tabby-${TABBY_VERSION}-linux-x64.deb" tabby.deb
else
    install_url megasync megasync \
        "https://mega.nz/linux/repo/Fedora_${VERSION_ID}/x86_64/megasync-Fedora_${VERSION_ID}.x86_64.rpm" megasync.rpm
    install_url tabby tabby-terminal \
        "https://github.com/Eugeny/tabby/releases/download/v${TABBY_VERSION}/tabby-${TABBY_VERSION}-linux-x64.rpm" tabby.rpm
fi

# Passwords live in KeePassXC, not the system keyring. Chromium/Electron apps ask to create a
# keyring on first run, so a per-user copy of their launcher adds --password-store=basic.
# no_keyring_launcher <desktop-file-name> <exec-path-as-written-in-the-system-launcher>
no_keyring_launcher() {
    local src="/usr/share/applications/$1"
    [[ -e $src ]] || return 0
    mkdir -p "$HOME/.local/share/applications"
    sed "s#^\(Exec=$2\)#\1 --password-store=basic#" "$src" > "$HOME/.local/share/applications/$1"
}
no_keyring_launcher brave-browser.desktop /usr/bin/brave-browser-stable

# Netflix: there is no Linux app, so a launcher opens it as a standalone Brave app window
# (own taskbar entry, no tabs). Brave ships the Widevine DRM that Netflix needs.
if [[ -e /usr/share/applications/brave-browser.desktop ]]; then
    mkdir -p "$HOME/.local/share/applications"
    cat > "$HOME/.local/share/applications/netflix.desktop" <<'EOF_NETFLIX'
[Desktop Entry]
Type=Application
Name=Netflix
Comment=Netflix in a Brave app window
Exec=/usr/bin/brave-browser-stable --password-store=basic --app=https://www.netflix.com/
Icon=video-television
Terminal=false
Categories=AudioVideo;Video;
StartupWMClass=brave-www.netflix.com__-Default
EOF_NETFLIX
fi

# Make Brave the default browser (Fedora ships Firefox as default).
if have xdg-settings && [[ -e /usr/share/applications/brave-browser.desktop ]] \
    && [[ "$(xdg-settings get default-web-browser 2>/dev/null)" != brave-browser.desktop ]]; then
    log "Setting Brave as default browser"
    xdg-settings set default-web-browser brave-browser.desktop || warn "could not set default browser"
fi

# Orca (stablyai/orca): installs whatever the latest GitHub release is. It updates itself
# afterwards, so no version is pinned here. Release assets are named with the version.
orca_latest_tag() { # prints e.g. v1.4.287
    fetch -o /dev/null -w '%{url_effective}' -L https://github.com/stablyai/orca/releases/latest | sed 's#.*/##'
}
if is_installed orca-ide; then
    log "orca: already installed"
else
    log "orca: resolving latest release"
    if ORCA_TAG="$(orca_latest_tag)" && [[ $ORCA_TAG == v* ]]; then
        ORCA_BASE="https://github.com/stablyai/orca/releases/download/$ORCA_TAG"
        if [[ $PKG_MANAGER == apt ]]; then
            ORCA_FILE="orca-ide_${ORCA_TAG#v}_amd64.deb"
        else
            ORCA_FILE="orca-ide-${ORCA_TAG#v}.x86_64.rpm"
        fi
        install_url orca orca-ide "$ORCA_BASE/$ORCA_FILE" "$ORCA_FILE"
    else
        warn "orca: could not find the latest release"; FAILED+=(orca)
    fi
fi

no_keyring_launcher orca-ide.desktop /opt/Orca/orca-ide

# Enable services (skipped in containers, where systemd is not running).
if [[ -d /run/systemd/system ]]; then
    for svc in docker tailscaled; do
        if systemctl list-unit-files "$svc.service" >/dev/null 2>&1 \
            && ! systemctl is-enabled --quiet "$svc"; then
            log "Enabling $svc"
            sudo systemctl enable --now "$svc" || warn "could not enable $svc"
        fi
    done
fi

if (( ${#FAILED[@]} )); then
    die "Failed: ${FAILED[*]} (the rest were installed; fix and re-run)"
fi
log "Vendor apps done. For Docker without sudo: sudo usermod -aG docker \$USER (then re-login)."
