# Scintilla Orbit

Dashboard für Scintilla OS (Arch Linux mit KDE Plasma): System, Nvidia-Karte, Gesundheitscheck, Updates und Schnappschüsse auf einen Blick, dazu Leistungsmodi mit Gaming-Check, „Mit Windows neu starten“ und die Scintilla-Abläufe Install, Update und Snapshot. Oberfläche auf Deutsch oder Englisch. Dunkler, warmer Hintergrund mit aufsteigenden Funken, Glas-Karten, orangener Akzent.

Die Übersicht liest nur. Die drei Abläufe Install (`scintilla-install [bereich …]`, auch `reset-theme`), Update (`scintilla-doctor --app`) und Snapshot (`scintilla-snapshot create|restore`) laufen direkt in der App, ohne eigenes Konsole-Fenster, danach lädt das Dashboard neu.

## Abläufe in der App

- Jeder Ablauf läuft in einer eigenen PTY (`setsid --ctty`, `TERM=xterm-256color`, 100 Spalten, `PAGER=cat`), die Oberfläche blockiert nie. Es läuft immer nur einer; die Seitenleiste zeigt ihn mit pulsierendem Punkt, ein Klick springt zu seiner Seite.
- Die Konsole-Ansicht zeigt die Ausgabe mit den Farben des Themes (auch `\r`-Fortschrittszeilen), scrollt mit und lässt sich markieren oder ganz kopieren (Copy).
- Fragen werden zu Karten mit einem Knopf je Taste, der Standard ist hervorgehoben: `[?] … [a/y/N/l]` der Scintilla-Skripte, pacman-Fragen (`[Y/n]`, `[J/n]`, `Enter a selection (default=all):`) und der paru-Prompt `==>`. Darunter liegt immer ein Freitextfeld für alles andere.
- sudo-Passwort (`[sudo] Passwort für …:`): maskiertes Feld, die Eingabe geht direkt in die PTY und wird nie gespeichert, geloggt oder angezeigt. Orbit schickt es nur, wenn das Terminal gerade kein Echo zeigt.
- „Press Enter to close.“ beantwortet Orbit selbst und zeigt danach Done / Failed (exit N) mit Back und Run again. Beim Update heißt Exit-Code 1 nur: es bleiben Fehler.
- Stop schickt nach Rückfrage SIGINT an die Prozessgruppe (wie Strg+C), nach 6 Sekunden SIGTERM. Schließen der App während eines Ablaufs fragt nach und beendet ihn mit SIGHUP.
- Die Doctor-Frage „Ask Claude about the problems?“ wird zum Knopf „Ask Claude“: Claude Code ist ein TUI und öffnet sich deshalb als einzige Ausnahme in Konsole (`scintilla-doctor --claude`); der Ablauf in Orbit geht mit „nein“ weiter.

## Gaming und Leistungsmodus

Die Seite „Gaming“ schaltet zwischen vier Modi um: Energiesparen, Ausgewogen, Leistung und Gaming. Orbit ruft dafür `pkexec /usr/local/bin/scintilla-power set <modus>` auf (Helfer und polkit-Aktion kommen aus Scintilla OS, `bash install.sh apps`; ohne Passwort für den angemeldeten Benutzer), die Oberfläche blockiert dabei nicht, danach liest sie `scintilla-power status` neu. Was die Modi setzen, steht in der README von Scintilla OS. Gaming gilt bis zum nächsten Neustart und kostet Akku; Gigabytes Lüftermodi gibt es unter Linux nicht. Der aktive Modus steht auch in der Seitenleiste und auf der Übersicht.

Der Gaming-Check prüft nur über Dateien, ohne etwas auszuführen und ohne die Nvidia-Karte zu wecken: `prime-run`, GameMode samt Gruppe `gamemode`, MangoHud, Vulkan-Loader und die Vulkan-Treiber für Nvidia und Intel (pacman-Datenbank, ICD-Dateien) und ob der Steam-Starter `prime-run` nutzt. Die Startoption eines Spiels lässt sich nicht prüfen, sie steht als Tipp mit Kopierknopf darunter: `prime-run gamemoderun mangohud %command%`.

„Mit Windows neu starten“ auf der Übersicht ruft nach einer Rückfrage `pkexec /usr/local/bin/scintilla-power reboot-windows` auf: Windows startet einmalig, danach wieder Linux. Fehlt der Helfer, zeigt Orbit den Hinweis `bash install.sh apps`.

