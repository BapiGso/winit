#!/usr/bin/env bash
# Copy local-only secrets and runtime settings to a user-supplied private directory.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <private-backup-dir>" >&2
  exit 2
fi

DEST="$1"
umask 077
mkdir -p "$DEST"
chmod 700 "$DEST"

copy_one() {
  local src="$1"
  local rel="$2"

  if [[ ! -e "$src" ]]; then
    echo "skip (missing): $src"
    return
  fi

  mkdir -p "$(dirname "$DEST/$rel")"
  if [[ -d "$src" ]]; then
    ditto "$src" "$DEST/$rel"
  else
    cp -p "$src" "$DEST/$rel"
  fi
  chmod -R go-rwx "$DEST/$rel"
  echo "copied: $src -> $DEST/$rel"
}

copy_one /usr/local/etc/xray/claude-config.json xray/claude-config.json
copy_one "$HOME/Library/Application Support/masir" masir
copy_one "$HOME/Library/Application Support/giligili" giligili
copy_one "$HOME/.config/magpie" magpie
copy_one "$HOME/.config/gh/hosts.yml" gh/hosts.yml
copy_one "$HOME/.codex/config.toml" codex/config.toml
copy_one "$HOME/.codex/skills/anysearch/.env" codex/anysearch.env
copy_one "$HOME/.claude.json" claude/claude.json
copy_one "$HOME/.ssh" ssh

cat <<EOF

Backup written to: $DEST

This directory contains plaintext credentials. Keep it on an encrypted disk or
password manager, and delete it after restoring the new system.
Claude Code credentials and browser logins live in Keychain / browser profiles;
sign in again after reinstall instead of copying those stores.
EOF
