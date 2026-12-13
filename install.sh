#!/bin/sh
# fastc installer for macOS and Linux.
#
#   curl -fsSL https://raw.githubusercontent.com/ahm0xc/fastc/main/install.sh | sh
#
# Environment variables:
#   FASTC_VERSION         version to install, e.g. 0.0.5 (default: latest release)
#   FASTC_INSTALL_DIR     directory to install into (default: /usr/local/bin if
#                         writable, otherwise ~/.local/bin)
#   FASTC_NO_MODIFY_PATH  set to 1 to never touch your shell profile

set -eu

REPO="ahm0xc/fastc"

if [ -t 1 ]; then
  BOLD="$(printf '\033[1m')" DIM="$(printf '\033[2m')" RED="$(printf '\033[31m')"
  GREEN="$(printf '\033[32m')" RESET="$(printf '\033[0m')"
else
  BOLD="" DIM="" RED="" GREEN="" RESET=""
fi

info() { printf '%s\n' "$*"; }
error() {
  printf '%s\n' "${RED}error${RESET}: $*" >&2
  exit 1
}
has() { command -v "$1" >/dev/null 2>&1; }

detect_target() {
  os="$(uname -s)"
  arch="$(uname -m)"

  case "$os" in
    Darwin) os="darwin" ;;
    Linux) os="linux" ;;
    MINGW* | MSYS* | CYGWIN*)
      error "Windows is not supported by this installer yet. Use: npm i -g @ahm0xc/fastc"
      ;;
    *) error "unsupported operating system: $os. Use: npm i -g @ahm0xc/fastc" ;;
  esac

  case "$arch" in
    x86_64 | amd64) arch="x64" ;;
    arm64 | aarch64) arch="arm64" ;;
    *) error "unsupported architecture: $arch. Use: npm i -g @ahm0xc/fastc" ;;
  esac

  # A shell running under Rosetta reports x86_64 on Apple silicon.
  if [ "$os" = "darwin" ] && [ "$arch" = "x64" ] &&
    [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = "1" ]; then
    arch="arm64"
  fi

  if [ "$os" = "darwin" ]; then
    major="$(sw_vers -productVersion 2>/dev/null | cut -d. -f1)"
    if [ -n "$major" ] && [ "$major" -lt 14 ]; then
      error "the fastc binary needs macOS 14 or later. Use: npm i -g @ahm0xc/fastc"
    fi
  fi

  TARGET="${os}-${arch}"
}

download() {
  # download <url> <destination>
  if has curl; then
    curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1"
  elif has wget; then
    wget -q -O "$2" "$1"
  else
    error "curl or wget is required"
  fi
}

verify_checksum() {
  # verify_checksum <directory> <archive name>
  expected="$(awk -v f="$2" '$2 == f { print $1 }' "$1/checksums.txt")"
  [ -n "$expected" ] || error "no checksum published for $2"

  if has sha256sum; then
    actual="$(sha256sum "$1/$2" | awk '{ print $1 }')"
  elif has shasum; then
    actual="$(shasum -a 256 "$1/$2" | awk '{ print $1 }')"
  else
    info "${DIM}sha256sum/shasum not found, skipping checksum verification${RESET}"
    return 0
  fi

  [ "$expected" = "$actual" ] ||
    error "checksum mismatch for $2 (expected $expected, got $actual)"
}

choose_install_dir() {
  if [ -n "${FASTC_INSTALL_DIR:-}" ]; then
    INSTALL_DIR="$FASTC_INSTALL_DIR"
  elif [ -d /usr/local/bin ] && [ -w /usr/local/bin ]; then
    INSTALL_DIR="/usr/local/bin"
  else
    INSTALL_DIR="$HOME/.local/bin"
  fi
  mkdir -p "$INSTALL_DIR" || error "cannot create $INSTALL_DIR"
  [ -w "$INSTALL_DIR" ] || error "$INSTALL_DIR is not writable (set FASTC_INSTALL_DIR to pick another directory)"
}

