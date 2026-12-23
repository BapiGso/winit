#!/usr/bin/env bash
# Verify the macOS environment installed by ./macos/init.sh.
# Read-only: never changes system state. Respects FUCK_CLAUDE_* overrides.
set -u

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "macos/check.sh: macOS only" >&2
  exit 1
fi

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

FAILED=0

ok()   { printf '✓ %s\n' "$*"; }
bad()  { printf '✗ %s\n' "$*"; FAILED=$((FAILED + 1)); }
section() { printf '\n== %s ==\n' "$*"; }

check_file() {
  local path="$1"
  local label="${2:-$path}"
  if [[ -e "$path" ]]; then
    ok "$label"
  else
    bad "$label (missing)"
  fi
}

TZ_TARGET="${FUCK_CLAUDE_TIMEZONE:-Europe/Amsterdam}"
LOCALE_TARGET="${FUCK_CLAUDE_LOCALE:-nl_NL}"

section "Homebrew packages"
if command -v brew >/dev/null 2>&1; then
  if brew bundle check --file "$MACOS_DIR/Brewfile" >/dev/null 2>&1; then
    ok "Brewfile packages installed"
  else
    bad "Brewfile packages incomplete (run: brew bundle --file $MACOS_DIR/Brewfile)"
  fi

  while read -r kind name; do
    [[ -n "$kind" ]] || continue
    if [[ "$kind" == "cask" ]]; then
      version="$(brew list --cask --versions "$name" 2>/dev/null | awk '{print $2}')"
    else
      version="$(brew list --versions "$name" 2>/dev/null | awk '{print $2}')"
    fi
    if [[ -n "$version" ]]; then
      ok "$kind $name $version"
    else
      bad "$kind $name (not installed)"
    fi
  done < <(awk '/^(brew|cask)[[:space:]]/ {
    kind = $1
    name = $2
    gsub(/"/, "", name)
    print kind, name
  }' "$MACOS_DIR/Brewfile")
else
  bad "brew not found"
fi

section "Dotfiles"
for file in .zprofile .zshrc .curlrc .gitconfig; do
  check_file "$HOME/$file" "~/$file"
done

section "System locale and timezone"
CURRENT_TZ="$(readlink /etc/localtime 2>/dev/null || true)"
case "$CURRENT_TZ" in
  */zoneinfo/"$TZ_TARGET") ok "timezone: $TZ_TARGET" ;;
  "") bad "timezone: cannot read /etc/localtime" ;;
  *) bad "timezone: $CURRENT_TZ (expected $TZ_TARGET)" ;;
esac

CURRENT_LOCALE="$(defaults read -g AppleLocale 2>/dev/null || true)"
if [[ "$CURRENT_LOCALE" == "$LOCALE_TARGET" ]]; then
  ok "AppleLocale: $LOCALE_TARGET"
else
  bad "AppleLocale: ${CURRENT_LOCALE:-<unset>} (expected $LOCALE_TARGET)"
fi

CURRENT_LANGS="$(defaults read -g AppleLanguages 2>/dev/null |
  tr -d '(),"' | tr '\n' ' ' | sed 's/  */ /g; s/^ //; s/ $//')"
case "$CURRENT_LANGS" in
  *zh-Hant-TW*|*zh-TW*)
    ok "AppleLanguages: $CURRENT_LANGS"
    ;;
  *)
    bad "AppleLanguages: ${CURRENT_LANGS:-<unset>} (expected zh-Hant-TW first)"
    ;;
esac

section "Manual apps and tools"
for app in /Applications/GiliGili.app /Applications/Masir.app; do
  if [[ -d "$app" ]]; then
    version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
      "$app/Contents/Info.plist" 2>/dev/null || true)"
    ok "$(basename "$app" .app) ${version:-installed}"
  else
    bad "$(basename "$app" .app) missing"
  fi
done

if [[ -f "$HOME/.codex/skills/anysearch/runtime.conf" ]]; then
  ok "AnySearch skill installed"
else
  bad "AnySearch skill missing"
fi
check_file "$HOME/.local/bin/masir" "~/.local/bin/masir"

for tool in claude codex gh xray; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool: $(command -v "$tool")"
  else
    bad "$tool not found in PATH"
  fi
done

section "Claude proxy and isolation"
check_file "$MACOS_DIR/claude/claude-config.json" \
  "macos/claude/claude-config.json"
check_file "$MACOS_DIR/claude/files/usr/local/bin/claude-isolated" \
  "macos/claude/files/usr/local/bin/claude-isolated"

for path in \
  /usr/local/etc/xray/claude-config.json \
  /Library/LaunchDaemons/com.claude.xray.plist \
  /Library/LaunchDaemons/com.claude.pf.plist \
  /etc/pf.anchors/claude \
  /usr/local/bin/claude-isolated \
  /usr/local/bin/claude-run-erhai; do
  check_file "$path"
done

if [[ -L /opt/homebrew/bin/claude ]]; then
  CLAUDE_LINK="$(readlink /opt/homebrew/bin/claude 2>/dev/null || true)"
  if [[ "$CLAUDE_LINK" == "/usr/local/bin/claude-isolated" ]]; then
    ok "/opt/homebrew/bin/claude -> claude-isolated"
  else
    bad "/opt/homebrew/bin/claude -> ${CLAUDE_LINK:-?} (expected claude-isolated)"
  fi
else
  bad "/opt/homebrew/bin/claude symlink missing"
fi

CLAUDE_GID="$(dscl . -read /Groups/claude_proxy PrimaryGroupID 2>/dev/null |
  awk '{print $2}')"
if [[ "$CLAUDE_GID" == "600" ]]; then
  ok "claude_proxy group GID 600"
else
  bad "claude_proxy group GID ${CLAUDE_GID:-<missing>} (expected 600)"
fi

if grep -q '^anchor "claude"$' /etc/pf.conf 2>/dev/null; then
  ok "/etc/pf.conf has claude anchor"
else
  bad "/etc/pf.conf missing claude anchor"
fi

if grep -q '^# >>> claude-block >>>$' /etc/hosts 2>/dev/null &&
   grep -q '^# <<< claude-block <<<$' /etc/hosts 2>/dev/null; then
  ok "/etc/hosts has claude-block section"
else
  bad "/etc/hosts missing claude-block section"
fi

for service in com.claude.xray com.claude.pf; do
  if launchctl print "system/$service" >/dev/null 2>&1; then
    ok "launchd: $service"
  else
    bad "launchd: $service not loaded"
  fi
done

printf '\nManual checks (need root or Claude Code shell):\n'
printf '  sudo pfctl -sr -a claude\n'
printf '  id -g                                  # inside Claude: expect 600\n'
printf '  curl https://api.github.com/zen        # inside Claude: should succeed\n'
printf "  curl --noproxy '*' https://api.github.com/zen  # inside Claude: should fail\n"

printf '\nSummary: %d failed\n' "$FAILED"
[[ $FAILED -eq 0 ]]
