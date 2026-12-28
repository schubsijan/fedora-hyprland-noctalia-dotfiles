#!/usr/bin/env bash
# Satty (Screenshot-Editor, SUPER+Druck) als fertiges Binary aus den GitHub-Releases installieren.
# Nicht als Flatpak: Das gibt es nicht auf Flathub, sondern nur als einzelne Datei ohne Updates,
# und es zieht eine eigene GNOME-Runtime nach. Das Binary nutzt GTK4/libadwaita vom System.
#
#   satty.sh            installieren bzw. auf das neueste Release aktualisieren
#   satty.sh --update   nur aktualisieren, wenn installiert (wird von pkg-update aufgerufen)
#   satty.sh --status   Exit 0 und eine Infozeile, wenn installiert (für pkg-remove)
#   satty.sh --remove   Programm, Starter und Icon entfernen, Screenshots bleiben erhalten

set -euo pipefail

REPO="Satty-org/Satty"
BIN="$HOME/.local/bin/satty"
DESKTOP="$HOME/.local/share/applications/satty.desktop"
ICON="$HOME/.local/share/icons/hicolor/scalable/apps/satty.svg"

case "${1:-}" in
    --status)
        [ -x "$BIN" ] || exit 1
        echo "$("$BIN" --version) (Binary aus github.com/$REPO)"
        exit 0
        ;;
    --remove)
        rm -f "$BIN" "$DESKTOP" "$ICON"
        echo "    Satty ist entfernt. Deine Screenshots bleiben erhalten."
        exit 0
        ;;
    --update)
        if [ ! -x "$BIN" ]; then
            echo "    Satty ist nicht installiert, nichts zu aktualisieren."
            exit 0
        fi
        ;;
esac

# Neuestes Release: Version, Download-Adresse und Prüfsumme kommen aus der GitHub-API
ASSET="satty-$(uname -m)-unknown-linux-gnu.tar.gz"
RELEASE="$(curl -fsSL --max-time 20 "https://api.github.com/repos/$REPO/releases/latest")"
read -r TAG URL DIGEST < <(jq -r --arg name "$ASSET" \
    '.tag_name as $tag | .assets[] | select(.name == $name) | "\($tag) \(.browser_download_url) \(.digest)"' \
    <<<"$RELEASE") || true
if [ -z "${URL:-}" ]; then
    echo "    Kein passendes Satty-Release gefunden ($ASSET)." >&2
    exit 1
fi

OLD=""
[ -x "$BIN" ] && OLD="$("$BIN" --version 2>/dev/null || true)"
if [ "$OLD" = "satty ${TAG#v}" ]; then
    echo "    Satty ist aktuell ($OLD)."
    exit 0
fi

# GTK-Bibliotheken, die das Binary zur Laufzeit braucht
if ! rpm -q gtk4 libadwaita >/dev/null; then
    sudo dnf install -y gtk4 libadwaita
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "    Lade Satty $TAG herunter …"
curl -fL --progress-bar -o "$TMP/$ASSET" "$URL"
echo "${DIGEST#sha256:}  $TMP/$ASSET" | sha256sum --check --quiet
tar -xzf "$TMP/$ASSET" -C "$TMP"
# Erst testen, dann ersetzen: Startet das neue Binary nicht, bleibt das alte erhalten
NEW="$("$TMP/satty" --version)"

install -Dm755 "$TMP/satty" "$BIN"
install -Dm644 "$TMP/satty.desktop" "$DESKTOP"
install -Dm644 "$TMP/assets/satty.svg" "$ICON"

if [ -z "$OLD" ]; then
    echo "    Satty ist installiert: $BIN ($NEW)"
else
    echo "    Satty aktualisiert: $OLD → $NEW"
fi
