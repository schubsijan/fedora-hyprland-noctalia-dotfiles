# Kontext für Claude

Persönliche Dotfiles: **Fedora 44 + Hyprland (0.56, Lua-Config) + Noctalia Shell**.
Basis ist minimaDots (Hyprland, Noctalia, greetd); dieses Repo liegt obendrauf.
Kommunikation mit dem User auf **Deutsch**, Kommentare in Configs ebenfalls auf Deutsch.

## Deployment

- Repo-Pfad: `~/fedora-hyprland-noctalia-dotfiles`. Bisher **kein git-Repo initialisiert**.
- Struktur: `home/<programm>/` = ein **stow-Paket pro Programm**, das `$HOME` spiegelt
  (z.B. `home/hypr/.config/hypr/…`, `home/noctalia/.local/state/noctalia/…`, `home/bin/.local/bin/…`).
  `install.sh` verlinkt alle Pakete mit **einem** `stow --no-folding --dir=home --target=$HOME` (einzelne
  Datei-Symlinks, keine Verzeichnis-Symlinks). Neues Programm = neuer Ordner unter `home/`, install.sh bleibt unverändert.
- **Neue Datei angelegt → Symlink muss existieren**, sonst bricht z.B. ein `require`. Am einfachsten
  `stow --no-folding -d ~/fedora-hyprland-noctalia-dotfiles/home -t ~ <paket>` (oder `./install.sh` erneut laufen lassen).
- Ausnahme `wallpapers/`: `~/Pictures/Wallpapers` ist ein **Verzeichnis-Symlink** (von install.sh per `ln`, nicht stow),
  neue Bilder landen also automatisch im Repo. Nicht durch `backup_conflicts` schicken, das würde die Bilder umbenennen.
- `system/` spiegelt `/` (z.B. `system/etc/dnf/...`) und wird von `install/lib/system.sh` per `sudo install`
  **kopiert** (nicht verlinkt) – nach Änderungen erneut kopieren. Braucht ein Bereich danach eine Aktion
  (udev neu laden, initramfs bauen), dort in `SYSTEM_HOOKS` eintragen statt install.sh zu erweitern.
- **Gerätespezifisches** nie ungeprüft für alle installieren: Dateien unter `system/` und ganze stow-Pakete in `install/hardware.txt`
  eintragen, Pakete in `packages.txt`/`remove.txt` mit `nur:<bedingung>`. Bedingungen (`intel`, `amd-gpu`, `hp-x360`, …) stehen in
  `install/lib/hardware.sh`. In Lua-Configs direkt `/sys` lesen (Beispiel: Touchscreen in `hyprland.lua`, NVIDIA in `startup.lua`).
- Absolute Home-Pfade (`/home/schubsi/…`, z.B. in Noctalia-`settings.toml`) dürfen im Repo stehen:
  `install/lib/homepaths.sh` ersetzt sie vor dem stow-Lauf durch das `$HOME` des installierenden Benutzers.
  In Configs trotzdem `~`/`$HOME` bevorzugen, wo das Programm es versteht.
- `docs/`: ausführliche Notizen zu Fehlersuchen (Problem, ausgeschlossene Ursachen, Fix, Ort im Repo).
- `install/` enthält nur, was install.sh braucht: `packages.txt` (Pflicht), `remove.txt` (vorinstallierte Pakete, die `lib/remove.sh` entfernt), `optional.txt`, `optional/<name>.sh`, `hardware.txt`, `lib/`.
- `*.bak.<timestamp>` in `~/.config/hypr` sind alte Backups von install.sh, nicht anfassen.

## Hyprland-Config (`home/hypr/.config/hypr/`)

Hyprland nutzt die **neue Lua-Config** (`hyprland.lua`), keine `hyprland.conf`-Syntax.
- API-Referenz/Stubs: `/usr/share/hypr/stubs/hl.meta.lua`, Beispiel: `/usr/share/hypr/hyprland.lua`.
  Dispatcher-Argumente notfalls per `strings $(which Hyprland) | grep "hl.window.move"` o.ä. finden.
- Wichtige API: `hl.bind(key, dispatcher_or_function, { description = ... })`, `hl.dsp.*`
  (`window`, `group`, `workspace`, `focus`, `layout`, `exec_cmd`), `hl.config({...})`,
  `hl.window_rule`, `hl.workspace_rule`, `hl.get_active_window()`, `hl.dispatch(...)`.
