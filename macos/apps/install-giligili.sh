#!/usr/bin/env bash
# Install GiliGili from GitHub releases.
set -euo pipefail

VERSION="${GILIGILI_VERSION:-0.1.21}"
VERSION="${VERSION#v}"
FORCE="${FORCE:-0}"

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
