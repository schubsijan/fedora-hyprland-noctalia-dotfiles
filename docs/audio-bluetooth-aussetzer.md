# Audio- und Bluetooth-Aussetzer (November/Dezember 2026)

Fehlersuche zu Aussetzern bei den Bluetooth-Kopfhörern (CMF Buds Pro 2) und am internen
Lautsprecher dieses Laptops.

**Stand:** Zwei unabhängige Probleme, die von außen wie eines aussahen.

| Problem | Ursache | Status |
|---|---|---|
| **Interner Lautsprecher** setzt ca. jede Sekunde aus | Intel-SOF-Treiber (`skl_hda_dsp_generic`) verträgt PipeWires Timer-Scheduling nicht (Xruns) | **Gelöst**, Fix im Repo (siehe unten) |
| **Bluetooth-Buds** setzen alle paar Sekunden kurz aus, nur an diesem Laptop | WLAN/Bluetooth-Abstimmung (Coexistence) in der Firmware des Realtek-Kombichips **RTL8852**, im Zusammenspiel mit genau diesen Buds | **Ungelöst.** Per Software nicht behebbar, Plan: USB-Bluetooth-Stick |

Ein Muster bei Bluetooth: **Direkt nach einem Neustart ist der Ton sauber.** Irgendwann, meist
nach einem Aufwachen aus dem Standby, kommen die Aussetzer und bleiben bis zum nächsten Neustart.
Aber nicht jedes Aufwachen löst sie aus. Kurze und stundenlange Standby-Phasen gingen gut wie
schlecht. Bis der Stick da ist, gilt also: **Aussetzer → neu starten.**

---

## Hardware und Software

| Komponente | Details |
|---|---|
| WLAN | Realtek RTL8852AE, PCIe `0000:02:00.0`, Treiber `rtw89_8852ae` (+ `rtw89_pci`, `rtw89_core`), Firmware `rtw8852a_fw-1.bin` 0.13.36.2 |
| Bluetooth | Realtek RTL8852AU, USB `0bda:385a` an Port `3-10`, Treiber `btusb` + `btrtl`, Firmware `rtl8852au_fw.bin` (fw version `0x244f91b6`) |
| Firmware-Paket | `realtek-firmware-20261019` (aktuell) |
| Sound | Intel SOF, Karte `skl_hda_dsp_generic`, Profil `HiFi` (Speaker, HDMI1-3) |
| Kopfhörer | CMF Buds Pro 2 (`2C:BE:EE:3D:6D:B0`), A2DP mit SBC, SBC-XQ oder AAC, Firmware aktuell |
| System | Fedora 45, Kernel 7.3.4, bluez 5.88, PipeWire 1.6.11, WirePlumber 0.5.19 |

WLAN und Bluetooth sind **ein Chip mit gemeinsamer Antenne**. Die Firmware im Chip teilt die
Funkzeit zwischen beiden auf. Wie sie das gerade tut, ist von außen nicht sichtbar: Die
Statusseite `btc_info` im debugfs von `rtw89` gibt es im Fedora-Kernel nicht.

---

## Fix: Xruns am internen Lautsprecher (gelöst)

**Datei:** [`home/wireplumber/.config/wireplumber/wireplumber.conf.d/51-alsa-headroom.conf`](../home/wireplumber/.config/wireplumber/wireplumber.conf.d/51-alsa-headroom.conf)
(stow-Paket `wireplumber`, verlinkt nach `~/.config/wireplumber/wireplumber.conf.d/`)

Die Regel gilt nur für Ausgänge, deren Name `skl_hda_dsp_generic` enthält. Auf anderer Hardware
greift sie nicht.

| Einstellung | Wert | Zweck |
|---|---|---|
| `api.alsa.disable-tsched` | `true` | Interrupts der Soundkarte statt PipeWires Timer. **Das war der entscheidende Schalter.** |
| `api.alsa.period-size` | `1024` | Feste Periodengröße für das IRQ-Scheduling |
| `api.alsa.headroom` | `1024` | Zusätzlicher Sicherheitspuffer. Allein hat er **nicht** gereicht |
| `session.suspend-timeout-seconds` | `0` | Ausgang nicht schlafen legen, verhindert Knacken beim Wiederanlaufen |

Messwerte am Speaker-Sink beim Testton (Spalte ERR in `pw-top`):

| Zustand | ERR in ca. 10 s |
|---|---|
| Ausgangszustand | +6 bis +7 |
| ohne EasyEffects | +6 |
| nur `headroom = 1024` | +4 |
| `disable-tsched` + `period-size` + `headroom` | **0** |

