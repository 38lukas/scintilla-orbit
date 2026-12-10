# Scintilla Orbit

Dashboard für Scintilla OS (Arch Linux mit KDE Plasma): System, Nvidia-Karte, Gesundheitscheck, Updates und Schnappschüsse auf einen Blick, dazu die drei Scintilla-Aktionen Install, Update und Snapshot. Dunkler, warmer Hintergrund mit aufsteigenden Funken, Glas-Karten, orangener Akzent.

Orbit liest nur. Alles mit `sudo` oder Rückfragen (`scintilla-install`, `scintilla-doctor --app`, `scintilla-snapshot --app …`) öffnet es in einem Konsole-Fenster; danach lädt das Dashboard neu.

## Installation

Braucht Python 3, PySide6 und psutil:

```bash
sudo pacman -S pyside6 python-psutil
bash install.sh
```

`install.sh` läuft ohne sudo und darf mehrfach laufen. Es kopiert das Programm nach `~/.local/share/scintilla-orbit` und legt den Starter `~/.local/bin/scintilla-orbit`, den Eintrag im App-Menü und das Symbol an. Aus dem Repo starten geht auch: `bin/scintilla-orbit`.

Optionen: `--page overview|install|health|snapshots` (Startseite), `--screenshot <pfad>` (Bild nach ein paar Sekunden speichern und beenden).

## Screenshots

_Platzhalter_

## Datenquellen

- System: psutil (CPU, RAM, Temperatur, Akku, `/` und `/home`), `plasmashell --version`.
- Nvidia: nur `/sys/bus/pci/devices/*/power/runtime_status` und `/proc/driver/nvidia/version`. Die Karte wird nie geweckt, kein `nvidia-smi`.
- Health und Updates: `scintilla-doctor` ohne Argument (liest nur), Ergebnis in `~/.cache/scintilla-orbit/doctor.json`. Neue Scintilla-Commits: `git rev-list HEAD..@{u}` ohne fetch.
- Snapshots: `snapper --csvout -c root list` ohne sudo; ohne Rechte oder Snapper ein Leerzustand.

Fehlt etwas (VM, kein Nvidia, kein Snapper), zeigt die Karte das statt eines Fehlers.

## Aufbau

- `scintilla_orbit/app.py`: Start, Kommandozeile.
- `scintilla_orbit/backend.py`: Brücke zu QML (Eigenschaften, Aktionen, Hintergrund-Threads, Konsole-Prozesse).
- `scintilla_orbit/collectors.py`, `parsers.py`: Datensammler und Parser ohne Qt, testbar.
- `scintilla_orbit/qml/`: Oberfläche; alle Farben und der Partikel-Stil (`particleStyle`: `sparks` oder `ice`) in `Theme.qml`.
- `scintilla_orbit/assets/`: Logo, Aktions-Symbole, Partikel-Sprites.
- `bin/`, `data/`: Starter, `.desktop`-Datei, App-Symbol.
- `tests/`: `python3 -m unittest discover tests`
