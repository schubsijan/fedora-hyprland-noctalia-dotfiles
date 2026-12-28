#!/usr/bin/env bash
# PhotoCraft (Bildbearbeitung mit PSD-Unterstützung) als offizielles RPM aus den GitHub-Releases
# installieren. Ein dnf-Repo oder COPR gibt es vom Hersteller nicht, dnf upgrade findet also keine
# neuen Versionen – deshalb --update. Nightlies werden ignoriert (releases/latest).
#
#   photocraft.sh            installieren bzw. auf das neueste Release aktualisieren
#   photocraft.sh --update   nur aktualisieren, wenn installiert (wird von pkg-update aufgerufen)
#   photocraft.sh --status   Exit 0 und eine Infozeile, wenn installiert (für pkg-remove)
#   photocraft.sh --remove   Paket entfernen, Einstellungen bleiben erhalten
#
# pkg-remove listet PhotoCraft doppelt ([dnf] und [script]), beide Wege entfernen dasselbe Paket.

set -euo pipefail

REPO="storytold/photocraft"
PKG="photocraft"

case "${1:-}" in
    --status)
        rpm -q "$PKG" >/dev/null 2>&1 || exit 1
        echo "PhotoCraft $(rpm -q --qf '%{VERSION}' "$PKG") (RPM aus github.com/$REPO)"
        exit 0
        ;;
    --remove)
        if rpm -q "$PKG" >/dev/null 2>&1; then
            sudo dnf remove -y "$PKG"
        fi
        echo "    PhotoCraft ist entfernt. Deine Einstellungen bleiben erhalten: ~/.config/photocraft"
        exit 0
        ;;
    --update)
        if ! rpm -q "$PKG" >/dev/null 2>&1; then
            echo "    PhotoCraft ist nicht installiert, nichts zu aktualisieren."
            exit 0
        fi
        ;;
esac

# Neuestes Release: Version, Download-Adresse und Prüfsumme kommen aus der GitHub-API
SUFFIX="-linux-$(uname -m).rpm"
RELEASE="$(curl -fsSL --max-time 20 "https://api.github.com/repos/$REPO/releases/latest")"
read -r TAG URL DIGEST < <(jq -r --arg suffix "$SUFFIX" \
    '.tag_name as $tag | .assets[] | select(.name | endswith($suffix)) | "\($tag) \(.browser_download_url) \(.digest)"' \
    <<<"$RELEASE") || true
if [ -z "${URL:-}" ]; then
    echo "    Kein passendes PhotoCraft-Release gefunden (*$SUFFIX)." >&2
    exit 1
fi

OLD=""
if rpm -q "$PKG" >/dev/null 2>&1; then
    OLD="$(rpm -q --qf '%{VERSION}' "$PKG")"
fi
if [ "$OLD" = "${TAG#v}" ]; then
    echo "    PhotoCraft ist aktuell ($OLD)."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FILE="$TMP/${URL##*/}"
echo "    Lade PhotoCraft $TAG herunter (ca. 200 MB) …"
curl -fL --progress-bar -o "$FILE" "$URL"
echo "${DIGEST#sha256:}  $FILE" | sha256sum --check --quiet

sudo dnf install -y "$FILE"

if [ -z "$OLD" ]; then
    echo "    PhotoCraft ist installiert (${TAG#v})."
else
    echo "    PhotoCraft aktualisiert: $OLD → ${TAG#v}"
fi