## Sprache

Unter „Einstellungen“ lässt sich die Sprache wählen, Deutsch oder Englisch; sie gilt sofort, ohne Neustart. Ohne gespeicherte Wahl gilt die Systemsprache, sonst Englisch. Die Wahl steht in `~/.config/scintilla-orbit/settings.json`. Die Ausgabe der Scintilla-Skripte (Konsole, Prüfzeilen des Doctors) bleibt Englisch. Die Texte stehen in `scintilla_orbit/i18n.py`: Schlüssel ist der englische Text, ein Test prüft, dass jeder Text der Oberfläche einen deutschen Eintrag hat.

## Installation

Braucht Python 3, PySide6, psutil und `setsid` (util-linux, auf Arch immer da):

```bash
sudo pacman -S pyside6 python-psutil
bash install.sh
```

`install.sh` läuft ohne sudo und darf mehrfach laufen. Es kopiert das Programm nach `~/.local/share/scintilla-orbit` und legt den Starter `~/.local/bin/scintilla-orbit`, den Eintrag im App-Menü und das Symbol an. Aus dem Repo starten geht auch: `bin/scintilla-orbit`.

Optionen: `--page overview|install|health|snapshots|gaming|settings` (Startseite), `--lang en|de` (Sprache nur für diesen Start, die gespeicherte Wahl bleibt), `--screenshot <pfad>` (Bild nach ein paar Sekunden speichern und beenden).

Zum Testen ohne Systemänderung: `bin/scintilla-orbit --demo-console` startet statt eines echten Skripts `tests/fixtures/fake-flow.sh` (Farben, Fortschrittszeile, Fragen, Passwort-Prompt wie bei sudo, aber ohne sudo), beantwortet alles automatisch und meldet `Demo console: PASS` oder `FAIL` (Exit-Code 0 oder 1). Mit `--screenshot <pfad>` entsteht das Bild bei der letzten offenen Frage.

## Screenshots

_Platzhalter_

## Datenquellen

- System: psutil (CPU, RAM, Temperatur, Akku, `/` und `/home`), `plasmashell --version`.
- Nvidia: nur `/sys/bus/pci/devices/*/power/runtime_status` und `/proc/driver/nvidia/version`. Die Karte wird nie geweckt, kein `nvidia-smi`.
- Health und Updates: `scintilla-doctor` ohne Argument (liest nur), Ergebnis in `~/.cache/scintilla-orbit/doctor.json`. Neue Scintilla-Commits: `git rev-list HEAD..@{u}` ohne fetch.
- Snapshots: `snapper --csvout -c root list` ohne sudo; ohne Rechte oder Snapper ein Leerzustand.
- Leistungsmodus: `scintilla-power status` (liest nur, ohne root). Gaming-Check: `/var/lib/pacman/local`, `/usr/share/vulkan/icd.d`, `/etc/group` und `~/.local/share/applications/steam.desktop`.

Fehlt etwas (VM, kein Nvidia, kein Snapper), zeigt die Karte das statt eines Fehlers.

## Aufbau

- `scintilla_orbit/app.py`: Start, Kommandozeile.
- `scintilla_orbit/backend.py`: Brücke zu QML (Eigenschaften, Aktionen, Hintergrund-Threads).
- `scintilla_orbit/runner.py`: Abläufe in der PTY (Lesen über `QSocketNotifier`, Antworten, Abbrechen).
- `scintilla_orbit/terminal.py`: ANSI-Umsetzung und Erkennen von Fragen, ohne Qt und testbar.
- `scintilla_orbit/collectors.py`, `parsers.py`: Datensammler und Parser ohne Qt, testbar.
- `scintilla_orbit/i18n.py`, `settings.py`: Übersetzungen und Einstellungen ohne Qt, testbar; in QML übersetzt `Lang.tr("…")` (`qml/Lang.qml`).
- `scintilla_orbit/qml/`: Oberfläche, Seiten `GamingPage.qml` und `SettingsPage.qml`, Konsole-Ansicht in `ConsoleView.qml` und `PromptCard.qml`; alle Farben und der Partikel-Stil (`particleStyle`: `sparks` oder `ice`) in `Theme.qml`.
- `scintilla_orbit/assets/`: Logo, Symbole der Seiten, Windows-Symbol, Partikel-Sprites.
- `bin/`, `data/`: Starter, `.desktop`-Datei, App-Symbol.
- `tests/`: `python3 -m unittest discover tests`
