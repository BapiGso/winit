#!/usr/bin/env bash
# Install the pinned AnySearch Codex skill.
set -euo pipefail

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
