# Scintilla Orbit

Dashboard für Scintilla OS (Arch Linux mit KDE Plasma): System, Nvidia-Karte, Gesundheitscheck, Updates und Schnappschüsse auf einen Blick, dazu die drei Scintilla-Aktionen Install, Update und Snapshot. Dunkler, warmer Hintergrund mit aufsteigenden Funken, Glas-Karten, orangener Akzent.

Das Dashboard liest nur. Die drei Abläufe Install (`scintilla-install [bereich …]`, auch `reset-theme`), Update (`scintilla-doctor --app`) und Snapshot (`scintilla-snapshot create|restore`) laufen direkt in der App, ohne eigenes Konsole-Fenster, danach lädt das Dashboard neu.

## Abläufe in der App

- Jeder Ablauf läuft in einer eigenen PTY (`setsid --ctty`, `TERM=xterm-256color`, 100 Spalten, `PAGER=cat`), die Oberfläche blockiert nie. Es läuft immer nur einer; die Seitenleiste zeigt ihn mit pulsierendem Punkt, ein Klick springt zu seiner Seite.
- Die Konsole-Ansicht zeigt die Ausgabe mit den Farben des Themes (auch `\r`-Fortschrittszeilen), scrollt mit und lässt sich markieren oder ganz kopieren (Copy).
- Fragen werden zu Karten mit einem Knopf je Taste, der Standard ist hervorgehoben: `[?] … [a/y/N/l]` der Scintilla-Skripte, pacman-Fragen (`[Y/n]`, `[J/n]`, `Enter a selection (default=all):`) und der paru-Prompt `==>`. Darunter liegt immer ein Freitextfeld für alles andere.
- sudo-Passwort (`[sudo] Passwort für …:`): maskiertes Feld, die Eingabe geht direkt in die PTY und wird nie gespeichert, geloggt oder angezeigt. Orbit schickt es nur, wenn das Terminal gerade kein Echo zeigt.
- „Press Enter to close.“ beantwortet Orbit selbst und zeigt danach Done / Failed (exit N) mit Back und Run again. Beim Update heißt Exit-Code 1 nur: es bleiben Fehler.
- Stop schickt nach Rückfrage SIGINT an die Prozessgruppe (wie Strg+C), nach 6 Sekunden SIGTERM. Schließen der App während eines Ablaufs fragt nach und beendet ihn mit SIGHUP.
- Die Doctor-Frage „Ask Claude about the problems?“ wird zum Knopf „Ask Claude“: Claude Code ist ein TUI und öffnet sich deshalb als einzige Ausnahme in Konsole (`scintilla-doctor --claude`); der Ablauf in Orbit geht mit „nein“ weiter.

## Installation

Braucht Python 3, PySide6, psutil und `setsid` (util-linux, auf Arch immer da):

```bash
sudo pacman -S pyside6 python-psutil
bash install.sh
```

`install.sh` läuft ohne sudo und darf mehrfach laufen. Es kopiert das Programm nach `~/.local/share/scintilla-orbit` und legt den Starter `~/.local/bin/scintilla-orbit`, den Eintrag im App-Menü und das Symbol an. Aus dem Repo starten geht auch: `bin/scintilla-orbit`.

Optionen: `--page overview|install|health|snapshots` (Startseite), `--screenshot <pfad>` (Bild nach ein paar Sekunden speichern und beenden).

Zum Testen ohne Systemänderung: `bin/scintilla-orbit --demo-console` startet statt eines echten Skripts `tests/fixtures/fake-flow.sh` (Farben, Fortschrittszeile, Fragen, Passwort-Prompt wie bei sudo, aber ohne sudo), beantwortet alles automatisch und meldet `Demo console: PASS` oder `FAIL` (Exit-Code 0 oder 1). Mit `--screenshot <pfad>` entsteht das Bild bei der letzten offenen Frage.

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
- `scintilla_orbit/backend.py`: Brücke zu QML (Eigenschaften, Aktionen, Hintergrund-Threads).
- `scintilla_orbit/runner.py`: Abläufe in der PTY (Lesen über `QSocketNotifier`, Antworten, Abbrechen).
- `scintilla_orbit/terminal.py`: ANSI-Umsetzung und Erkennen von Fragen, ohne Qt und testbar.
- `scintilla_orbit/collectors.py`, `parsers.py`: Datensammler und Parser ohne Qt, testbar.
- `scintilla_orbit/qml/`: Oberfläche, Konsole-Ansicht in `ConsoleView.qml` und `PromptCard.qml`; alle Farben und der Partikel-Stil (`particleStyle`: `sparks` oder `ice`) in `Theme.qml`.
- `scintilla_orbit/assets/`: Logo, Aktions-Symbole, Partikel-Sprites.
- `bin/`, `data/`: Starter, `.desktop`-Datei, App-Symbol.
- `tests/`: `python3 -m unittest discover tests`
