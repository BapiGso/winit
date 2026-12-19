#!/usr/bin/env bash
# Install Masir Desktop from GitHub releases and verify its published checksum.
set -euo pipefail

VERSION="${MASIR_VERSION:-0.1.14}"
VERSION="${VERSION#v}"
FORCE="${FORCE:-0}"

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
