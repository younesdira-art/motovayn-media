#!/usr/bin/env bash
# MotoVayn – Einrichtung für einen macOS-STANDARDBENUTZER (keine Administratorrechte, kein sudo, kein Homebrew).
# Alles landet in ~/motovayn des aktuellen Benutzers. Nur kostenlose Open-Source-Programme
# direkt von den offiziellen GitHub-/Deno-Seiten:
#   yt-dlp (github.com/yt-dlp/yt-dlp), gh (github.com/cli/cli), jq (github.com/jqlang/jq), deno (github.com/denoland/deno)
# Entfernen: launchctl unload ~/Library/LaunchAgents/com.motovayn.fetch.plist; rm -rf ~/motovayn ~/Library/LaunchAgents/com.motovayn.fetch.plist
set -euo pipefail
REPO="younesdira-art/motovayn-pipeline"
B="$HOME/motovayn/bin"; mkdir -p "$B"
ARCH=$(uname -m)   # arm64 (Apple Silicon) oder x86_64 (Intel)
echo "== MotoVayn-Einrichtung für Benutzer $(whoami) ($ARCH) =="

latest() { curl -fsSL "https://api.github.com/repos/$1/releases/latest" | grep -m1 '"tag_name"' | cut -d'"' -f4; }

echo "-> yt-dlp"
curl -fsSL -o "$B/yt-dlp" "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos"
chmod +x "$B/yt-dlp"

echo "-> jq"
JQARCH=$([ "$ARCH" = arm64 ] && echo arm64 || echo amd64)
curl -fsSL -o "$B/jq" "https://github.com/jqlang/jq/releases/latest/download/jq-macos-$JQARCH"
chmod +x "$B/jq"

echo "-> gh (GitHub CLI)"
GHV=$(latest cli/cli); GHV=${GHV#v}
GHARCH=$([ "$ARCH" = arm64 ] && echo arm64 || echo amd64)
TMP=$(mktemp -d)
curl -fsSL -o "$TMP/gh.zip" "https://github.com/cli/cli/releases/download/v$GHV/gh_${GHV}_macOS_${GHARCH}.zip"
unzip -q "$TMP/gh.zip" -d "$TMP"
cp "$TMP"/gh_*/bin/gh "$B/gh"; chmod +x "$B/gh"; rm -rf "$TMP"

echo "-> deno (JavaScript-Laufzeit, die yt-dlp für YouTube braucht)"
DARCH=$([ "$ARCH" = arm64 ] && echo aarch64 || echo x86_64)
TMP=$(mktemp -d)
curl -fsSL -o "$TMP/deno.zip" "https://github.com/denoland/deno/releases/latest/download/deno-${DARCH}-apple-darwin.zip"
unzip -q -o "$TMP/deno.zip" -d "$B"; chmod +x "$B/deno"; rm -rf "$TMP"

LINE='export PATH="$HOME/motovayn/bin:$HOME/.deno/bin:$PATH"'
grep -qF "$LINE" "$HOME/.zprofile" 2>/dev/null || echo "$LINE" >> "$HOME/.zprofile"
export PATH="$B:$HOME/.deno/bin:$PATH"
echo "Versionen: yt-dlp $(yt-dlp --version), $(jq --version), $(gh --version | head -1), $(deno --version | head -1)"

if ! gh auth status >/dev/null 2>&1; then
  echo; echo "== Jetzt mit GitHub verbinden =="
  echo "Füge den Token 'motovayn-mac' ein (nur Zugriff auf motovayn-pipeline) und drücke Enter:"
  read -rs TOKEN < /dev/tty; echo
  printf '%s' "$TOKEN" | gh auth login --hostname github.com --git-protocol https --with-token
  unset TOKEN
  gh api repos/$REPO --jq '"Verbunden mit " + .full_name' || { echo "Token hat keinen Zugriff auf $REPO"; exit 1; }
fi

echo "-> MotoVayn-Skripte"
for f in mac_fetch_sources.sh com.motovayn.fetch.plist; do
  gh api "repos/$REPO/contents/tools/$f" -H "Accept: application/vnd.github.raw" > "$HOME/motovayn/$f"
done
chmod +x "$HOME/motovayn/mac_fetch_sources.sh"
mkdir -p "$HOME/Library/LaunchAgents"
cp "$HOME/motovayn/com.motovayn.fetch.plist" "$HOME/Library/LaunchAgents/"
launchctl unload "$HOME/Library/LaunchAgents/com.motovayn.fetch.plist" 2>/dev/null || true
launchctl load "$HOME/Library/LaunchAgents/com.motovayn.fetch.plist"
echo; echo "== Fertig. Der erste Download läuft jetzt im Hintergrund. Fortschritt: tail -f ~/motovayn/fetch.log =="
