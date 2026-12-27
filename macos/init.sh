#!/usr/bin/env bash
# Rebuild the macOS environment from this repo.
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ============================================================
# Homebrew 包列表（一眼看完，已安装的自动跳过）
# ============================================================
BREW_FORMULAE=(
  displayplacer           # 调整显示器分辨率和旋转
  gh                      # GitHub CLI
  go                      # Go 编译器
  python@3.15             # Python 3.15
  xray                    # Claude 专用代理内核
)

BREW_CASKS=(
  claude-code             # Claude Code CLI
  codex                   # OpenAI Codex CLI
  google-chrome           # Chrome 浏览器
  iina                    # 视频播放器
  magpie                  # Magpie 客户端
  winc                    # 编辑器
  local/winit/giligili    # Bilibili 桌面端（本地 tap）
  local/winit/masir       # Xray 桌面/CLI 客户端（本地 tap）
  local/winit/playcover   # iOS 应用侧载（本地 tap）
)

usage() {
  cat <<'EOF'
Usage: ./macos/init.sh [options]

Options:
  --skip-brew       Skip Homebrew formulae and casks
  --skip-dotfiles   Skip ~/.zprofile, ~/.zshrc, ~/.curlrc, ~/.gitconfig
  --skip-skills     Skip Codex skills (AnySearch)
  --skip-system     Skip timezone/locale/browser apply
  --skip-claude     Skip Claude Xray/PF/hosts/launcher setup
  --force           Overwrite an existing system tweak snapshot
  -h, --help        Show this help
EOF
}

# ============================================================
# Homebrew（同步本地 tap + 批量安装未安装的包）
# ============================================================
sync_local_tap() {
  local tap_casks
  tap_casks="$(brew --repository)/Library/Taps/local/homebrew-winit/Casks"
  mkdir -p "$tap_casks"
  cp -f "$MACOS_DIR/tap/Casks/"*.rb "$tap_casks/"
}

