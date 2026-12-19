#!/usr/bin/env bash
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES="$MACOS_DIR/dotfiles"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP="$HOME/.winit-backups/$STAMP/dotfiles"

install_one() {
  local src="$DOTFILES/$1"
  local dst="$HOME/$2"

  if [[ ! -f "$src" ]]; then
    echo "missing dotfile: $src" >&2
    exit 1
  fi

  if [[ -e "$dst" || -L "$dst" ]]; then
    mkdir -p "$BACKUP"
    cp -p "$dst" "$BACKUP/$2"
  fi

  install -m 644 "$src" "$dst"
  echo "installed $dst"
}

mkdir -p "$HOME/.local/bin"
install_one zprofile .zprofile
install_one zshrc .zshrc
install_one curlrc .curlrc
install_one gitconfig .gitconfig

if [[ -d "$BACKUP" ]]; then
  echo "previous dotfiles backed up to $BACKUP"
fi
