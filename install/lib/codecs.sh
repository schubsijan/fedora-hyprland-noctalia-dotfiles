# install/lib/codecs.sh – Hardware-Videoencoding (H264/HEVC) über VA-API freischalten
# Wird von install.sh per "source" geladen:
#   codecs_install   RPM Fusion aktivieren, ffmpeg-free gegen volles ffmpeg tauschen und
#                    den VA-API-Treiber passend zur GPU installieren (Intel oder AMD)
#
# Hintergrund: Fedora liefert Mesa/ffmpeg ohne H264/HEVC (Patente) und keinen Intel-VA-API-Treiber
# mit Encoder. Ohne das bricht gpu-screen-recorder (Noctalia-Plugin noctalia/screen_recorder) nach
# ein paar Sekunden ab: "selected video codec h264 is not supported by your hardware".
# Prüfen: vainfo | grep VAEntrypointEncSlice   (muss H264/HEVC-Profile zeigen)

source "$(dirname "${BASH_SOURCE[0]}")/hardware.sh"

codecs_install() {
    local fedora
    fedora="$(rpm -E %fedora)"

    if ! rpm -q rpmfusion-free-release rpmfusion-nonfree-release >/dev/null 2>&1; then
        echo "    RPM Fusion (free + nonfree) aktivieren"
        sudo dnf install -y \
            "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$fedora.noarch.rpm" \
            "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$fedora.noarch.rpm"
    fi

    if rpm -q ffmpeg-free >/dev/null 2>&1; then
        echo "    ffmpeg-free -> ffmpeg (RPM Fusion, mit allen Codecs)"
        sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing
    fi

    # Intel (Broadwell und neuer, hier Tiger Lake / Iris Xe): VA-API-Treiber mit Encoder aus RPM Fusion nonfree
    if hw_is intel-gpu; then
        sudo dnf install -y intel-media-driver libva-utils
    fi

    # AMD: Mesa-Treiber mit H264/HEVC. Kein Abbruch bei Fehler: RPM Fusion hängt Fedoras Mesa manchmal
    # ein paar Tage hinterher, dann lässt sich das Paket vorübergehend nicht installieren.
    if hw_is amd-gpu; then
        sudo dnf install -y mesa-va-drivers-freeworld libva-utils ||
            echo "    AMD-Codecs nicht installiert, später install.sh erneut ausführen" >&2
    fi
}
