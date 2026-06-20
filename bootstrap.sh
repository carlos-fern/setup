#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$ROOT_DIR/packages"
APT_LIST="$PACKAGES_DIR/apt.txt"
DEB_LIST="$PACKAGES_DIR/debs.txt"
REMOTE_LIST="$PACKAGES_DIR/remote.sh"
DEB_CACHE_DIR="${DEB_CACHE_DIR:-$ROOT_DIR/.cache/debs}"
RUN_REMOTE=0
DRY_RUN=0
SWAY_CONFIG_SOURCE="$ROOT_DIR/sway/config"
SWAY_CONFIG_TARGET="$HOME/.config/sway/config"
SWAYWSR_CONFIG_SOURCE="$ROOT_DIR/swaywsr/config.toml"
SWAYWSR_CONFIG_TARGET="$HOME/.config/swaywsr/config.toml"
WINDOWS_REPO_URL="https://github.com/RadioNoiseE/windows"
WINDOWS_SRC_DIR="${WINDOWS_SRC_DIR:-$ROOT_DIR/.cache/src/windows}"
WINDOWS_FOCUS_HELPER_SOURCE="$ROOT_DIR/scripts/windows-focus.sh"
WINDOWS_FOCUS_HELPER_TARGET="$HOME/.local/bin/windows-focus"
WINDOWS_FOCUS_NATIVE_HELPER_SOURCE="$ROOT_DIR/scripts/windows-focus-native.sh"
WINDOWS_FOCUS_NATIVE_HELPER_TARGET="$HOME/.local/bin/windows-focus-native"

usage() {
  cat <<'EOF'
Usage: bootstrap.sh [--dry-run] [--with-remote]

Options:
  --dry-run       Print what would be installed without changing the system.
  --with-remote   Run optional remote installers listed in packages/remote.sh.
  -h, --help      Show this help text.
EOF
}

log() {
  printf '%s\n' "$*" >&2
}

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ '
    printf '%q ' "$@"
    printf '\n'
    return 0
  fi

  "$@"
}

read_list() {
  local list_file="$1"
  if [[ ! -f "$list_file" ]]; then
    return 0
  fi

  grep -vE '^[[:space:]]*($|#)' "$list_file"
}

download_deb() {
  local package_name="$1"
  local package_url="$2"
  local package_path="$DEB_CACHE_DIR/$package_name"

  if [[ -f "$package_path" ]]; then
    if dpkg-deb --info "$package_path" >/dev/null 2>&1; then
      log "Using cached package: $package_name"
      printf '%s\n' "$package_path"
      return 0
    fi

    log "Removing invalid cached package: $package_name"
    run rm -f "$package_path"
  fi

  log "Downloading $package_name"
  run mkdir -p "$DEB_CACHE_DIR"
  run curl -fL --retry 3 --retry-delay 2 -o "$package_path" "$package_url"
  if ! dpkg-deb --info "$package_path" >/dev/null 2>&1; then
    log "Downloaded file is not a valid Debian archive: $package_name"
    run rm -f "$package_path"
    return 1
  fi
  printf '%s\n' "$package_path"
}

install_apt_packages() {
  mapfile -t apt_packages < <(read_list "$APT_LIST")

  if [[ "${#apt_packages[@]}" -eq 0 ]]; then
    log "No apt packages listed in $APT_LIST"
    return 0
  fi

  log "Installing apt packages"
  run sudo apt update
  run sudo apt install -y "${apt_packages[@]}"
}

install_debs() {
  mapfile -t deb_specs < <(read_list "$DEB_LIST")

  if [[ "${#deb_specs[@]}" -eq 0 ]]; then
    log "No .deb packages listed in $DEB_LIST"
    return 0
  fi

  log "Downloading and installing .deb packages"
  for spec in "${deb_specs[@]}"; do
    local package_name
    local package_url

    if [[ "$spec" == *"|"* ]]; then
      package_name="${spec%%|*}"
      package_url="${spec#*|}"
    else
      package_url="$spec"
      package_name="$(basename "${spec%%\?*}")"
    fi

    if [[ -z "$package_name" || -z "$package_url" ]]; then
      log "Skipping invalid deb spec: $spec"
      continue
    fi

    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '+ mkdir -p %q\n' "$DEB_CACHE_DIR"
      printf '+ curl -fL --retry 3 --retry-delay 2 -o %q %q\n' "$DEB_CACHE_DIR/$package_name" "$package_url"
      printf '+ sudo apt install -y %q\n' "$DEB_CACHE_DIR/$package_name"
      continue
    fi

    package_path="$(download_deb "$package_name" "$package_url")"
    run sudo apt install -y "$package_path"
  done
}

install_sway_config() {
  if [[ ! -f "$SWAY_CONFIG_SOURCE" ]]; then
    log "No sway config found at $SWAY_CONFIG_SOURCE"
    return 0
  fi

  log "Linking sway config"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ mkdir -p %q\n' "$HOME/.config/sway"
    printf '+ ln -sfn %q %q\n' "$SWAY_CONFIG_SOURCE" "$SWAY_CONFIG_TARGET"
    if [[ -n "${SWAYSOCK:-}" ]] && command -v swaymsg >/dev/null 2>&1; then
      printf '+ swaymsg reload\n'
    fi
    return 0
  fi

  run mkdir -p "$HOME/.config/sway"
  run ln -sfn "$SWAY_CONFIG_SOURCE" "$SWAY_CONFIG_TARGET"

  if [[ -n "${SWAYSOCK:-}" ]] && command -v swaymsg >/dev/null 2>&1; then
    log "Reloading sway"
    run swaymsg reload
  else
    log "Skipping sway reload; not running inside sway"
  fi
}