Gefunden wurde das, weil ein Test mit einem YouTube-Ton über den Lautsprecher dieselben
Aussetzer zeigte wie die Buds. Es war aber ein eigenes Problem. Nach dem Fix war der
Lautsprecher sauber, die Buds nicht.

---

## Bluetooth: was nachgewiesen ist

Alle Messungen liefen mit einem lokalen Testton (kein Browser, kein Netz), **während die
Aussetzer zu hören waren**:

| Ebene | Methode | Ergebnis |
|---|---|---|
| PipeWire | `pw-top`, ERR am `bluez_output` | 0 |
| Sendepuffer | WirePlumber-Debuglog (`wpctl set-log-level "2,spa.bluez5*:5"`) | Puffer nie mehr als 1 Paket, keine Fehler |
| HCI (Schnittstelle zum Chip) | `sudo btmon` | Jedes Paket bestätigt. Kein Flush, kein Sniff, kein Rollenwechsel |
| Sende-Tempo | Zeitstempel aus btmon | 47.999–48.000 Hz, Schwankung < 0,5 ms |
| Ton-Inhalt | SBC aus dem btmon-Mitschnitt extrahiert, mit `ffmpeg -f sbc` dekodiert | Lückenloser Sinus, keine Lücken in RTP-Sequenz oder -Zeitstempeln |
| Chip-Zähler | HCI-Befehle direkt an den Chip (Raw-Socket, siehe unten) | Flush Timeout unendlich, **Failed Contact Counter 0** |

**Der Laptop liefert also nachweislich einwandfreien Ton an den Chip, und der Chip meldet jedes
Paket als zugestellt.** Die Aussetzer entstehen dahinter, auf dem Funkweg oder in den Buds.
Beides lässt sich vom Rechner aus nicht beobachten.

### Der einzige messbare Unterschied zwischen gut und schlecht

Vergleich zweier btmon-Mitschnitte (je 20 s Testton):

| | gut (2 min nach Neustart) | schlecht (nach Aufwachen) |
|---|---|---|
| Zeit bis zur Bestätigung, Mittel | 9,7 ms | 6,8 ms |
| Bestätigung nach 10–50 ms | 316 Pakete (30 %) | 42 Pakete (4 %) |
| Bestätigung nach > 50 ms | 6 | 1 (Stream-Start) |

Im **guten** Zustand dauern Bestätigungen öfter länger. Im **schlechten** Zustand meldet der
Chip fast alles sofort als zugestellt. Wahrscheinlich teilt die Firmware die Funkzeit in beiden
Zuständen anders auf. Warum der schlechte Zustand Aussetzer erzeugt, obwohl alles bestätigt
wird, ließ sich nicht klären.

Folgende Werte waren in **beiden** Zuständen gleich, sind also nicht der Unterschied:

| Wert | gut und schlecht |
|---|---|
| AFH-Kanäle | 20 von 79 genutzt (das 2,4-GHz-Band ist in der Umgebung voll) |
| Flush Timeout | unendlich |
| Failed Contact Counter | 0 |
| Link Policy | `0x000f` |
| Link Quality | 0 (meldet der Realtek-Chip offenbar nicht) |
| Allgemeiner Zustand | WLAN-Verbindung, CPU, Prozesse ohne auffällige Unterschiede |

### Bekanntes Problem

