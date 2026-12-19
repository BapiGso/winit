#!/usr/bin/env bash
# Legacy: sync the current user's GitHub CLI login into the old isolated claude user.
# The current launcher runs Claude as erhai and uses erhai's own GitHub CLI login.
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "claude-gh-sync-macos.sh: macOS only" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GH_BIN="${GH_BIN:-/opt/homebrew/bin/gh}"
CLAUDE_ENV=(
  /usr/bin/env
  HOME=/Users/claude
  USER=claude
  LOGNAME=claude
  PATH=/Users/claude/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
  HTTP_PROXY=http://127.0.0.1:7981
  HTTPS_PROXY=http://127.0.0.1:7981
  ALL_PROXY=http://127.0.0.1:7981
  NO_PROXY=localhost,127.0.0.1,::1
)

if [[ ! -x "$GH_BIN" ]]; then
  echo "missing: $GH_BIN" >&2
  exit 1
fi

TMP="$(mktemp /tmp/claude-gh-token.XXXXXX)"
chmod 600 "$TMP"
trap 'rm -f "$TMP"' EXIT

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
  SRC_USER="${SUDO_USER:-$(stat -f '%Su' "$ROOT")}"
  sudo -u "$SRC_USER" -H "$GH_BIN" auth token > "$TMP"
  sudo -u claude -H /usr/local/bin/claude-exec "${CLAUDE_ENV[@]}" \
    "$GH_BIN" auth login --hostname github.com --git-protocol https \
    --with-token < "$TMP"
  sudo -u claude -H /usr/local/bin/claude-exec "${CLAUDE_ENV[@]}" \
    "$GH_BIN" auth setup-git
else
  "$GH_BIN" auth token > "$TMP"
  CMD="sudo -u claude -H /usr/local/bin/claude-exec /usr/bin/env HOME=/Users/claude USER=claude LOGNAME=claude PATH=/Users/claude/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin HTTP_PROXY=http://127.0.0.1:7981 HTTPS_PROXY=http://127.0.0.1:7981 ALL_PROXY=http://127.0.0.1:7981 NO_PROXY=localhost,127.0.0.1,::1 /opt/homebrew/bin/gh auth login --hostname github.com --git-protocol https --with-token < $TMP; sudo -u claude -H /usr/local/bin/claude-exec /usr/bin/env HOME=/Users/claude USER=claude LOGNAME=claude PATH=/Users/claude/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin HTTP_PROXY=http://127.0.0.1:7981 HTTPS_PROXY=http://127.0.0.1:7981 ALL_PROXY=http://127.0.0.1:7981 NO_PROXY=localhost,127.0.0.1,::1 /opt/homebrew/bin/gh auth setup-git"
  osascript -e "do shell script \"$CMD\" with administrator privileges"
fi

echo "GitHub CLI auth synced to claude"