install_swaywsr() {
  log "Installing swaywsr"
  if ! command -v cargo >/dev/null 2>&1; then
    log "Skipping swaywsr install; cargo is not available"
    return 0
  fi

  run cargo install --locked --git https://github.com/pedroscaff/swaywsr swaywsr --root "$HOME/.local"
}

install_swaywsr_config() {
  if [[ ! -f "$SWAYWSR_CONFIG_SOURCE" ]]; then
    log "No swaywsr config found at $SWAYWSR_CONFIG_SOURCE"
    return 0
  fi

  log "Linking swaywsr config"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ mkdir -p %q\n' "$HOME/.config/swaywsr"
    printf '+ ln -sfn %q %q\n' "$SWAYWSR_CONFIG_SOURCE" "$SWAYWSR_CONFIG_TARGET"
    return 0
  fi

  run mkdir -p "$HOME/.config/swaywsr"
  run ln -sfn "$SWAYWSR_CONFIG_SOURCE" "$SWAYWSR_CONFIG_TARGET"
}

install_windows_tool() {
  log "Installing windows"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ mkdir -p %q\n' "$(dirname "$WINDOWS_SRC_DIR")"
    printf '+ if [ -d %q/.git ]; then git -C %q pull --ff-only; else rm -rf %q && git clone %q %q; fi\n' "$WINDOWS_SRC_DIR" "$WINDOWS_SRC_DIR" "$WINDOWS_SRC_DIR" "$WINDOWS_REPO_URL" "$WINDOWS_SRC_DIR"
    printf '+ make -C %q\n' "$WINDOWS_SRC_DIR"
    printf '+ install -Dm755 %q %q\n' "$WINDOWS_SRC_DIR/windows" "$HOME/.local/bin/windows"
    return 0
  fi

  if ! command -v git >/dev/null 2>&1; then
    log "Skipping windows install; git is not available"
    return 0
  fi

  if ! command -v make >/dev/null 2>&1; then
    log "Skipping windows install; make is not available"
    return 0
  fi

  run mkdir -p "$(dirname "$WINDOWS_SRC_DIR")"
  if [[ -d "$WINDOWS_SRC_DIR/.git" ]]; then
    run git -C "$WINDOWS_SRC_DIR" pull --ff-only
  else
    run rm -rf "$WINDOWS_SRC_DIR"
    run git clone "$WINDOWS_REPO_URL" "$WINDOWS_SRC_DIR"
  fi

  run make -C "$WINDOWS_SRC_DIR"
  run install -Dm755 "$WINDOWS_SRC_DIR/windows" "$HOME/.local/bin/windows"
}

install_windows_helper() {
  if [[ ! -f "$WINDOWS_FOCUS_HELPER_SOURCE" ]]; then
    log "No windows helper script found at $WINDOWS_FOCUS_HELPER_SOURCE"
    return 0
  fi

  if [[ ! -f "$WINDOWS_FOCUS_NATIVE_HELPER_SOURCE" ]]; then
    log "No windows native helper script found at $WINDOWS_FOCUS_NATIVE_HELPER_SOURCE"
    return 0
  fi

  log "Installing windows helper"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ install -Dm755 %q %q\n' "$WINDOWS_FOCUS_HELPER_SOURCE" "$WINDOWS_FOCUS_HELPER_TARGET"
    printf '+ install -Dm755 %q %q\n' "$WINDOWS_FOCUS_NATIVE_HELPER_SOURCE" "$WINDOWS_FOCUS_NATIVE_HELPER_TARGET"
    return 0
  fi

  run install -Dm755 "$WINDOWS_FOCUS_HELPER_SOURCE" "$WINDOWS_FOCUS_HELPER_TARGET"
  run install -Dm755 "$WINDOWS_FOCUS_NATIVE_HELPER_SOURCE" "$WINDOWS_FOCUS_NATIVE_HELPER_TARGET"
}

install_remote_packages() {
  if [[ "$RUN_REMOTE" -ne 1 ]]; then
    log "Skipping remote installers"
    return 0
  fi

  if [[ ! -f "$REMOTE_LIST" ]]; then
    log "No remote installer file found at $REMOTE_LIST"
    return 0
  fi

  log "Running remote installers"
  # shellcheck disable=SC1090
  source "$REMOTE_LIST"
}

main() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run)
        DRY_RUN=1
        ;;
      --with-remote)
        RUN_REMOTE=1
        ;;
      -h|--help)
        usage
        return 0
        ;;
      *)
        printf 'Unknown argument: %s\n' "$1" >&2
        usage >&2
        return 1
        ;;
    esac
    shift
  done

  install_apt_packages
  install_debs
  install_swaywsr
  install_swaywsr_config
  install_windows_tool
  install_windows_helper
  install_sway_config
  install_remote_packages
  log "Bootstrap complete"
}

main "$@"