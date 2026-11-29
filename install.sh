#!/usr/bin/env bash
# ==============================================================================
# QueryDock One-Line Installer (macOS and Linux)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/querydock-dev/querydock-releases/main/install.sh | bash
#
# macOS: installs QueryDock.app into /Applications from the universal DMG.
# Linux: picks the package that fits the system, so nobody has to choose:
#   apt (Ubuntu, Debian, Mint, Pop!_OS...)        -> .deb
#   dnf / yum / zypper (Fedora, RHEL, openSUSE...) -> .rpm
#   anything else (Arch, immutable distros...)     -> AppImage in ~/.local/bin
# Force a format with QUERYDOCK_FORMAT=deb|rpm|appimage, e.g.
#   curl -fsSL .../install.sh | QUERYDOCK_FORMAT=appimage bash
# ==============================================================================

set -e

REPO="querydock-dev/querydock-releases"
APP_NAME="QueryDock"
# Counted downloads: the QueryDock server logs each one and redirects to the
# latest installer on GitHub. If it is unreachable, the GitHub lookup is used.
COUNTED_BASE="https://api.querydock.dev/download"

BOLD="\033[1m"
GREEN="\033[32m"
YELLOW="\033[33m"
CYAN="\033[36m"
RED="\033[31m"
RESET="\033[0m"

die() {
  echo -e "${RED}Error: $*${RESET}" >&2
  exit 1
}