on_path() {
  case ":$PATH:" in
    *":$1:"*) return 0 ;;
    *) return 1 ;;
  esac
}

# Adds INSTALL_DIR to PATH in the user's shell profile when it isn't there yet.
ensure_on_path() {
  NEEDS_RESTART=""
  if on_path "$INSTALL_DIR"; then return 0; fi

  line="export PATH=\"$INSTALL_DIR:\$PATH\""
  case "$(basename "${SHELL:-sh}")" in
    zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
    bash)
      if [ "$(uname -s)" = "Darwin" ]; then profile="$HOME/.bash_profile"; else profile="$HOME/.bashrc"; fi
      ;;
    fish)
      profile="${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish"
      line="fish_add_path \"$INSTALL_DIR\""
      ;;
    *) profile="$HOME/.profile" ;;
  esac

  if [ "${FASTC_NO_MODIFY_PATH:-0}" = "1" ]; then
    info ""
    info "$INSTALL_DIR is not on your PATH. Add it with:"
    info "  ${BOLD}${line}${RESET}"
    NEEDS_RESTART="manual"
    return 0
  fi

  mkdir -p "$(dirname "$profile")"
  if ! grep -qsF "$INSTALL_DIR" "$profile"; then
    printf '\n# fastc\n%s\n' "$line" >>"$profile"
    info "${DIM}added $INSTALL_DIR to PATH in $profile${RESET}"
  fi
  NEEDS_RESTART="$profile"
}

main() {
  detect_target
  has tar || error "tar is required"

  version="${FASTC_VERSION:-latest}"
  version="${version#v}"
  if [ "$version" = "latest" ]; then
    base="https://github.com/${REPO}/releases/latest/download"
  else
    base="https://github.com/${REPO}/releases/download/v${version}"
  fi
  base="${FASTC_BASE_URL:-$base}"

  archive="fastc-${TARGET}.tar.gz"
  tmp="$(mktemp -d 2>/dev/null || mktemp -d -t fastc)"
  trap 'rm -rf "$tmp"' EXIT INT TERM

  info "Downloading fastc ${version} for ${TARGET}..."
  download "$base/$archive" "$tmp/$archive" ||
    error "could not download $base/$archive"
  download "$base/checksums.txt" "$tmp/checksums.txt" ||
    error "could not download $base/checksums.txt"
  verify_checksum "$tmp" "$archive"

  tar -xzf "$tmp/$archive" -C "$tmp"
  [ -f "$tmp/fastc" ] || error "archive did not contain the fastc executable"
  chmod +x "$tmp/fastc"

  choose_install_dir
  # Move into place atomically so a running fastc is never half-written.
  mv -f "$tmp/fastc" "$INSTALL_DIR/.fastc.tmp.$$"
  mv -f "$INSTALL_DIR/.fastc.tmp.$$" "$INSTALL_DIR/fastc"

  installed="$("$INSTALL_DIR/fastc" --version 2>/dev/null)" ||
    error "installed $INSTALL_DIR/fastc but it failed to run"

  info "${GREEN}Installed${RESET} ${installed} to ${BOLD}$INSTALL_DIR/fastc${RESET}"
  ensure_on_path

  other="$(command -v fastc 2>/dev/null || true)"
  if [ -n "$other" ] && [ "$other" != "$INSTALL_DIR/fastc" ]; then
    info ""
    info "Note: another fastc at $other comes first on your PATH."
  fi

  info ""
  case "$NEEDS_RESTART" in
    "") info "Run ${BOLD}fastc${RESET} to test your internet speed." ;;
    manual) info "Then run ${BOLD}fastc${RESET} to test your internet speed." ;;
    *) info "Restart your shell or run ${BOLD}. $NEEDS_RESTART${RESET}, then run ${BOLD}fastc${RESET}." ;;
  esac
}

# Wrapped in a function so a truncated download never runs half a script.
main "$@"
