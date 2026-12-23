#!/usr/bin/env bash
# Apply the Claude Xray/PF/hosts configuration stored in macos/claude/files.
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "macos/claude/apply.sh: macOS only" >&2
  exit 1
fi

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
  echo "Run with administrator privileges: sudo $0" >&2
  exit 1
fi

CLAUDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$CLAUDE_DIR/files"
CONFIG_SRC="${CLAUDE_CONFIG_FILE:-$CLAUDE_DIR/claude-config.json}"

require_file() {
  if [[ ! -f "$1" ]]; then
    echo "missing: $1" >&2
    exit 1
  fi
}

validate_json() {
  if [[ -x /opt/homebrew/bin/python3 ]]; then
    /opt/homebrew/bin/python3 -m json.tool "$1" >/dev/null
  elif [[ -x /usr/bin/python3 ]]; then
    /usr/bin/python3 -m json.tool "$1" >/dev/null
  else
    /usr/bin/plutil -convert xml1 -o /dev/null "$1"
  fi
}

require_file "$CONFIG_SRC"
require_file "$SRC/Library/LaunchDaemons/com.claude.xray.plist"
require_file "$SRC/Library/LaunchDaemons/com.claude.pf.plist"
require_file "$SRC/etc/pf.anchors/claude"
require_file "$SRC/etc/hosts.claude-block"
require_file "$SRC/Users/erhai/.claude/settings.json"
require_file "$SRC/usr/local/bin/claude-isolated"
require_file "$CLAUDE_DIR/src/claude-run-erhai.c"

if ! validate_json "$CONFIG_SRC"; then
  echo "invalid JSON: $CONFIG_SRC" >&2
  exit 1
fi

if ! /usr/bin/dscl . -read /Groups/claude_proxy >/dev/null 2>&1; then
  /usr/sbin/dseditgroup -o create -n . claude_proxy
fi
/usr/bin/dscl . -create /Groups/claude_proxy PrimaryGroupID 600

install -d -m 755 /usr/local/etc/xray
install -m 600 -o root -g wheel \
  "$CONFIG_SRC" \
  /usr/local/etc/xray/claude-config.json
install -m 644 -o root -g wheel \
  "$SRC/Library/LaunchDaemons/com.claude.xray.plist" \
  /Library/LaunchDaemons/com.claude.xray.plist
install -m 644 -o root -g wheel \
  "$SRC/Library/LaunchDaemons/com.claude.pf.plist" \
  /Library/LaunchDaemons/com.claude.pf.plist
install -m 644 -o root -g wheel \
  "$SRC/etc/pf.anchors/claude" \
  /etc/pf.anchors/claude
install -m 755 -o root -g wheel \
  "$SRC/usr/local/bin/claude-isolated" \
  /usr/local/bin/claude-isolated
if [[ -d /opt/homebrew/bin && ! -d /opt/homebrew/bin/claude ]]; then
  ln -sfn /usr/local/bin/claude-isolated /opt/homebrew/bin/claude
fi

HELPER_TMP="$(mktemp /tmp/claude-run-erhai.XXXXXX)"
/usr/bin/cc -O2 -Wall -o "$HELPER_TMP" "$CLAUDE_DIR/src/claude-run-erhai.c"
install -m 755 -o root -g wheel "$HELPER_TMP" /usr/local/bin/claude-run-erhai
rm -f "$HELPER_TMP"

if ! grep -q '^anchor "claude"$' /etc/pf.conf; then
  printf '\nanchor "claude"\n' >> /etc/pf.conf
fi
if ! grep -q '^load anchor "claude" from "/etc/pf.anchors/claude"$' /etc/pf.conf; then
  printf 'load anchor "claude" from "/etc/pf.anchors/claude"\n' >> /etc/pf.conf
fi

if grep -q '^# >>> claude-block >>>$' /etc/hosts &&
   ! grep -q '^# <<< claude-block <<<$' /etc/hosts; then
  echo "malformed claude-block in /etc/hosts" >&2
  exit 1
fi
if ! grep -q '^# >>> claude-block >>>$' /etc/hosts &&
   grep -q '^# <<< claude-block <<<$' /etc/hosts; then
  echo "malformed claude-block in /etc/hosts" >&2
  exit 1
fi

TMP="$(mktemp /tmp/claude-hosts.XXXXXX)"
trap 'rm -f "$TMP"' EXIT
awk '
  /^# >>> claude-block >>>$/ { inside = 1; next }
  /^# <<< claude-block <<<$/ { inside = 0; next }
  !inside { print }
' /etc/hosts > "$TMP"
if [[ -s "$TMP" && "$(tail -c 1 "$TMP" | wc -l | tr -d ' ')" -eq 0 ]]; then
  printf '\n' >> "$TMP"
fi
cat "$SRC/etc/hosts.claude-block" >> "$TMP"
install -m 644 -o root -g wheel "$TMP" /etc/hosts

if id erhai >/dev/null 2>&1; then
  install -d -m 700 -o erhai -g staff /Users/erhai/.claude
  install -m 600 -o erhai -g staff \
    "$SRC/Users/erhai/.claude/settings.json" \
    /Users/erhai/.claude/settings.json
else
  echo "erhai user not found; required for the Claude launcher" >&2
  exit 1
fi

launchctl bootout system/com.claude.xray >/dev/null 2>&1 || true
launchctl bootstrap system /Library/LaunchDaemons/com.claude.xray.plist
launchctl bootout system/com.claude.pf >/dev/null 2>&1 || true
launchctl bootstrap system /Library/LaunchDaemons/com.claude.pf.plist

echo "Applied Claude configuration and reloaded services"
