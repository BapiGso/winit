#!/usr/bin/env bash
# Capture the local Claude Xray/PF/hosts configuration into the repo.
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "claude-capture-macos.sh: macOS only" >&2
  exit 1
fi

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
  echo "Run with administrator privileges: sudo $0" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/claude/files"
CONFIG_DEST="$ROOT/claude/claude-config.json"
OWNER="$(stat -f '%Su' "$ROOT")"
GROUP="$(stat -f '%Sg' "$ROOT")"

copy_file() {
  local src="$1"
  local dst="$2"
  local mode="$3"

  if [[ ! -f "$src" ]]; then
    echo "missing: $src" >&2
    exit 1
  fi

  mkdir -p "$(dirname "$dst")"
  install -m "$mode" -o "$OWNER" -g "$GROUP" "$src" "$dst"
}

copy_optional() {
  local src="$1"
  local dst="$2"
  local mode="$3"

  if [[ -f "$src" ]]; then
    copy_file "$src" "$dst" "$mode"
  else
    echo "skipped (missing): $src" >&2
  fi
}

copy_file /usr/local/etc/xray/claude-config.json \
  "$CONFIG_DEST" 600
copy_file /Library/LaunchDaemons/com.claude.xray.plist \
  "$DEST/Library/LaunchDaemons/com.claude.xray.plist" 644
copy_file /Library/LaunchDaemons/com.claude.pf.plist \
  "$DEST/Library/LaunchDaemons/com.claude.pf.plist" 644
copy_file /etc/pf.anchors/claude \
  "$DEST/etc/pf.anchors/claude" 644
copy_optional /Users/claude/.zshenv \
  "$DEST/Users/claude/.zshenv" 600
copy_file /Users/erhai/.claude/settings.json \
  "$DEST/Users/erhai/.claude/settings.json" 600
copy_file /usr/local/bin/claude-isolated \
  "$DEST/usr/local/bin/claude-isolated" 755
copy_optional /usr/local/bin/claude-browser \
  "$DEST/usr/local/bin/claude-browser" 755
copy_optional /usr/local/bin/claude-browser-bridge \
  "$DEST/usr/local/bin/claude-browser-bridge" 755
copy_optional /usr/local/bin/claude-exec \
  "$DEST/usr/local/bin/claude-exec" 755
copy_optional /Users/erhai/Library/LaunchAgents/com.claude.browser-bridge.plist \
  "$DEST/Library/LaunchAgents/com.claude.browser-bridge.plist" 644

if ! grep -q '^# >>> claude-block >>>$' /etc/hosts ||
   ! grep -q '^# <<< claude-block <<<$' /etc/hosts; then
  echo "claude block markers not found in /etc/hosts" >&2
  exit 1
fi

TMP="$(mktemp /tmp/claude-hosts-block.XXXXXX)"
trap 'rm -f "$TMP"' EXIT
awk '
  /^# >>> claude-block >>>$/ { inside = 1 }
  inside { print }
  /^# <<< claude-block <<<$/ { inside = 0 }
' /etc/hosts > "$TMP"
install -m 644 -o "$OWNER" -g "$GROUP" "$TMP" "$DEST/etc/hosts.claude-block"

echo "Captured Claude configuration into $DEST"
