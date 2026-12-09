#!/usr/bin/env bash
# Install or update the AIRelays desktop app from the GitHub release installers.
#
#   curl -fsSL https://raw.githubusercontent.com/lpalbou/AIRelays/main/scripts/install-desktop.sh | bash
#
# macOS (Apple Silicon and Intel): copies AIRelays.app from the release DMG
#   for this Mac's processor into /Applications (or ~/Applications when /Applications is not writable).
# Linux (x86_64): installs the release AppImage as ~/.local/bin/airelays-desktop
#   and registers a launcher entry. No sudo on either platform.
#
# The app is self-contained: it embeds its own Python and relay, so neither
# Python nor npm is needed. Downloads are verified against the SHA-256 digest
# GitHub publishes for each release asset.
#
# Environment:
#   AIRELAYS_VERSION=0.14.1  install that release instead of the newest one
#   AIRELAYS_APP_DIR=DIR     macOS: install AIRelays.app into DIR
#   AIRELAYS_NO_LAUNCH=1     do not start the app after installing
#   AIRELAYS_SHA256=<hex>    require this SHA-256 for the download, even when
#                            the GitHub API is unavailable
#   GITHUB_TOKEN=...         optional; authenticates GitHub API lookups
set -euo pipefail

REPO="lpalbou/AIRelays"
API="https://api.github.com/repos/$REPO"

say() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

command -v curl >/dev/null || die "curl is required."

MACHINE="$(uname -m)"
# A shell running under Rosetta reports x86_64 on an Apple Silicon Mac;
# install the native build there.
if [[ "$(uname -s)" == Darwin && "$(sysctl -n sysctl.proc_translated 2>/dev/null || true)" == 1 ]]; then
  MACHINE=arm64
fi

case "$(uname -s)/$MACHINE" in
  Darwin/arm64) PLATFORM=macos; ASSET_SUFFIX='_aarch64.dmg' ;;
  Darwin/x86_64) PLATFORM=macos; ASSET_SUFFIX='_x64.dmg' ;;
  Darwin/*) die "unsupported Mac processor $MACHINE." ;;
  Linux/x86_64) PLATFORM=linux; ASSET_SUFFIX='_amd64.AppImage' ;;
  Linux/*)
    die "the desktop app is only built for x86_64 Linux. Install the headless relay instead:
  curl -fsSL https://raw.githubusercontent.com/$REPO/main/scripts/install-headless.sh | bash" ;;
  *) die "unsupported system $(uname -s). On Windows, run in PowerShell:
  irm https://raw.githubusercontent.com/$REPO/main/scripts/install-desktop.ps1 | iex" ;;
esac

# Prints "<download url> <digest>" for the first asset matching the pattern.
# Splitting on JSON separators keeps this independent of jq, Python, and of
# whether the API response is pretty-printed.
find_asset() {
  tr ',{}' '\n\n\n' | awk -v suffix="$ASSET_SUFFIX" '
    /"digest":/ { digest = $0; sub(/.*"digest": *"?/, "", digest); sub(/".*/, "", digest) }
    /"browser_download_url":/ {
      url = $0; sub(/.*"browser_download_url": *"/, "", url); sub(/".*/, "", url)
      if (substr(url, length(url) - length(suffix) + 1) == suffix) { print url, (digest == "" || digest == "null" ? "-" : digest); exit }
      digest = ""
    }'
}

api_get() {
  if [[ -n "${GITHUB_TOKEN:-}" ]]; then
    curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" "$API/$1"
  else
    curl -fsSL "$API/$1"
  fi
}

TAG=""
if [[ -n "${AIRELAYS_VERSION:-}" ]]; then
  TAG="v${AIRELAYS_VERSION#v}"
  RELEASES="$(api_get "releases/tags/$TAG")" || RELEASES=""
else
  # Newest release first. Desktop installers are attached a few minutes after
  # a release is created, so fall back to the newest release that has one.
  RELEASES="$(api_get "releases?per_page=10")" || RELEASES=""
fi

if [[ -n "$RELEASES" ]]; then
  read -r URL DIGEST < <(printf '%s' "$RELEASES" | find_asset) || true
  if [[ -z "${URL:-}" ]]; then
    if [[ "$ASSET_SUFFIX" == '_x64.dmg' ]]; then
      die "no Intel Mac desktop installer found in ${TAG:-the recent releases}. Intel builds start with 0.22.3; for older versions, install the headless relay:
  curl -fsSL https://raw.githubusercontent.com/$REPO/main/scripts/install-headless.sh | bash"
    fi
    die "no $PLATFORM desktop installer found in ${TAG:-the recent releases}."
  fi
else
  # The API is unreachable or rate-limited (60 anonymous requests per hour
  # per IP). Release downloads are not rate-limited: resolve the newest tag
  # from the releases/latest redirect and use the installer naming scheme.
  if [[ -z "$TAG" ]]; then
    TAG="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest")" \
      || die "could not reach GitHub."
    TAG="${TAG##*/}"
    [[ "$TAG" == v* ]] || die "could not determine the newest release."
  fi
  URL="https://github.com/$REPO/releases/download/$TAG/AIRelays_${TAG#v}$ASSET_SUFFIX"
  DIGEST="unverified"
  if [[ -z "${AIRELAYS_SHA256:-}" ]]; then
    say "The GitHub API is unavailable (rate limit?); installing $TAG without checksum verification."
    say "Set GITHUB_TOKEN, or retry later, to verify the download."
  fi
fi

TMP="$(mktemp -d)"
cleanup() {
  if [[ -n "${MOUNT:-}" ]]; then hdiutil detach -quiet "$MOUNT" 2>/dev/null || true; fi
  rm -rf "$TMP"
}
trap cleanup EXIT