install_brew() {
  if ! command -v brew >/dev/null 2>&1; then
    cat >&2 <<'EOF'
Homebrew is not installed. Install it first:
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
Then re-run ./macos/init.sh
EOF
    exit 1
  fi

  sync_local_tap

  local pkg short
  local missing_formulae=()
  local missing_casks=()

  for pkg in "${BREW_FORMULAE[@]}"; do
    if ! brew list --formula "$pkg" >/dev/null 2>&1; then
      missing_formulae+=("$pkg")
    fi
  done

  for pkg in "${BREW_CASKS[@]}"; do
    short="${pkg##*/}"
    if ! brew list --cask "$short" >/dev/null 2>&1; then
      missing_casks+=("$pkg")
    fi
  done

  if (( ${#missing_formulae[@]} > 0 )); then
    echo "installing formulae: ${missing_formulae[*]}"
    HOMEBREW_NO_AUTO_UPDATE=1 brew install --yes "${missing_formulae[@]}"
  else
    echo "all Homebrew formulae already installed"
  fi

  if (( ${#missing_casks[@]} > 0 )); then
    echo "installing casks: ${missing_casks[*]}"
    HOMEBREW_NO_AUTO_UPDATE=1 brew install --cask --yes "${missing_casks[@]}"
  else
    echo "all Homebrew casks already installed"
  fi

  for app in /Applications/GiliGili.app /Applications/Masir.app /Applications/PlayCover.app; do
    if [[ -d "$app" ]]; then
      xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
    fi
  done

  if [[ -x /Applications/Masir.app/Contents/Resources/bin/masir ]]; then
    mkdir -p "$HOME/.local/bin"
    ln -sfn /Applications/Masir.app/Contents/Resources/bin/masir "$HOME/.local/bin/masir"
  fi
}

# ============================================================
# dotfiles
# ============================================================
install_dotfiles() {
  local dotfiles="$MACOS_DIR/dotfiles"
  local stamp backup
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  backup="$HOME/.winit-backups/$stamp/dotfiles"

  install_one() {
    local name="$1"
    local src="$dotfiles/$name"
    local dst="$HOME/.$name"

    if [[ ! -f "$src" ]]; then
      echo "missing dotfile: $src" >&2
      exit 1
    fi
    if [[ -e "$dst" || -L "$dst" ]]; then
      mkdir -p "$backup"
      cp -p "$dst" "$backup/.$name"
    fi

    if [[ "$name" == "gitconfig" ]]; then
      sed "s|__HOME__|$HOME|g" "$src" > "$dst"
      chmod 644 "$dst"
    else
      install -m 644 "$src" "$dst"
    fi
    echo "installed $dst"
  }

  mkdir -p "$HOME/.local/bin"
  install_one zprofile
  install_one zshrc
  install_one curlrc
  install_one gitconfig

  if [[ -d "$backup" ]]; then
    echo "previous dotfiles backed up to $backup"
  fi
}

# ============================================================
# AnySearch Codex Skill
# ============================================================
install_anysearch() {
  (
    VERSION="${ANYSEARCH_VERSION:-4.0.0}"
    VERSION="${VERSION#v}"
    SKILL_DIR="$HOME/.codex/skills/anysearch"

    if [[ -f "$SKILL_DIR/runtime.conf" && "${FORCE:-0}" != "1" ]]; then
      echo "AnySearch skill already installed, skipping"
      exit 0
    fi

    TMP="$(mktemp -d /tmp/anysearch-install.XXXXXX)"
    trap 'rm -rf "$TMP"' EXIT

    ZIP="$TMP/anysearch-skill.zip"
    URL="https://github.com/anysearch-ai/anysearch-skill/archive/refs/tags/v${VERSION}.zip"

    echo "downloading AnySearch skill $VERSION"
    curl -fL --retry 3 --retry-delay 2 -o "$ZIP" "$URL"
    unzip -q "$ZIP" -d "$TMP"

    SRC_DIR="$(find "$TMP" -maxdepth 1 -type d -name 'anysearch-skill-*' -print -quit)"
    if [[ -z "$SRC_DIR" ]]; then
      echo "AnySearch source directory not found" >&2
      exit 1
    fi

    (cd "$SRC_DIR" && shasum -a 256 -c SHA256SUMS.txt)

    OLD_ENV=""
    if [[ -f "$SKILL_DIR/.env" ]]; then
      OLD_ENV="$TMP/existing.env"
      cp -p "$SKILL_DIR/.env" "$OLD_ENV"
    fi

    mkdir -p "$(dirname "$SKILL_DIR")"
    rm -rf "$SKILL_DIR"
    cp -R "$SRC_DIR" "$SKILL_DIR"
    chmod +x "$SKILL_DIR/scripts/"*

    if [[ -n "$OLD_ENV" ]]; then
      install -m 600 "$OLD_ENV" "$SKILL_DIR/.env"
    fi

    if command -v jq >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
      RUNTIME="Bash"
      COMMAND="bash $SKILL_DIR/scripts/anysearch_cli.sh"
    elif command -v python3 >/dev/null 2>&1 &&
      python3 -c 'import requests' >/dev/null 2>&1; then
      RUNTIME="Python"
      COMMAND="python3 $SKILL_DIR/scripts/anysearch_cli.py"
    else
      RUNTIME="Bash"
      COMMAND="bash $SKILL_DIR/scripts/anysearch_cli.sh"
      echo "warning: jq/curl or Python requests missing; install jq or requests if AnySearch fails" >&2
    fi

    cat > "$SKILL_DIR/runtime.conf" <<EOF
# AnySearch runtime selection for Codex
Runtime: $RUNTIME
Command: $COMMAND
EOF

    if [[ "$RUNTIME" == "Bash" ]]; then
      bash "$SKILL_DIR/scripts/anysearch_cli.sh" doc >/dev/null
    else
      python3 "$SKILL_DIR/scripts/anysearch_cli.py" doc >/dev/null
    fi

    echo "installed AnySearch $VERSION to $SKILL_DIR"
  )
}

# ============================================================
# 主流程
# ============================================================
main() {
  local SKIP_BREW=0
  local SKIP_DOTFILES=0
  local SKIP_SKILLS=0
  local SKIP_SYSTEM=0
  local SKIP_CLAUDE=0
  local FORCE_SYSTEM=0

  for arg in "$@"; do
    case "$arg" in
      --skip-brew) SKIP_BREW=1 ;;
      --skip-dotfiles) SKIP_DOTFILES=1 ;;
      --skip-skills|--skip-apps) SKIP_SKILLS=1 ;;
      --skip-system) SKIP_SYSTEM=1 ;;
      --skip-claude) SKIP_CLAUDE=1 ;;
      --force) FORCE_SYSTEM=1 ;;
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
    echo "macos/init.sh: macOS only" >&2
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
    echo "==> installing Homebrew packages"
    install_brew
  fi

  if [[ $SKIP_DOTFILES -eq 0 ]]; then
    echo "==> installing shell and git dotfiles"
    install_dotfiles
  fi

  if [[ $SKIP_SKILLS -eq 0 ]]; then
    echo "==> installing Codex skills"
    install_anysearch
  fi

  if [[ $SKIP_SYSTEM -eq 0 ]]; then
    echo "==> applying timezone, locale, browser and curl policy"
    if [[ -f "$HOME/.fuck-claude/state.json" && $FORCE_SYSTEM -eq 0 ]]; then
      echo "existing system snapshot found; skipping apply (restore first or pass --force)"
    elif [[ $FORCE_SYSTEM -eq 1 ]]; then
      "$MACOS_DIR/apply.sh" --force
    else
      "$MACOS_DIR/apply.sh"
    fi
  fi

  if [[ $SKIP_CLAUDE -eq 0 ]]; then
    local CONFIG_FILE="${CLAUDE_CONFIG_FILE:-$MACOS_DIR/claude/claude-config.json}"
    if [[ -f "$CONFIG_FILE" ]]; then
      echo "==> applying Claude proxy and permission isolation"
      sudo "$MACOS_DIR/claude/apply.sh"
    else
      cat >&2 <<EOF
Skipping Claude proxy: missing $CONFIG_FILE
Copy claude-config.example.json to that path, fill in the Xray credentials, then run:
  sudo $MACOS_DIR/claude/apply.sh
EOF
    fi
  fi

  cat <<'EOF'

Init finished. Manual steps:
  1. gh auth login && gh auth setup-git
  2. Open Masir, import subscription/login, and allow its privileged helper
  3. Open Magpie and reconnect Codex (recreates ~/.codex/config.toml)
  4. Open Chrome and sign in/sync
  5. Run claude and complete browser login
  6. Log out/in if macOS UI language has not refreshed
  7. Run ./macos/check.sh to verify the installed environment
EOF
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
