# Sperrbildschirm hängt nach dem Aufklappen etwa 5 Sekunden

## Problem

Nach dem Aufklappen zeigt der Sperrbildschirm kurz die alte Uhrzeit und nimmt kein Passwort an.

## Diagnose (28.12.2026, Kernel 7.3.9, HP Pavilion x360 15-er0xxx, BIOS F.16)

- Journal: `PM: resume devices took 5.3 seconds` bei allen 212 Aufwachvorgängen, auch mit älteren Kerneln.
  Solange sind alle Programme eingefroren. Noctalia und Hyprland sind nicht beteiligt.
- `echo 1 | sudo tee /sys/power/pm_print_times` (gilt bis zum Neustart), einmal Standby, dann
  `journalctl -k -b | grep "usecs"`: `mtd mtd0: mtd_cls_resume returned 0 after 5000018 usecs`.
  Alle anderen Geräte lagen unter 0,3 s.

## Ursache

`mtd0` ist der Flash-Chip mit dem BIOS (`spi_intel_pci` → `spi_nor` → `mtd`). Sein Resume dauert
exakt 5 s, vermutlich ein Timeout beim Warten auf den Chip (nicht weiter untersucht).

## Fix

`system/etc/modprobe.d/10-no-spi-intel.conf` verhindert das automatische Laden von `spi_intel_pci`.
Wirkt ab dem nächsten Neustart, sofort mit `sudo modprobe -r spi_intel_pci`.

Nebenwirkung: `/dev/mtd0` fehlt, Werkzeuge wie flashrom oder fwupd können den Chip darüber nicht
lesen. Bei Bedarf: `sudo modprobe spi_intel_pci`.

Prüfen: `journalctl -k -b | grep "resume devices took"` sollte deutlich unter 1 s liegen.