Ein Bericht auf der Kernel-Mailingliste beschreibt dasselbe Bild: Gleicher Chip (RTL8852AE),
Bluetooth-Audio setzt ständig aus, **aber nur bei bestimmten Kopfhörern**, andere Geräte laufen
sauber. Der Realtek-Entwickler verweist auf die Coexistence-Firmware und hat Logs angefordert.
Eine öffentliche Lösung gibt es nicht.
[LKML: Realtek 8852AE Bluetooth audio issues while using WiFi](https://lkml.rescloud.iu.edu/2302.1/06224.html),
[Antwort von Realtek](https://lkml.rescloud.iu.edu/2302.1/06429.html).
Ähnlich beim Schwesterchip: [Fedora-Bug 2349675 (RTL8852CE)](https://bugzilla.redhat.com/show_bug.cgi?id=2349675).

---

## Bluetooth: was getestet wurde und nicht geholfen hat

Mehrere Male sah ein Versuch erst nach einer Lösung aus, weil zufällig gerade ein Neustart
dazwischen lag. Das war jedes Mal Zufall: **Nach einem Neustart ist es ohnehin erst einmal
sauber.** Ein Fix gilt erst dann als bestätigt, wenn er auch nach mehreren Standby-Phasen hält.

| Versuch | Ergebnis |
|---|---|
| Kopplung erneuert (3.11., Verbindung brach sofort ab: `avdtp … Permission denied`) | Hat das damalige Verbindungsproblem gelöst, nicht die Aussetzer |
| USB-Autosuspend für `btusb` aus (`options btusb enable_autosuspend=0`) | Keine Wirkung |
| Nach jedem Standby `btusb` neu laden (`bt-resume-fix.service`) | Keine Wirkung. Der Chip läuft mit der alten Firmware weiter (`hci_rev=244f`), wird also nicht zurückgesetzt |
| WLAN- und PCIe-Stromsparen des Chips aus (`rtw89_core disable_ps_mode=Y`, `rtw89_pci disable_aspm_l1=Y disable_aspm_l1ss=Y disable_clkreq=Y`) | Sah erst nach Lösung aus, nach dem nächsten Standby kamen die Aussetzer wieder |
| WLAN-Treiber neu laden (Reihenfolge wie beim Booten) | Keine Wirkung |
| Echter Chip-Reset ohne Neustart: beide Treiber raus, USB-Port des BT-Teils stromlos (`usb3-port10/disable`), WLAN-Teil per ACPI zurücksetzen (`reset_method acpi`), dann erst BT und dann WLAN laden | Keine Wirkung, obwohl der BT-Teil nachweislich frisch aus dem ROM startete (`hci_rev=000a`) |
| Codec: SBC, SBC-XQ, AAC | Aussetzer bei allen |
| Abtastrate 48 kHz und 44,1 kHz (`bluez5.default.rate = 44100`) | Aussetzer bei allen |
| WLAN auf 5 GHz, WLAN-Powersave aus (NetworkManager), WLAN ganz aus | Keine Wirkung |
| Handy aus / Handy gleichzeitig verbunden / Dual Connection in Nothing X aus | Keine Wirkung |
| Logitech-Lightspeed-Empfänger (2,4 GHz) abgezogen | Keine Wirkung |
| Abstand, ein oder zwei Ohrhörer | Keine Wirkung |
| EasyEffects beendet | Keine Wirkung (war nur für den Lautsprecher verdächtig) |
| Buds-Firmware | aktuell |

Keiner dieser Versuche ist im Repo. Wer die Dateien aus älteren Commits noch im System hat
(`/etc/modprobe.d/btusb-no-autosuspend.conf`, `/etc/modprobe.d/rtw89-no-powersave.conf`,
`/etc/systemd/system/bt-resume-fix.service`), kann sie löschen.

---

## Werkzeuge

**Testton erzeugen** (60 s, 440 Hz):

```bash
python3 -c "
import wave,struct,math
w=wave.open('$HOME/testton-440hz.wav','wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000)
w.writeframes(b''.join(struct.pack('<hh',v,v) for v in (int(6000*math.sin(2*math.pi*440*i/48000)) for i in range(48000*60))))"
```

**Abspielen und PipeWire prüfen:**

```bash
pw-play --target <sink-name> ~/testton-440hz.wav &   # Sinks: pactl list short sinks
pw-top -b -n 6 | grep '^R'                           # Spalte ERR darf nicht steigen
```

**Bluetooth tiefer:**

```bash
journalctl -b -u bluetooth                       # bluez
journalctl --user -b -u wireplumber -u pipewire  # PipeWire/WirePlumber
wpctl set-log-level "2,spa.bluez5*:5"            # Debuglog der BT-Ausgabe an …
wpctl set-log-level 2                            # … und wieder aus
sudo timeout 30 btmon > ~/btmon.txt              # HCI-Mitschnitt mit Paketinhalt
```

**Werte direkt vom Chip:** per Raw-HCI-Socket (`AF_BLUETOOTH`, `BTPROTO_HCI`, als root) die
Befehle Read Automatic Flush Timeout (`0x0C27`), Read Failed Contact Counter (`0x1401`),
Read Link Quality (`0x1403`), Read RSSI (`0x1405`), Read AFH Channel Map (`0x1406`) und
Read Link Policy (`0x080C`) für das Connection-Handle der Buds (aus btmon, meist 1).
Achtung: Der `HCI_FILTER`-Sockopt erwartet 16 Bytes (`struct hci_filter` mit Padding), mit
14 Bytes kommt `EINVAL`.

## Nächster Schritt

USB-Bluetooth-Stick ohne Realtek-Chip (z.B. Intel oder CSR8510) testen. Laufen die Buds damit
sauber, den internen Bluetooth-Teil abschalten und diese Doku abschließen. Setzen sie auch mit
dem Stick aus, liegt es an den Buds im Zusammenspiel mit Linux und nicht am Chip.