TMP_DIR=$(mktemp -d)
cleanup() {
  if [[ -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

# ---------------------------------------------------------------- release info

RELEASE_JSON=""
release_json() {
  if [[ -z "$RELEASE_JSON" ]]; then
    RELEASE_JSON=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" 2>/dev/null || true)
  fi
  printf '%s' "$RELEASE_JSON"
}

# Latest tag from the github.com/<repo>/releases/latest redirect, which the
# API rate limit does not cover.
latest_tag() {
  local latest_url tag
  latest_url=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest" 2>/dev/null || true)
  tag="${latest_url##*/tag/}"
  if [[ -z "$latest_url" || "$tag" == "$latest_url" ]]; then
    return 1
  fi
  printf '%s' "$tag"
}

# direct_url <asset regex> <file name pattern with VERSION>
# Finds the asset in the latest release; if the API is rate limited, builds
# the URL from the latest tag and the release workflow's file names.
direct_url() {
  local pattern="$1" name="$2" url tag version
  url=$(release_json | grep -oE "https://[^\"]*${pattern}" | head -n 1 || true)
  if [[ -n "$url" ]]; then
    printf '%s' "$url"
    return 0
  fi
  tag=$(latest_tag) || return 1
  version="${tag#v}"
  printf '%s' "https://github.com/${REPO}/releases/download/${tag}/${name//VERSION/$version}"
}

# download <counted platform> <output> <check command> <asset regex> <file name>
# The counted URL falls back to the releases web page when GitHub's API is
# down, and curl would save that HTML as the installer. Keep the file only if
# <check command> accepts it; a stalled transfer (<1 KB/s for 30s) also falls
# through to the direct GitHub download.
download() {
  local platform="$1" out="$2" check="$3" pattern="$4" name="$5" url
  if curl -fL --progress-bar --connect-timeout 10 --speed-limit 1024 --speed-time 30 \
      "${COUNTED_BASE}/${platform}?src=script" -o "$out" && "$check" "$out"; then
    return 0
  fi
  url=$(direct_url "$pattern" "$name") || die "Could not find a QueryDock release at github.com/${REPO}."
  echo -e "Retrying from:"
  echo -e "  ${YELLOW}${url}${RESET}"
  curl -fL --progress-bar "$url" -o "$out" && "$check" "$out" || die "Failed to download from ${url}."
}

# File checks by magic bytes (no extra tools needed).
magic() { head -c "$2" "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n'; }
is_dmg() { hdiutil imageinfo "$1" >/dev/null 2>&1; }
is_deb() { [[ "$(magic "$1" 8)" == "213c617263683e0a" ]]; }   # "!<arch>\n"
is_rpm() { [[ "$(magic "$1" 4)" == "edabeedb" ]]; }
is_elf() { [[ "$(magic "$1" 4)" == "7f454c46" ]]; }

# Under `curl | bash` stdin is the script itself, so questions are read from
# the terminal; without one, the default answer is used.
ask_yes() {
  local reply=""
  if { exec 3</dev/tty; } 2>/dev/null; then
    read -u 3 -p "$1 [Y/n] " -n 1 -r reply || reply=""
    exec 3<&-
    echo ""
  fi
  [[ -z "$reply" || "$reply" =~ ^[Yy]$ ]]
}

# ----------------------------------------------------------------------- macOS

install_macos() {
  local install_dir="/Applications"
  local target_app="$install_dir/$APP_NAME.app"
  local dmg_path="$TMP_DIR/QueryDock.dmg"

  echo -e "Downloading QueryDock for macOS (universal)..."
  download mac "$dmg_path" is_dmg '_universal\.dmg' 'QueryDock_VERSION_universal.dmg'

  echo -e "Mounting disk image..."
  local mount_point
  mount_point=$(hdiutil attach -nobrowse -noautoopen "$dmg_path" | grep -o '/Volumes/.*' | head -n 1)
  [[ -n "$mount_point" && -d "$mount_point" ]] || die "Failed to mount disk image."

  local source_app
  source_app=$(find "$mount_point" -maxdepth 2 -name "${APP_NAME}.app" | head -n 1)
  if [[ -z "$source_app" || ! -d "$source_app" ]]; then
    hdiutil detach "$mount_point" -quiet || true
    die "Could not find ${APP_NAME}.app inside the DMG."
  fi

  # Use sudo only when /Applications (or the existing app) isn't writable
  local sudo=""
  if [[ ! -w "$install_dir" ]] || { [[ -e "$target_app" ]] && [[ ! -w "$target_app" ]]; }; then
    echo -e "${YELLOW}Administrator access is needed to write to ${install_dir}.${RESET}"
    sudo="sudo"
  fi

  echo -e "Installing into ${BOLD}${target_app}${RESET}..."
  if [[ -d "$target_app" ]]; then
    echo -e "Replacing existing ${APP_NAME}.app..."
    $sudo rm -rf "$target_app"
  fi
  $sudo cp -R "$source_app" "$target_app"

  echo -e "Unmounting disk image..."
  hdiutil detach "$mount_point" -quiet || true

  # Strip quarantine attribute to guarantee smooth launching
  echo -e "Clearing Gatekeeper quarantine attribute..."
  $sudo xattr -cr "$target_app" 2>/dev/null || true

  echo ""
  echo -e "${GREEN}${BOLD}✨ QueryDock installed successfully!${RESET}"
  echo -e "You can find it in your ${BOLD}/Applications${RESET} folder or Spotlight."
  echo ""

  if ask_yes "Would you like to open QueryDock now?"; then
    open -a "$target_app"
  fi
}

# ----------------------------------------------------------------------- Linux

SUDO=""
need_root() {
  if [[ "$(id -u)" -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || die "Installing a system package needs root, and sudo is not available. Run as root, or use QUERYDOCK_FORMAT=appimage."
    echo -e "${YELLOW}Administrator access is needed to install the package.${RESET}"
    SUDO="sudo"
  fi
}

# Picks deb, rpm or appimage from the package manager that is actually present.
# /etc/os-release is only used for the message; the package manager decides.
detect_linux_format() {
  # Immutable distros (Fedora Silverblue/Kinoite, etc.) have dnf/rpm tools but
  # can't install packages the normal way; the AppImage works there.
  if command -v rpm-ostree >/dev/null 2>&1 && [[ -e /run/ostree-booted ]]; then
    echo appimage
  elif command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; then
    echo deb
  elif command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1 || command -v zypper >/dev/null 2>&1; then
    echo rpm
  else
    echo appimage
  fi
}

install_deb() {
  local pkg="$TMP_DIR/querydock.deb"
  echo -e "Downloading QueryDock ${BOLD}.deb${RESET} package..."
  download linux-deb "$pkg" is_deb '_amd64\.deb' 'QueryDock_VERSION_amd64.deb'
  need_root
  echo -e "Installing with apt (this also installs any missing libraries)..."
  # apt runs as the _apt user, which can't read files in our private temp dir.
  chmod 755 "$TMP_DIR"
  chmod 644 "$pkg"
  # If the package lists are stale the dependencies look missing: refresh once and retry.
  if ! $SUDO apt-get install -y "$pkg"; then
    echo -e "${YELLOW}Refreshing package lists and trying again...${RESET}"
    $SUDO apt-get update
    $SUDO apt-get install -y "$pkg"
  fi
}

install_rpm() {
  local pkg="$TMP_DIR/querydock.rpm"
  echo -e "Downloading QueryDock ${BOLD}.rpm${RESET} package..."
  download linux-rpm "$pkg" is_rpm '\.x86_64\.rpm' 'QueryDock-VERSION-1.x86_64.rpm'
  need_root
  if command -v dnf >/dev/null 2>&1; then
    echo -e "Installing with dnf..."
    $SUDO dnf install -y "$pkg"
  elif command -v zypper >/dev/null 2>&1; then
    echo -e "Installing with zypper..."
    # The package is not GPG-signed; the download is checked against GitHub's release over HTTPS.
    $SUDO zypper --non-interactive install --allow-unsigned-rpm "$pkg"
  else
    echo -e "Installing with yum..."
    $SUDO yum install -y "$pkg"
  fi
}

install_appimage() {
  local bin_dir="$HOME/.local/bin"
  local target="$bin_dir/querydock"
  echo -e "Downloading QueryDock ${BOLD}AppImage${RESET}..."
  download linux-appimage "$TMP_DIR/QueryDock.AppImage" is_elf '_amd64\.AppImage' 'QueryDock_VERSION_amd64.AppImage'

  mkdir -p "$bin_dir"
  mv -f "$TMP_DIR/QueryDock.AppImage" "$target"
  chmod 755 "$target"

  # Menu entry and icon so it shows up in the app launcher like a normal app.
  # --appimage-extract works without FUSE; the icon is optional.
  local data_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
  local apps_dir="$data_dir/applications"
  local icon_dir="$data_dir/icons/hicolor/256x256/apps"
  mkdir -p "$apps_dir" "$icon_dir"
  (cd "$TMP_DIR" && "$target" --appimage-extract '*.png' >/dev/null 2>&1) || true
  local icon
  icon=$(find "$TMP_DIR/squashfs-root" -maxdepth 1 -type f -name '*.png' 2>/dev/null | head -n 1)
  [[ -n "$icon" ]] && cp -fL "$icon" "$icon_dir/querydock.png" 2>/dev/null || true
  cat > "$apps_dir/querydock.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=QueryDock
Comment=Database client for PostgreSQL, MySQL, SQLite and MongoDB
Exec=${target} %U
Icon=querydock
Terminal=false
Categories=Development;Database;
DESKTOP
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$apps_dir" >/dev/null 2>&1 || true

  echo -e "Installed to ${BOLD}${target}${RESET}"
  case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) echo -e "${YELLOW}Note: ${bin_dir} is not on your PATH. Start it with ${target}, or from your app menu.${RESET}" ;;
  esac
  # AppImages need FUSE 2 to run directly.
  local ldconfig
  ldconfig=$(command -v ldconfig || echo /sbin/ldconfig)
  if ! "$ldconfig" -p 2>/dev/null | grep -q 'libfuse\.so\.2'; then
    echo -e "${YELLOW}Note: AppImages need FUSE 2 (libfuse2). If QueryDock doesn't start, install it with your package manager,${RESET}"
    echo -e "${YELLOW}or run: ${target} --appimage-extract-and-run${RESET}"
  fi
}

install_linux() {
  local arch distro format
  arch="$(uname -m)"
  if [[ "$arch" != "x86_64" && "$arch" != "amd64" ]]; then
    die "QueryDock for Linux is currently built for 64-bit Intel/AMD (x86_64) only; this machine is ${arch}."
  fi

  distro="Linux"
  if [[ -r /etc/os-release ]]; then
    distro=$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-${NAME:-Linux}}")
  fi

  format="${QUERYDOCK_FORMAT:-$(detect_linux_format)}"
  format=$(printf '%s' "$format" | tr '[:upper:]' '[:lower:]')
  case "$format" in
    deb) label=".deb package (apt)" ;;
    rpm) label=".rpm package" ;;
    appimage) label="AppImage" ;;
    *) die "QUERYDOCK_FORMAT must be deb, rpm or appimage (got '${format}')." ;;
  esac
  echo -e "Detected: ${BOLD}${distro}${RESET} (${arch})"
  echo -e "Installing the ${BOLD}${label}${RESET}${QUERYDOCK_FORMAT:+ (set by QUERYDOCK_FORMAT)}."
  echo ""

  "install_${format}"

  echo ""
  echo -e "${GREEN}${BOLD}✨ QueryDock installed successfully!${RESET}"
  echo -e "Open it from your app menu, or run ${BOLD}querydock${RESET} in a terminal."
  echo ""
}

# ------------------------------------------------------------------------ main

case "$(uname)" in
  Darwin)
    echo -e "${CYAN}${BOLD}QueryDock Installer for macOS${RESET}"
    echo "=================================================="
    echo -e "Detected Architecture: ${BOLD}$(uname -m)${RESET}"
    install_macos
    ;;
  Linux)
    echo -e "${CYAN}${BOLD}QueryDock Installer for Linux${RESET}"
    echo "=================================================="
    install_linux
    ;;
  *)
    die "This installer supports macOS and Linux. On Windows, download the installer from https://querydock.dev/#download"
    ;;
esac
