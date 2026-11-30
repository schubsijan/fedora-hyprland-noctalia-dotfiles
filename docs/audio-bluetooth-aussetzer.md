# Audio- und Bluetooth-Aussetzer (November 2026)

Fehlersuche und Lösung für Aussetzer bei den Bluetooth-Kopfhörern (CMF Buds Pro 2) und am
internen Lautsprecher dieses Laptops.

**Kurzfassung:** Dahinter steckten **zwei unabhängige Probleme**, die von außen wie eines aussahen:

1. **Bluetooth:** Der Realtek-Kombichip **RTL8852** (WLAN + Bluetooth, Bluetooth-Teil per USB,
   ID `0bda:385a`) wird beim Aufwachen aus dem Standby zurückgesetzt. Danach setzt Bluetooth-Audio
   alle paar Sekunden kurz aus. Nach einem Kaltstart ist alles sauber.
   → **Fix:** `btusb` nach jedem Standby neu laden und USB-Autosuspend für den Chip abschalten.
2. **Interner Sound:** Der Intel-SOF-Treiber (`skl_hda_dsp_generic`) verträgt PipeWires
   Timer-Scheduling nicht. Der Puffer läuft etwa einmal pro Sekunde leer (Xrun).
   → **Fix:** WirePlumber-Regel mit IRQ-Scheduling und mehr Headroom.

Beide Fixes sind **gerätespezifisch** und greifen auf anderer Hardware nicht.

---

## Hardware und Software

| Komponente | Details |
|---|---|
| WLAN | Realtek RTL8852AE, PCIe, Treiber `rtw89_8852ae` |
| Bluetooth | Realtek RTL8852AU, USB `0bda:385a` am Port `3-10`, Treiber `btusb` + `btrtl`, Firmware `rtl8852au_fw.bin` (fw version `0x244f91b6`) |
| Sound | Intel SOF, Karte `skl_hda_dsp_generic`, Profil `HiFi` (Speaker, HDMI1-3) |
| Kopfhörer | CMF Buds Pro 2 (`2C:BE:EE:3D:6D:B0`), A2DP mit SBC, SBC-XQ oder AAC |
| System | Fedora 45, Kernel 7.3.4, bluez 5.88, PipeWire 1.6.11, WirePlumber 0.5.19 |

WLAN und Bluetooth sind **ein Chip mit gemeinsamer Antenne**. Das ist der Grund, warum WLAN als
Ursache lange plausibel war.

---

## Vorgeschichte: Verbindung bricht sofort ab (3.11.)

Die Buds verbanden sich nur kurz und trennten sich sofort wieder. Im Log von `bluetoothd` stand:

```
avdtp_connect_cb() connect to 2C:BE:EE:3D:6D:B0: Permission denied (13)
Hands-Free Voice gateway failed connect to 2C:BE:EE:3D:6D:B0: Connection refused (111)
```

`Permission denied` beim Audio-Kanal (AVDTP/A2DP) deutet auf eine **veraltete Kopplung** hin:
Die Buds kannten den Schlüssel des Laptops nicht mehr, etwa nach einem Reset oder einer
Neukopplung am Handy. Abhilfe war, das Gerät zu entfernen und neu zu koppeln
(`bluetoothctl remove …`, danach `pair`, `trust`, `connect`). Danach war die Verbindung stabil.
Mit den späteren Aussetzern hat das nichts zu tun.

---

## Problem: Aussetzer alle paar Sekunden (30.11.)

Die Buds waren verbunden, der Ton setzte aber regelmäßig für einen Moment aus. Zuerst gab es
zusätzlich vereinzelte komplette Abbrüche. WirePlumber meldete dazu:

```
spa.bluez5.sink.media: connection (…/sep1/fd0) terminated unexpectedly
spa.bluez5: Failure in Bluetooth audio transport …
```

### Erste Spur: der Bluetooth-Chip startet neu

Im Kernel-Log startete der Chip mehrfach neu und lud jedes Mal seine Firmware nach:

```
usb 3-10: reset full-speed USB device number 4 using xhci_hcd
Bluetooth: hci0: RTL: loading rtl_bt/rtl8852au_fw.bin
```

Einmal kam der Adapter sogar als `hci1` statt `hci0` zurück. Erste Vermutung war der
USB-Autosuspend (`btusb enable_autosuspend=Y`, `power/control=auto`). Den haben wir abgeschaltet.
Das ist sinnvoll, beseitigte die kurzen Aussetzer aber noch nicht.

---

## Was als Ursache ausgeschlossen wurde

Zur Messung diente `pw-top` mit der Spalte **ERR** (Xruns pro Node) während eines lokalen
Testtons. Der Ton lief also ohne Browser und ohne Netzwerk.