FILE="$TMP/${URL##*/}"
say "Downloading ${URL##*/}"
curl -fL --progress-bar -o "$FILE" "$URL" \
  || die "download failed. A new release's desktop installers appear a few minutes after it is published; retry shortly."

sha256_of() {
  if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

if [[ -n "${AIRELAYS_SHA256:-}" ]]; then
  # A pinned checksum (the app's in-place update) is always enforced.
  EXPECTED="$(printf '%s' "$AIRELAYS_SHA256" | tr 'A-F' 'a-f')"
  ACTUAL="$(sha256_of "$FILE")"
  [[ "$ACTUAL" == "$EXPECTED" ]] || die "checksum mismatch for ${URL##*/}: expected $EXPECTED, got $ACTUAL"
  say "Checksum verified (sha256 $ACTUAL)"
elif [[ "$DIGEST" == sha256:* ]]; then
  ACTUAL="$(sha256_of "$FILE")"
  [[ "$ACTUAL" == "${DIGEST#sha256:}" ]] || die "checksum mismatch for ${URL##*/}: expected ${DIGEST#sha256:}, got $ACTUAL"
  say "Checksum verified (sha256 $ACTUAL)"
elif [[ "$DIGEST" == "-" ]]; then
  say "GitHub published no checksum for this asset; skipping verification."
fi

install_macos() {
  local app_dir="${AIRELAYS_APP_DIR:-/Applications}"
  if [[ -z "${AIRELAYS_APP_DIR:-}" && ! -w /Applications ]]; then
    app_dir="$HOME/Applications"
  fi
  mkdir -p "$app_dir"
  local app="$app_dir/AIRelays.app"

  MOUNT="$TMP/mnt"
  hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$MOUNT" "$FILE" >/dev/null
  [[ -d "$MOUNT/AIRelays.app" ]] || die "the DMG does not contain AIRelays.app."

  # Stage next to the destination so the final swap is a same-volume rename.
  local staging
  staging="$(mktemp -d "$app_dir/.airelays-install.XXXXXX")"
  ditto "$MOUNT/AIRelays.app" "$staging/AIRelays.app"
  hdiutil detach -quiet "$MOUNT"
  MOUNT=""
  # Unsigned build: clear any quarantine flag so Gatekeeper does not report
  # the app as damaged. curl downloads normally carry none.
  /usr/bin/xattr -dr com.apple.quarantine "$staging/AIRelays.app" >/dev/null 2>&1 || true

  # Stop only this installation's app and embedded relay, never other relays.
  local escaped pattern
  escaped="$(printf '%s' "$app" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
  pattern="^$escaped/Contents/(MacOS/airelays-desktop|Resources/runtime/bin/python3)( |$)"
  if pgrep -f "$pattern" >/dev/null; then
    say "Stopping the running AIRelays app"
    pkill -TERM -f "$pattern" || true
    for _ in $(seq 30); do pgrep -f "$pattern" >/dev/null || break; sleep 1; done
    if pgrep -f "$pattern" >/dev/null; then
      rm -rf "$staging"
      die "the running AIRelays app did not exit; quit it and run the installer again."
    fi
  fi

  if [[ -e "$app" ]]; then mv "$app" "$staging/previous.app"; fi
  if ! mv "$staging/AIRelays.app" "$app"; then
    if [[ -e "$staging/previous.app" ]]; then mv "$staging/previous.app" "$app"; fi
    die "could not install $app; the previous app was restored."
  fi
  rm -rf "$staging"
  say "Installed $app"

  if [[ -z "${AIRELAYS_NO_LAUNCH:-}" ]]; then open "$app"; fi
}

install_linux() {
  local bin_dir="$HOME/.local/bin"
  local target="$bin_dir/airelays-desktop"
  local data_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
  mkdir -p "$bin_dir" "$data_dir/applications" "$data_dir/icons/hicolor/128x128/apps"

  chmod +x "$FILE"
  # Atomic replace: a running copy keeps its old file until it restarts.
  mv "$FILE" "$target.new"
  mv -f "$target.new" "$target"
  say "Installed $target"

  # AppImages mount themselves through FUSE 2, which recent distributions no
  # longer install by default. Without it, extract-and-run works unprivileged.
  local exec_line="$target"
  if ! { ldconfig -p 2>/dev/null || true; } | grep -q 'libfuse\.so\.2'; then
    exec_line="env APPIMAGE_EXTRACT_AND_RUN=1 $target"
    say "libfuse2 not found; the launcher uses APPIMAGE_EXTRACT_AND_RUN=1 (install libfuse2 for faster starts)."
  fi

  curl -fsSL -o "$data_dir/icons/hicolor/128x128/apps/airelays.png" \
    "https://raw.githubusercontent.com/$REPO/main/desktop/src-tauri/icons/128x128.png" 2>/dev/null || true
  cat > "$data_dir/applications/airelays.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=AIRelays
Comment=Local OpenAI-compatible relay control
Exec=$exec_line
Icon=airelays
Terminal=false
Categories=Development;
EOF
  say "Added the AIRelays launcher to your applications menu"

  if [[ -z "${AIRELAYS_NO_LAUNCH:-}" && -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
    if pgrep -f "^$target( |$)" >/dev/null; then
      say "AIRelays is already running; restart it to use the new version."
    else
      # shellcheck disable=SC2086 # exec_line is intentionally word-split
      nohup $exec_line >/dev/null 2>&1 &
    fi
  fi
}

"install_$PLATFORM"
say "Done. The app starts the relay (default http://127.0.0.1:8317) and shares ~/.config/airelays with the CLI."
