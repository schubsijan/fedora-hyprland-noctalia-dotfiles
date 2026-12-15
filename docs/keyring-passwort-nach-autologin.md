# Schlüsselbund fragt trotz Autologin nach dem Passwort

## Problem

Nach dem Booten (Autologin über greetd `initial_session`) erscheint:

> Legitimierung erforderlich: Ihr Anmeldeschlüsselbund wurde nicht automatisch entsperrt,
> als Sie sich an diesem Rechner angemeldet haben.

Eigentlich hat `~/.local/share/keyrings/login.keyring` kein Passwort (Klartext, beginnt mit `[keyring]`).

## Diagnose (Dezember 2026)

- `head -c 12 ~/.local/share/keyrings/login.keyring` zeigte `GnomeKeyring` → Binärformat,
  also **mit Passwort verschlüsselt**. Ohne Passwort speichert gnome-keyring im Klartext.
- Erste Abfrage im Journal beim Boot am 12.12. 00:10; im Boot davor keine.
- Im Boot davor (11.12. 14:26): Abmelden, dann **Anmelden über den Greeter mit Passwort**.
  greetd meldete `gkr-pam: gnome-keyring-daemon started properly and unlocked keyring`.

## Ursache

`/usr/lib/pam.d/greetd` enthält `-auth optional pam_gnome_keyring.so`. Beim Login mit Passwort
reicht das Modul das Passwort an den Daemon weiter. Der „entsperrt“ damit den (passwortlosen)
Klartext-Schlüsselbund, merkt sich das Passwort aber als neues Master-Passwort und schreibt den
Schlüsselbund beim nächsten Speichern (z.B. Helium legt etwas ab) verschlüsselt. Beim Autologin
gibt es kein Passwort → Abfrage bei jedem Start.

Ausgeschlossen: gnome-keyring-Update (51.1 seit 12.11. installiert, Problem erst ab 12.12.),
fehlendes `gnome-keyring-pam` (installiert, Daemon startet).

## Fix

- `greetd-autologin` (`home/bin/.local/bin/`) legt beim Einschalten `/etc/pam.d/greetd` an:
  Kopie von `/usr/lib/pam.d/greetd` ohne die `auth`-Zeile von gnome-keyring (Marker-Kommentar
  `# greetd-autologin: …`). Die `session`-Zeile bleibt, der Daemon startet also weiter.
  `greetd-autologin off` löscht die Datei wieder (nur wenn der Marker drinsteht).
  Bewusst nicht in `system/`: ohne Autologin soll das Login-Passwort den Schlüsselbund weiter entsperren.
- Nach greetd-Updates, die die PAM-Datei ändern, `greetd-autologin` erneut ausführen.
- Bereits verschlüsselten Schlüsselbund wieder passwortlos machen: Passwort ändern, altes =
  Login-Passwort, neues leer lassen (Warnung „unverschlüsselt“ bestätigen), z.B. per D-Bus-Prompt:

  ```sh
  p=$(busctl --user call org.freedesktop.secrets /org/freedesktop/secrets \
      org.gnome.keyring.InternalUnsupportedGuiltRiddenInterface ChangeLock \
      o /org/freedesktop/secrets/collection/login | awk '{print $2}' | tr -d '"')
  busctl --user call org.freedesktop.secrets "$p" org.freedesktop.Secret.Prompt Prompt s ""
  ```

  oder mit `seahorse` (Rechtsklick auf „Anmeldung“ → Passwort ändern).
  Prüfen: `head -c 9 ~/.local/share/keyrings/login.keyring` muss `[keyring]` ausgeben.