- `description` in Binds ist Pflicht-Stil — speist das Noctalia-Cheatsheet.
- Modular aufgeteilt, ein Thema pro Datei:
  - `hyprland.lua` – lädt Module via `require`; neue Module **sowohl** in die
    `package.loaded`-Reset-Liste **als auch** als `require(...)` eintragen.
  - `keybind.lua` – allgemeine Binds (Apps, Fokus HJKL, Resize Pfeile, Workspaces, Media)
  - `volumeswipe.lua` – Touchpad: 3 Finger hoch/runter = Lautstärke (Empfindlichkeit im Dateikopf)
  - `scrolling.lua` – Scrolling/dwindle-Layout-Umschaltung (SUPER+U), colresize (SUPER+R)
  - `gaps.lua` – Gaps des aktiven Workspace umschalten (SUPER+Rücktaste)
  - `grouping.lua` – Gruppen (SUPER+W/A/S/D gruppieren, N/P navigieren, Ü auflösen)
  - `minecraft.lua` – dreht die F-Tastenreihe um, solange Minecraft fokussiert ist (Messwerte im Dateikopf)
  - `windowrules.lua`, `startup.lua` (env + exec_once), `inputs.lua` (Layout `de`),
    `monitors.lua`, `animations.lua`, `themes/theme.lua`
  - `noctalia.lua` – **von Noctalia generiert** (Farben), nicht manuell editieren.
  - `Scripts/` – Shell-Helfer (Screenshots via satty/hyprshot, Workspace etc.)
- Stil: `mainMod = "SUPER"`, Keys als `("%s + X"):format(mainMod)`, Tabs/4 Spaces gemischt
  (bestehenden Stil der jeweiligen Datei übernehmen).
- Vor neuen Binds **auf Konflikte prüfen** (`grep -n "hl.bind" home/hypr/.config/hypr/*.lua`) und
  Konflikte dem User melden. Umlaute als xkb-Keysym (`udiaeresis`, `odiaeresis`, …).
- Nach Änderungen testen: `hyprctl reload && hyprctl configerrors`, Binds prüfen mit `hyprctl binds -j`.

## Weitere Komponenten

- **Noctalia** ist Bar, Launcher, Notification-Daemon (kein swaync) — Steuerung via
  `noctalia msg ...` (z.B. `panel-toggle launcher`, `notification-show '...'`, `volume-up 5%`).
  Aktive Settings: `home/noctalia/.local/state/noctalia/settings.toml` (hat Vorrang). Noctalia führt zusätzlich **alle** `*.toml` aus
  `~/.config/noctalia/` zusammen, also auch `noctalia-full-config.toml` und `zennotes-template.toml`.
- **ZenNotes-Theme:** eigenes Noctalia-Template (`home/noctalia/.config/noctalia/zennotes-template.toml`, Vorlage in
  `templates/` daneben) erzeugt `~/.config/zennotes/themes/noctalia/theme.css` (nicht im Repo).
- Terminal **kitty**, Shell **fish** + **starship**, Browser **LibreWolf** (`librewolf.desktop`; Helium nur noch für Webapps, `webapp-install`), Dateimanager **Luciole**
  (`luciole-git` aus COPR `lionheartp/Hyprland`; Thunar kommt über minimaDots und wird per `install/remove.txt` entfernt).
- **Luciole** (`home/luciole/`): `settings.toml` schreibt die GUI selbst, der stow-Symlink bleibt dabei erhalten. `colors.toml`
  erzeugt Noctalia (nicht im Repo). Die D-Bus-Datei `org.freedesktop.FileManager1.service` gibt Luciole Vorrang vor Thunar
  bei „Im Ordner anzeigen“. Bekannter Fehler (1.3.0, d664822): Spaltenansicht (`view_mode = "miller"`) + Start mit Pfad
  (wie SUPER+E) zeigt nichts an, daher Listenansicht.
- **Dateiauswahl-Dialog** (Hochladen/Speichern): Luciole über `home/xdg/.config/xdg-desktop-portal/hyprland-portals.conf` (ersetzt die
  Systemdatei komplett). LibreWolf nutzt das Portal nur mit `widget.use-xdg-desktop-portal.file-picker = 1`
  (`home/librewolf/…/librewolf.overrides.cfg`). Nach Änderungen `systemctl --user restart xdg-desktop-portal` und Browser neu starten.
- **Standard-Programme:** `home/xdg/.config/hyprland-mimeapps.list` (desktop-spezifisch, Vorrang vor `mimeapps.list`).
  Tools/GUI schreiben nur in `~/.config/mimeapps.list` (lokal, nicht im Repo) – dauerhafte Defaults daher in der Hyprland-Datei pflegen.
- Offene Aufgaben: `TODO.md` (abhaken wenn erledigt).
- Autologin: `install/lib/autologin.sh` fragt in install.sh nach (nur auf verschlüsselten Systemen), `greetd-autologin` (`home/bin/`)
  schreibt `/etc/greetd/config.toml`. Der `login`-Schlüsselbund hat dann kein Passwort; vorhandene nie überschreiben.
  Außerdem `/etc/pam.d/greetd` ohne `auth pam_gnome_keyring`, sonst verschlüsselt ein Greeter-Login mit Passwort
  den Schlüsselbund wieder (`docs/keyring-passwort-nach-autologin.md`).
