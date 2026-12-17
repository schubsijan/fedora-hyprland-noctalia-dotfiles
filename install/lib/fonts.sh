# install/lib/fonts.sh – Microsoft Core Fonts (Arial, Times New Roman, Courier New, …) installieren
# Wird von install.sh per "source" geladen:
#   fonts_install   lädt die fehlenden Schriften nach ~/.local/share/fonts/msttcore
#
# Hintergrund: Fedora liefert die Schriften nicht mit, das alte RPM msttcore-fonts-installer (2013) hat
# weder Signatur noch aktuelle Prüfsummen. Daher direkt die Original-Archive von SourceForge: Die .exe
# werden nur mit cabextract (install/packages.txt) entpackt, nie ausgeführt.
# Prüfen: fc-match "Arial"   (ohne die Schriften erscheint der Ersatz Liberation Sans)
# Entfernen: ~/.local/share/fonts/msttcore löschen, dann fc-cache -f

_FONTS_URL="https://downloads.sourceforge.net/corefonts"
_FONTS_DIR="$HOME/.local/share/fonts/msttcore"

# <archiv> <sha256> <enthaltene Schriftdateien …>
# Die Archive ändern sich nicht mehr, die Prüfsummen stimmen mit denen von Debian
# (ttf-mscorefonts-installer) überein.
_FONTS_ARCHIVES=(
    "andale32 0524fe42951adc3a7eb870e32f0920313c71f170c859b5f770d82b4ee111e970 andalemo.ttf"
    "arial32 85297a4d146e9c87ac6f74822734bdee5f4b2a722d7eaa584b7f2cbf76f478f6 arial.ttf arialbd.ttf arialbi.ttf ariali.ttf"
    "arialb32 a425f0ffb6a1a5ede5b979ed6177f4f4f4fdef6ae7c302a7b7720ef332fec0a8 ariblk.ttf"
    "comic32 9c6df3feefde26d4e41d4a4fe5db2a89f9123a772594d7f59afd062625cd204e comic.ttf comicbd.ttf"
    "courie32 bb511d861655dde879ae552eb86b134d6fae67cb58502e6ff73ec5d9151f3384 cour.ttf courbd.ttf courbi.ttf couri.ttf"
    "georgi32 2c2c7dcda6606ea5cf08918fb7cd3f3359e9e84338dc690013f20cd42e930301 georgia.ttf georgiab.ttf georgiai.ttf georgiaz.ttf"
    "impact32 6061ef3b7401d9642f5dfdb5f2b376aa14663f6275e60a51207ad4facf2fccfb impact.ttf"
    "times32 db56595ec6ef5d3de5c24994f001f03b2a13e37cee27bc25c58f6f43e8f807ab times.ttf timesbd.ttf timesbi.ttf timesi.ttf"
    "trebuc32 5a690d9bb8510be1b8b4fe49f1f2319651fe51bbe54775ddddd8ef0bd07fdac9 trebuc.ttf trebucbd.ttf trebucbi.ttf trebucit.ttf"
    "verdan32 c1cb61255e363166794e47664e2f21af8e3a26cb6346eb8d2ae2fa85dd5aad96 verdana.ttf verdanab.ttf verdanai.ttf verdanaz.ttf"
    "webdin32 64595b5abc1080fba8610c5c34fab5863408e806aafe84653ca8575bed17d75a webdings.ttf"
)

# $1: Archivname, $2: sha256, $3: temporäres Verzeichnis, ab $4: Schriftdateien
_fonts_fetch() {
    local name=$1 sum=$2 tmp=$3
    shift 3
    curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp/$name.exe" "$_FONTS_URL/$name.exe" || return 1
    if ! echo "$sum  $tmp/$name.exe" | sha256sum --check --status; then
        echo "    $name.exe: Prüfsumme stimmt nicht, übersprungen."
        return 1
    fi
    cabextract -q -L -F '*.ttf' -d "$tmp/$name" "$tmp/$name.exe" || return 1
    # install bricht ab, wenn eine erwartete Datei fehlt
    (cd "$tmp/$name" && install -Dm644 -t "$_FONTS_DIR" "$@")
}

# Ein Fehler hier (z.B. SourceForge nicht erreichbar) bricht die Installation nicht ab,
# der nächste Lauf holt nur nach, was noch fehlt.
fonts_install() {
    local entry name sum file tmp installed=0
    local files=() missing=() failed=()

    for entry in "${_FONTS_ARCHIVES[@]}"; do
        read -r name sum file <<<"$entry"
        read -ra files <<<"$file"
        for file in "${files[@]}"; do
            if [ ! -s "$_FONTS_DIR/$file" ]; then
                missing+=("$entry")
                break
            fi
        done
    done
    if [ ${#missing[@]} -eq 0 ]; then
        echo "    Schon installiert."
        return 0
    fi

    tmp="$(mktemp -d)"
    for entry in "${missing[@]}"; do
        read -r name sum file <<<"$entry"
        read -ra files <<<"$file"
        echo "    $name"
        if _fonts_fetch "$name" "$sum" "$tmp" "${files[@]}"; then
            installed=1
        else
            failed+=("$name")
        fi
    done
    rm -rf "$tmp"

    if [ "$installed" -eq 1 ]; then
        fc-cache -f || true
    fi
    if [ ${#failed[@]} -gt 0 ]; then
        echo "    Nicht installiert: ${failed[*]} (install.sh später erneut ausführen)"
    fi
}
