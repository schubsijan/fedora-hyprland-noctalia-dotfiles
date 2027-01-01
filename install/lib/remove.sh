# Vorinstallierte Pakete aus install/remove.txt entfernen (Format und Hinweise stehen dort).

_REMOVE_LIST="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/remove.txt"
source "$(dirname "${BASH_SOURCE[0]}")/hardware.sh"

remove_preinstalled() {
    local pkg pkgs=()
    while read -r pkg; do
        if rpm -q "$pkg" >/dev/null 2>&1; then
            pkgs+=("$pkg")
        fi
    done < <(hw_packages "$_REMOVE_LIST")

    if [ ${#pkgs[@]} -eq 0 ]; then
        echo "    nichts zu entfernen"
        return 0
    fi
    echo "    ${pkgs[*]}"
    # Kein Abbruch der ganzen Installation, wenn dnf sich weigert (z.B. geschütztes Paket)
    sudo dnf remove -y "${pkgs[@]}" || echo "    Entfernen fehlgeschlagen, weiter ohne" >&2
}
