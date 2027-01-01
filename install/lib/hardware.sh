# install/lib/hardware.sh – Hardware erkennen, damit gerätespezifische Teile nur dort landen, wo sie hingehören
# Wird von install.sh und den anderen lib-Dateien per "source" geladen:
#   hw_is <bedingung>         Exit 0, wenn die Bedingung auf diesem Rechner zutrifft
#   hw_path_wanted <pfad>     Exit 1, wenn install/hardware.txt den Repo-Pfad hier ausschließt
#   hw_packages <liste>       Paketnamen aus packages.txt/remove.txt, deren Bedingung zutrifft
#
# Liest nur /sys und /proc, braucht also keine Pakete (lspci fehlt auf Minimalinstallationen evtl.).

_HW_LIST="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/hardware.txt"
_HW_ROOT="${HW_ROOT:-}" # nur für Tests: Verzeichnis mit nachgebautem /sys und /proc

# $1: PCI-Klasse (Präfix), $2: Hersteller-ID
_hw_pci() {
    local dev class vendor
    for dev in "$_HW_ROOT"/sys/bus/pci/devices/*; do
        [ -r "$dev/class" ] && [ -r "$dev/vendor" ] || continue
        read -r class <"$dev/class"
        read -r vendor <"$dev/vendor"
        [[ "$class" == "$1"* && "$vendor" == "$2" ]] && return 0
    done
    return 1
}

# Neue Bedingung? Hier eine Zeile ergänzen. "!" davor kehrt jede Bedingung um.
hw_is() {
    local product=""
    case "$1" in
        !*) ! hw_is "${1#!}" ;;
        intel) grep -qs GenuineIntel "$_HW_ROOT/proc/cpuinfo" ;;
        intel-gpu) _hw_pci 0x03 0x8086 ;;
        amd-gpu) _hw_pci 0x03 0x1002 ;;
        intel-wlan) _hw_pci 0x0280 0x8086 ;;
        hp-x360) # der Laptop, für den diese Dotfiles entstanden sind
            read -r product 2>/dev/null <"$_HW_ROOT/sys/class/dmi/id/product_name" || true
            [[ "$product" == "HP Pavilion x360 Convertible 15-er0"* ]]
            ;;
        *)
            echo "    Unbekannte Hardware-Bedingung: $1" >&2
            return 1
            ;;
    esac
}

# $1: Pfad relativ zum Repo (z.B. home/wireplumber). Nicht gelistete Pfade gelten überall.
hw_path_wanted() {
    local path cond
    while read -r path cond _; do
        [[ -z "$path" || "$path" == \#* ]] && continue
        if [ "$path" = "$1" ]; then
            hw_is "$cond"
            return
        fi
    done <"$_HW_LIST"
    return 0
}

# $1: Liste im Format "<paket> [nur:<bedingung>]"
hw_packages() {
    local pkg cond
    while read -r pkg cond _; do
        [[ -z "$pkg" || "$pkg" == \#* ]] && continue
        if [[ "$cond" == nur:* ]] && ! hw_is "${cond#nur:}"; then
            continue
        fi
        echo "$pkg"
    done <"$1"
}