| Verdacht | Test | Ergebnis |
|---|---|---|
| **Kopplung kaputt** | `bluetoothctl info` | Gekoppelt, vertraut, verbunden: ok |
| **Codec** | SBC → AAC → SBC per `pactl set-card-profile` | Aussetzer mit jedem Codec |
| **WLAN stört Bluetooth (Coexistence)** | WLAN lief auf 5 GHz (Kanal 48). Powersave aus (`802-11-wireless.powersave 2`). Danach WLAN ganz aus | Aussetzer auch **ohne WLAN** |
| **Handy (Dual Connection/Multipoint)** | Handy aus, Bluetooth am Handy aus | Aussetzer bleiben |
| **Abstand / Körper dazwischen** | Buds direkt neben dem Laptop | Kein Einfluss |
| **PipeWire auf dem Bluetooth-Weg** | Testton auf `bluez_output…`, `pw-top` | `ERR 0`: PipeWire liefert sauber, die Pakete gehen erst **auf dem Funkweg** verloren |
| **Buds defekt** | Buds am Handy | Am Handy einwandfrei |
| **Kernel-Regression** | Vergleich mit früherer Nutzung | Mit demselben Kernel lief es schon fehlerfrei |
| **EasyEffects** | Lief als Standard-Ausgang (`easyeffects_sink`), beendet mit `easyeffects -q` | Xruns am Lautsprecher bleiben, also nicht die Ursache |
| **CPU-Last** | `pw-top` BUSY/WAIT, `uptime` | Last minimal, Verarbeitung ca. 10 µs pro Zyklus |

### Zwischenbefund: der Lautsprecher war auch betroffen

Ein Test mit einem 60-Hz-Ton von YouTube zeigte die Aussetzer **auch über den internen
Lautsprecher**. Der lokale Testton bestätigte das: Am Speaker-Sink stieg ERR um etwa einen Wert
pro Sekunde (506 → 512 in rund 5 s). Das war ein **eigenes Problem** im Soundtreiber
(siehe Fix 2). Nach dessen Behebung war der Lautsprecher sauber, die Buds setzten aber weiter aus.

---

## Ursache für Bluetooth: Zustand des Chips nach dem Standby

Ein Abgleich der Chip-Resets mit dem Standby ergab ein eindeutiges Muster. **Jeder Reset
passierte beim Aufwachen:**

```
21:10:36  usb 3-10: reset …     21:10:37  PM: suspend exit
21:28:28  usb 3-10: reset …     21:28:28  PM: suspend exit
21:44:00  usb 3-10: reset …     21:44:00  PM: suspend exit
02:21:40  usb 3-10: reset …     02:21:40  PM: suspend exit
03:00:15  usb 3-10: reset …     03:00:15  PM: suspend exit
```

Das erklärt auch, warum es „manchmal“ funktionierte: nämlich nach einem frischen Start und bis
zum ersten Standby.

**Bestätigung:** Rechner komplett heruntergefahren (nicht neu gestartet), kurz gewartet,
eingeschaltet. Danach waren **keine Aussetzer** mehr zu hören.

Vermutlich bringt der Reset beim Aufwachen den Bluetooth-Teil des Kombichips nicht wieder in
einen sauberen Zustand. Bei Kombichips liegt dabei auch die Abstimmung zwischen WLAN und
Bluetooth (Coexistence) im Chip. Das genaue Innenleben lässt sich ohne Firmware-Einblick nicht
belegen. Belegt ist: **Ein Neuladen des Treibers nach dem Aufwachen stellt den Zustand wie nach
einem Kaltstart her**, und damit sind die Aussetzer weg.

---

## Die Fixes und wo sie in den Dotfiles liegen

### Fix 1a: `btusb` nach dem Standby neu laden

**Datei:** [`system/etc/systemd/system/bt-resume-fix.service`](../system/etc/systemd/system/bt-resume-fix.service)

- Systemd-Unit vom Typ `oneshot`, hängt an `suspend.target`, `hibernate.target`,
  `hybrid-sleep.target` und `suspend-then-hibernate.target`. Sie läuft also nach jedem Aufwachen.
- Ablauf: 2 s warten, dann `modprobe -r btusb btrtl`, 1 s warten, dann `modprobe btusb`.
  Die Buds verbinden sich danach von selbst neu.
- `ExecCondition` sucht unter `/sys/bus/usb/devices/*` nach der USB-ID `0bda:385a`. Fehlt der
  Chip (andere Hardware), wird die Unit übersprungen. Das `$` ist dort als `$$` geschrieben,
  sonst würde systemd es als eigene Variable auflösen.

**Aktivierung:**
- [`system/etc/systemd/system-preset/10-dotfiles.preset`](../system/etc/systemd/system-preset/10-dotfiles.preset):
  Zeile `enable bt-resume-fix.service`.
- [`install/lib/system.sh`](../install/lib/system.sh), `_system_hook_systemd`: Lädt bei Änderungen
  die Units neu (`daemon-reload`). Außerdem ruft der Hook bei **jedem** Lauf von `install.sh` für
  jede noch nicht aktive eigene Unit unter `system/etc/systemd/system/*.service` den Befehl
  `systemctl preset` auf.
  **Achtung:** Jede eigene Unit braucht eine `enable`-Zeile im Preset. Sonst greift Fedoras
  `disable *` (`/usr/lib/systemd/system-preset/99-default-disable.preset`), und `preset` schaltet
  die Unit ab.

