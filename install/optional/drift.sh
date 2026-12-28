#!/usr/bin/env bash
# drift (YouTube Music im Terminal, vim-Bedienung) als fertiges Binary aus den GitHub-Releases
# installieren. Nicht per cargo: drift liegt nicht auf crates.io (das dortige "drift" ist etwas
# anderes), cargo müsste also aus dem Git-Repo bauen und bräuchte auf jedem System Rust.
#
# Die config.toml kommt aus dem stow-Paket home/drift. playlists.json bleibt lokal in
# ~/.config/drift: drift ersetzt sie per rename, ein stow-Symlink ginge dabei verloren.
#
#   drift.sh            installieren bzw. auf das neueste Release aktualisieren
#   drift.sh --update   nur aktualisieren, wenn installiert (wird von pkg-update aufgerufen)
#   drift.sh --status   Exit 0 und eine Infozeile, wenn installiert (für pkg-remove)
#   drift.sh --remove   Programm und Starter entfernen, Config und Playlists bleiben erhalten

set -euo pipefail

REPO="socatlolmeow/drift"
BIN="$HOME/.local/bin/drift"
DESKTOP="$HOME/.local/share/applications/drift.desktop"

case "${1:-}" in
    --status)
        [ -x "$BIN" ] || exit 1
        echo "$("$BIN" --version) (Binary aus github.com/$REPO)"
        exit 0
        ;;
    --remove)
        rm -f "$BIN" "$DESKTOP"
        echo "    drift ist entfernt. Config und Playlists bleiben erhalten: ~/.config/drift"
        exit 0
        ;;
    --update)
        if [ ! -x "$BIN" ]; then
            echo "    drift ist nicht installiert, nichts zu aktualisieren."
            exit 0
        fi
        ;;
esac

# Laufzeit-Abhängigkeiten: mpv spielt ab, yt-dlp holt die Audio-Adressen
if ! rpm -q mpv yt-dlp >/dev/null; then
    sudo dnf install -y mpv yt-dlp
fi

# Starter für den Launcher; eigene Fensterklasse "drift" für Hyprland-Regeln
mkdir -p "$(dirname "$DESKTOP")"
cat >"$DESKTOP" <<DESKTOP_EOF
[Desktop Entry]
Type=Application
Name=drift
GenericName=Musikplayer
Comment=YouTube Music im Terminal
Exec=kitty --class drift --title drift -e "$BIN"
TryExec=$BIN
Icon=multimedia-player
Terminal=false
StartupWMClass=drift
Categories=AudioVideo;Audio;Player;
Keywords=musik;music;youtube;player;
DESKTOP_EOF

# Neuestes Release: Version, Download-Adresse und Prüfsumme kommen aus der GitHub-API
SUFFIX="-$(uname -m)-unknown-linux-gnu.tar.gz"
RELEASE="$(curl -fsSL --max-time 20 "https://api.github.com/repos/$REPO/releases/latest")"
read -r TAG URL DIGEST < <(jq -r --arg suffix "$SUFFIX" \
    '.tag_name as $tag | .assets[] | select(.name | endswith($suffix)) | "\($tag) \(.browser_download_url) \(.digest)"' \
    <<<"$RELEASE") || true
if [ -z "${URL:-}" ]; then
    echo "    Kein passendes drift-Release gefunden (*$SUFFIX)." >&2
    exit 1
fi

OLD=""
[ -x "$BIN" ] && OLD="$("$BIN" --version 2>/dev/null || true)"
if [ "$OLD" = "drift ${TAG#v}" ]; then
    echo "    drift ist aktuell ($OLD)."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "    Lade drift $TAG herunter …"
curl -fL --progress-bar -o "$TMP/drift.tar.gz" "$URL"
echo "${DIGEST#sha256:}  $TMP/drift.tar.gz" | sha256sum --check --quiet
tar -xzf "$TMP/drift.tar.gz" -C "$TMP" --strip-components=1
# Erst testen, dann ersetzen: Startet das neue Binary nicht, bleibt das alte erhalten
NEW="$("$TMP/drift" --version)"

install -Dm755 "$TMP/drift" "$BIN"

if [ -z "$OLD" ]; then
    echo "    drift ist installiert: $BIN ($NEW)"
else
    echo "    drift aktualisiert: $OLD → $NEW"
fi
