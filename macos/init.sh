#!/usr/bin/env bash
# Rebuild the macOS environment from this repo.
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORCE="${FORCE:-0}"

usage() {
  cat <<'EOF'
Usage: ./macos/init.sh [options]

Options:
  --skip-brew       Skip Homebrew bundle install
  --skip-dotfiles   Skip ~/.zprofile, ~/.zshrc, ~/.curlrc, ~/.gitconfig
  --skip-apps       Skip GiliGili, Masir and AnySearch installs
  --skip-system     Skip timezone/locale/browser apply
  --skip-claude     Skip Claude Xray/PF/hosts/launcher setup
  --force           Overwrite an existing system tweak snapshot
  -h, --help        Show this help
EOF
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
    install -m 644 "$src" "$dst"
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
# GiliGili
# ============================================================
install_giligili() {
  (
    VERSION="${GILIGILI_VERSION:-0.1.21}"
    VERSION="${VERSION#v}"

    case "$(uname -m)" in
      arm64) ARCH="arm64" ;;
      x86_64) ARCH="x64" ;;
      *)
        echo "unsupported architecture: $(uname -m)" >&2
        exit 1
        ;;
    esac

    APP_NAME="GiliGili.app"
    DEST="/Applications/$APP_NAME"

    if [[ -d "$DEST" && "$FORCE" != "1" ]]; then
      CURRENT="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
        "$DEST/Contents/Info.plist" 2>/dev/null || true)"
      if [[ "$CURRENT" == "$VERSION" ]]; then
        echo "GiliGili $VERSION already installed"
        exit 0
      fi
    fi

    DMG_NAME="giligili-macos-${ARCH}.dmg"
    URL="https://github.com/mengdehong/GiliGili/releases/download/v${VERSION}/${DMG_NAME}"
    TMP="$(mktemp -d /private/tmp/giligili-install.XXXXXX)"
    MOUNT="$TMP/mnt"
    DMG="$TMP/$DMG_NAME"
    MOUNTED=0

    cleanup() {
      if [[ $MOUNTED -eq 1 ]]; then
        hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
      fi
      rm -rf "$TMP"
    }
    trap cleanup EXIT

    echo "downloading GiliGili $VERSION ($ARCH)"
    curl -fL --retry 3 --retry-delay 2 -o "$DMG" "$URL"
    mkdir -p "$MOUNT"
    hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" >/dev/null
    MOUNTED=1

    APP_SRC="$(find "$MOUNT" -maxdepth 1 -type d -name '*.app' -print -quit)"
    if [[ -z "$APP_SRC" ]]; then
      echo "GiliGili.app not found in DMG" >&2
      exit 1
    fi

    if [[ -w /Applications ]]; then
      rm -rf "$DEST"
      ditto "$APP_SRC" "$DEST"
      xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
    else
      echo "installing to /Applications (admin password required)"
      sudo rm -rf "$DEST"
      sudo ditto "$APP_SRC" "$DEST"
      sudo xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
    fi

    echo "installed $DEST (GiliGili $VERSION)"
  )
}

