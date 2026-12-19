#!/usr/bin/env bash
# Rebuild the macOS environment from this repo.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./macos/bootstrap.sh [options]

Options:
  --skip-brew       Skip Homebrew bundle install
  --skip-dotfiles   Skip ~/.zprofile, ~/.zshrc, ~/.curlrc, ~/.gitconfig
  --skip-apps       Skip GiliGili, Masir and AnySearch installs
  --skip-system     Skip fuck-claude timezone/locale/browser apply
  --skip-claude     Skip Claude Xray/PF/hosts/browser-bridge setup
  -h, --help        Show this help
EOF
}

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$MACOS_DIR/.." && pwd)"
FUCK_CLAUDE_DIR="$REPO_ROOT/fuck-claude"

SKIP_BREW=0
SKIP_DOTFILES=0
SKIP_APPS=0
SKIP_SYSTEM=0
SKIP_CLAUDE=0

for arg in "$@"; do
  case "$arg" in
    --skip-brew) SKIP_BREW=1 ;;
    --skip-dotfiles) SKIP_DOTFILES=1 ;;
    --skip-apps) SKIP_APPS=1 ;;
    --skip-system) SKIP_SYSTEM=1 ;;
    --skip-claude) SKIP_CLAUDE=1 ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "unknown argument: $arg" >&2
      exit 2
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "macos/bootstrap.sh: macOS only" >&2
  exit 1
fi

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
  echo "Run as your normal user, not with sudo; individual steps request sudo when needed." >&2
  exit 1
fi

if ! command -v brew >/dev/null 2>&1 && [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

if [[ $SKIP_BREW -eq 0 ]]; then
  if ! command -v brew >/dev/null 2>&1; then
    cat >&2 <<'EOF'
Homebrew is not installed. Install it first:
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
Then re-run ./macos/bootstrap.sh
EOF
    exit 1
  fi
  echo "==> installing Homebrew packages"
  brew bundle --file "$MACOS_DIR/Brewfile"
fi

if [[ $SKIP_DOTFILES -eq 0 ]]; then
  echo "==> installing shell and git dotfiles"
  "$MACOS_DIR/install-dotfiles.sh"
fi

if [[ $SKIP_APPS -eq 0 ]]; then
  echo "==> installing manual apps and Codex skills"
  "$MACOS_DIR/apps/install-giligili.sh"
  "$MACOS_DIR/apps/install-masir.sh"
  "$MACOS_DIR/apps/install-anysearch.sh"
fi

if [[ $SKIP_SYSTEM -eq 0 ]]; then
  echo "==> applying timezone, locale, browser and curl policy"
  if [[ -f "$HOME/.fuck-claude/state.json" ]]; then
    echo "existing fuck-claude snapshot found; skipping system apply (restore first to re-run)"
  else
    "$FUCK_CLAUDE_DIR/bin/apply-macos.sh"
  fi
fi

if [[ $SKIP_CLAUDE -eq 0 ]]; then
  CONFIG_FILE="${CLAUDE_CONFIG_FILE:-$FUCK_CLAUDE_DIR/claude/claude-config.json}"
  if [[ -f "$CONFIG_FILE" ]]; then
    echo "==> applying Claude proxy and permission isolation"
    sudo "$FUCK_CLAUDE_DIR/bin/claude-apply-macos.sh"
  else
    cat >&2 <<EOF
Skipping Claude proxy: missing $CONFIG_FILE
Copy claude-config.example.json to that path, fill in the Xray credentials, then run:
  sudo $FUCK_CLAUDE_DIR/bin/claude-apply-macos.sh
EOF
  fi
fi

cat <<'EOF'

Bootstrap finished. Manual steps:
  1. gh auth login && gh auth setup-git
  2. Open Masir, import subscription/login, and allow its privileged helper
  3. Open Magpie and reconnect Codex (recreates ~/.codex/config.toml)
  4. Open Chrome and sign in/sync
  5. Run claude and complete browser login
  6. Log out/in if macOS UI language has not refreshed
EOF