- `lid-awake` (`home/bin/`, Eintrag im pkg-menu): schaltet per sudo `/etc/systemd/logind.conf.d/50-lid-awake.conf`
  (Zuklappen ignorieren) an/aus und lädt logind neu. Bewusst nicht in `system/`, da Laufzeit-Zustand.
- **Härtung** (über `system/` + Hooks in `install/lib/system.sh`): SSH-Server aus und Port 22 zu
  (`system-preset/10-dotfiles.preset` + `_system_hook_sshd`, läuft bei jedem Aufruf), LLMNR aus
  (`resolved.conf.d/10-no-llmnr.conf`). Git/GitHub läuft über HTTPS (`gh`), braucht kein sshd.
  Secure Boot bewusst aus (Limine/Omarchy-Dualboot).
- **Aufwachen aus dem Standby:** `system/etc/modprobe.d/10-no-spi-intel.conf` sperrt den BIOS-Flash-Treiber `spi_intel_pci`,
  der das Aufwachen sonst um 5 s verzögert (`docs/aufwachen-haengt-5-sekunden.md`).
- **Audio/Bluetooth auf diesem Laptop** – ausführlich (Messungen, verworfene Theorien): `docs/audio-bluetooth-aussetzer.md`.
  - `home/wireplumber/…/51-alsa-headroom.conf`: interner Sound (SOF `skl_hda_dsp_generic`) mit IRQ-Scheduling +
    Headroom, sonst Xruns etwa jede Sekunde. Prüfen mit `pw-top` (Spalte ERR). Gerätespezifischer Match.
  - Bluetooth-Aussetzer mit den CMF Buds Pro 2: **ungelöst**, Ursache im Realtek-Kombichip RTL8852 (WLAN/BT-Coexistence
    in der Firmware). Host-seitig nachweislich sauber. Keine Workarounds im Repo – alle getesteten (btusb-Autosuspend,
    btusb nach Standby neu laden, rtw89-Powersave aus, Chip-Reset) wirkten nicht. Plan: USB-Bluetooth-Stick (kein Realtek).
- **Bildschirmaufnahme** (Noctalia-Plugin `noctalia/screen_recorder` → gpu-screen-recorder): braucht Hardware-H264,
  das Fedora nicht mitliefert. `install/lib/codecs.sh` aktiviert RPM Fusion, tauscht `ffmpeg-free` gegen `ffmpeg`
  und installiert bei Intel-GPU `intel-media-driver`, bei AMD `mesa-va-drivers-freeworld`. Symptom ohne: Aufnahme bricht ab, Log in
  `~/.cache/noctalia/noctalia.log` meldet „selected video codec h264 is not supported“. Prüfen: `vainfo | grep VAEntrypointEncSlice`.
- **Microsoft-Schriften** (Arial, Times New Roman, Courier New, …): `install/lib/fonts.sh` lädt sie von SourceForge nach
  `~/.local/share/fonts/msttcore` (lokal, nicht im Repo, da nicht frei weiterverteilbar). Prüfen: `fc-match Arial`.
- `webapp-install` / `webapp-remove` (`home/bin/`, Einträge im pkg-menu): legen `~/.local/share/applications/<Name>.desktop`
  mit `helium --app=<url>` + Icon in `~/.local/share/icons/hicolor/256x256/apps/` an (lokal, nicht im Repo).
  Erkennungsmerkmal `X-Dotfiles-Webapp=true`; `StartupWMClass` = Chromium-Klasse `chrome-<host>_<pfad>-Default`.
- **drift** (YouTube Music im Terminal): Binary per `install/optional/drift.sh` nach `~/.local/bin/`. Im Repo liegt nur die
  `config.toml` (`home/drift/`). `playlists.json` bleibt bewusst lokal: Das Repo ist öffentlich, und drift ersetzt die Datei
  per rename, was einen stow-Symlink zerstören würde.
- `boot-fedora-first` (`home/bin/`): nur für diesen Rechner (feste UUID der Limine-Partition).
- Optionale Programme: `install/optional.txt` (Quellen `dnf`, `copr:<owner>/<projekt>`, `flatpak`, `script`).
  install.sh fragt sie per fzf ab (`install/lib/optional.sh`) und installiert sie am Ende. `script <name>` führt
  `install/optional/<name>.sh` aus – nur für Programme, die sich selbst aktualisieren, da `pkg-update` sie nicht kennt.
  Solche Skripte müssen `--status` (Exit 0 + Infozeile, wenn installiert) und `--remove` können, dann listet `pkg-remove` sie.
