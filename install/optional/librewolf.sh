#!/usr/bin/env bash
# LibreWolf nach der offiziellen Anleitung (https://librewolf.net/installation/fedora/):
# Repo-Datei von repo.librewolf.net eintragen, dann per dnf installieren.
# Einziger Unterschied: sudo statt pkexec, damit install.sh im Terminal durchläuft.
#
# Bewusst ohne --status/--remove/--update: Danach ist LibreWolf ein normales dnf-Paket –
# pkg-update aktualisiert es, pkg-remove listet es unter dnf.

set -euo pipefail

REPO_FILE=/etc/yum.repos.d/librewolf.repo

if [ ! -f "$REPO_FILE" ]; then
    curl -fsSL https://repo.librewolf.net/librewolf.repo | sudo tee "$REPO_FILE" >/dev/null
fi
sudo dnf install -y librewolf