### Fix 1b: kein USB-Autosuspend für den Bluetooth-Chip

**Datei:** [`system/etc/modprobe.d/btusb-no-autosuspend.conf`](../system/etc/modprobe.d/btusb-no-autosuspend.conf)

```
options btusb enable_autosuspend=0
```

Gilt ab dem nächsten Laden von `btusb`, also nach einem Neustart oder spätestens nach dem
nächsten Standby durch Fix 1a. Die Option beseitigt die kurzen Aussetzer nicht allein. Sie
verhindert aber, dass der Chip im Betrieb einschläft und sich dabei ebenfalls aufhängt.

### Fix 2: Xruns am internen Sound

**Datei:** [`home/wireplumber/.config/wireplumber/wireplumber.conf.d/51-alsa-headroom.conf`](../home/wireplumber/.config/wireplumber/wireplumber.conf.d/51-alsa-headroom.conf)
(stow-Paket `wireplumber`, verlinkt nach `~/.config/wireplumber/wireplumber.conf.d/`)

Die Regel gilt für alle Ausgänge, deren Name `skl_hda_dsp_generic` enthält:

| Einstellung | Wert | Zweck |
|---|---|---|
| `api.alsa.disable-tsched` | `true` | Interrupts der Soundkarte statt PipeWires Timer. **Das war der entscheidende Schalter.** |
| `api.alsa.period-size` | `1024` | Feste Periodengröße für das IRQ-Scheduling |
| `api.alsa.headroom` | `1024` | Zusätzlicher Sicherheitspuffer. Allein hat er **nicht** gereicht (ERR stieg weiter, nur langsamer) |
| `session.suspend-timeout-seconds` | `0` | Ausgang nicht schlafen legen, verhindert Knacken beim Wiederanlaufen |

Messwerte am Speaker-Sink beim Testton:

| Zustand | ERR in ca. 10 s |
|---|---|
| Ausgangszustand | +6 bis +7 |
| ohne EasyEffects | +6 |
| nur `headroom = 1024` | +4 |
| `disable-tsched` + `period-size` + `headroom` | **0** |

---

## Prüfen und Wiederholen

**Testton erzeugen** (60 s, 440 Hz):

```bash
python3 -c "
import wave,struct,math
w=wave.open('$HOME/testton-440hz.wav','wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000)
w.writeframes(b''.join(struct.pack('<hh',v,v) for v in (int(6000*math.sin(2*math.pi*440*i/48000)) for i in range(48000*60))))"
```

**Abspielen und messen:**

```bash
pw-play --target <sink-name> ~/testton-440hz.wav &   # Sinks: pactl list short sinks
pw-top -b -n 6 | grep '^R'                           # Spalte ERR darf nicht steigen
```

**Zustand prüfen:**

```bash
systemctl is-enabled bt-resume-fix.service                  # enabled
journalctl -b -u bt-resume-fix.service                      # "Finished …" nach jedem Aufwachen
cat /sys/bus/usb/devices/3-10/power/control                 # on
journalctl -b -k | grep -E 'usb 3-10: reset|suspend exit'   # Resets fallen auf "suspend exit"
pw-dump | grep '"api.alsa.disable-tsched": true'            # Fix 2 aktiv
```

Fehlt die Ursache für einen neuen Abbruch, helfen diese Logs:
`journalctl -b -u bluetooth` (bluez), `journalctl --user -b -u wireplumber -u pipewire` und
für den Funkverkehr selbst `sudo btmon`.

---

## Rückgängig machen

```bash
# Fix 1a
sudo systemctl disable bt-resume-fix.service
sudo rm /etc/systemd/system/bt-resume-fix.service && sudo systemctl daemon-reload
# Fix 1b
sudo rm /etc/modprobe.d/btusb-no-autosuspend.conf
# Fix 2
rm ~/.config/wireplumber/wireplumber.conf.d/51-alsa-headroom.conf && systemctl --user restart wireplumber
```

Danach die Dateien auch im Repo löschen, sonst legt `install.sh` sie wieder an. Beim
Rückgängigmachen von Fix 1a außerdem die `enable`-Zeile aus dem Preset entfernen.

## Falls die Bluetooth-Aussetzer wiederkommen

- Prüfen, ob `bt-resume-fix.service` nach dem Aufwachen gelaufen ist (siehe oben).
- Reicht das Neuladen von `btusb` nicht mehr, kann die Unit zusätzlich den WLAN-Treiber neu laden
  (`modprobe -r rtw89_8852ae && modprobe rtw89_8852ae`). Das WLAN ist dabei kurz weg.
- Dauerhafte Alternative: ein externer USB-Bluetooth-Stick mit eigener Antenne. Dann den
  internen Bluetooth-Teil abschalten.