# ============================================================
# Masir
# ============================================================
install_masir() {
  (
    VERSION="${MASIR_VERSION:-0.1.14}"
    VERSION="${VERSION#v}"

    case "$(uname -m)" in
      arm64) ARCH="arm64" ;;
      x86_64) ARCH="amd64" ;;
      *)
        echo "unsupported architecture: $(uname -m)" >&2
        exit 1
        ;;
    esac

    APP_NAME="Masir.app"
    DEST="/Applications/$APP_NAME"

    if [[ -d "$DEST" && "$FORCE" != "1" ]]; then
      CURRENT="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
        "$DEST/Contents/Info.plist" 2>/dev/null || true)"
      if [[ "$CURRENT" == "$VERSION" ]]; then
        echo "Masir $VERSION already installed"
        exit 0
      fi
    fi

    DMG_NAME="masir-desktop-darwin-${VERSION}-${ARCH}.dmg"
    BASE_URL="https://github.com/Gozargah/Masir/releases/download/v${VERSION}"
    TMP="$(mktemp -d /private/tmp/masir-install.XXXXXX)"
    MOUNT="$TMP/mnt"
    DMG="$TMP/$DMG_NAME"
    CHECKSUMS="$TMP/checksums-desktop.txt"
    MOUNTED=0

    cleanup() {
      if [[ $MOUNTED -eq 1 ]]; then
        hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
      fi
      rm -rf "$TMP"
    }
    trap cleanup EXIT

    echo "downloading Masir $VERSION ($ARCH)"
    curl -fL --retry 3 --retry-delay 2 -o "$CHECKSUMS" "$BASE_URL/checksums-desktop.txt"
    curl -fL --retry 3 --retry-delay 2 -o "$DMG" "$BASE_URL/$DMG_NAME"

    EXPECTED="$(awk -v f="$DMG_NAME" '
      {
        name = $2
        sub(/^\*/, "", name)
        if (name == f) { print $1; exit }
        if ($1 == f) { print $2; exit }
      }
    ' "$CHECKSUMS")"
    ACTUAL="$(shasum -a 256 "$DMG" | awk '{print $1}')"

    if [[ -z "$EXPECTED" || "$ACTUAL" != "$EXPECTED" ]]; then
      echo "checksum verification failed for $DMG_NAME" >&2
      exit 1
    fi

    mkdir -p "$MOUNT"
    hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT" >/dev/null
    MOUNTED=1

    APP_SRC="$(find "$MOUNT" -maxdepth 1 -type d -name '*.app' -print -quit)"
    if [[ -z "$APP_SRC" ]]; then
      echo "Masir.app not found in DMG" >&2
      exit 1
    fi

    if [[ -w /Applications ]]; then
      rm -rf "$DEST"
      ditto "$APP_SRC" "$DEST"
      xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
    else
      echo "installing to /Applications (admin password required)"
      sudo rm -rf "$DEST"
      sudo ditto "$APP_SRC" "$DEST"
      sudo xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
    fi

    mkdir -p "$HOME/.local/bin"
    ln -sfn "$DEST/Contents/Resources/bin/masir" "$HOME/.local/bin/masir"

    cat <<EOF
installed $DEST (Masir $VERSION)
Open Masir once, import/login your subscription, and allow its privileged helper.
The app creates /Library/LaunchDaemons/com.masir.masird.plist.
EOF
  )
}

# ============================================================
# AnySearch
# ============================================================
install_anysearch() {
  (
    VERSION="${ANYSEARCH_VERSION:-4.0.0}"
    VERSION="${VERSION#v}"
    SKILL_DIR="$HOME/.codex/skills/anysearch"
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
SKIP_BREW=0
SKIP_DOTFILES=0
SKIP_APPS=0
SKIP_SYSTEM=0
SKIP_CLAUDE=0
FORCE_SYSTEM=0

for arg in "$@"; do
  case "$arg" in
    --skip-brew) SKIP_BREW=1 ;;
    --skip-dotfiles) SKIP_DOTFILES=1 ;;
    --skip-apps) SKIP_APPS=1 ;;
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
  if ! command -v brew >/dev/null 2>&1; then
    cat >&2 <<'EOF'
Homebrew is not installed. Install it first:
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
Then re-run ./macos/init.sh
EOF
    exit 1
  fi
  echo "==> installing Homebrew packages"
  brew bundle --file "$MACOS_DIR/Brewfile"
fi

if [[ $SKIP_DOTFILES -eq 0 ]]; then
  echo "==> installing shell and git dotfiles"
  install_dotfiles
fi

if [[ $SKIP_APPS -eq 0 ]]; then
  echo "==> installing manual apps and Codex skills"
  install_giligili
  install_masir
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
  CONFIG_FILE="${CLAUDE_CONFIG_FILE:-$MACOS_DIR/claude/claude-config.json}"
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
