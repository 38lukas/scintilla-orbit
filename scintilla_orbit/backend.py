"""Brücke zwischen den Datensammlern und der QML-Oberfläche."""

import time
from concurrent.futures import ThreadPoolExecutor

from PySide6.QtCore import Property, QObject, QProcess, QTimer, Signal, Slot

from . import collectors, parsers
from .runner import Runner

SYSTEM_INTERVAL_MS = 2000
SLOW_INTERVAL_MS = 60_000
CPU_HISTORY = 60
DOCTOR_TIMEOUT_MS = 150_000
# Älter als das: beim Start neu prüfen, sonst nur den Zwischenspeicher zeigen.
DOCTOR_MAX_AGE_S = 30 * 60

# Kurzbeschreibungen nach dem Abschnitt "Bereiche" der README von Scintilla OS.
AREAS = [
    {"id": "base", "label": "Base", "text": "System update, base packages, Konsole, Dolphin, paru"},
    {"id": "system", "label": "System", "text": "Zen kernel, Intel + Nvidia drivers, scx_lavd, mirrors, GRUB. Reboot after"},
    {"id": "snapshots", "label": "Snapshots", "text": "Snapper for /, before every update, bootable from GRUB"},
    {"id": "debloat", "label": "Debloat", "text": "Removes what Scintilla does not need (Discover)"},
    {"id": "claude", "label": "Claude", "text": "Claude Desktop, Claude Code, shortcuts, Dolphin entry"},
    {"id": "apps", "label": "Apps", "text": "Chrome, VS Code, Discord, web apps, Scintilla tools"},
    {"id": "gaming", "label": "Gaming", "text": "Steam, Heroic, GameMode, MangoHud on the Nvidia GPU"},
    {"id": "theme", "label": "Theme", "text": "Warm near-black with terracotta orange. Log out after"},
]


class Backend(QObject):
    systemChanged = Signal()
    gpuChanged = Signal()
    healthChanged = Signal()
    updatesChanged = Signal()
    snapshotsChanged = Signal()
    actionChanged = Signal()
    notice = Signal(str, str)
    # Ergebnisse aus dem Hintergrund-Thread kommen über dieses Signal in den GUI-Thread.
    _delivered = Signal(str, object)

    def __init__(self, parent=None):
        super().__init__(parent)
        self._pool = ThreadPoolExecutor(max_workers=2, thread_name_prefix="orbit")
        self._pending = set()
        self._cpu_history = []
        self._plasma = None
        self._system = {}
        self._gpu = {"present": False, "state": "none", "name": "", "driver": ""}
        self._repo = ""
        self._commits = -1
        self._snapshots = {"available": False, "loading": True, "reason": "", "items": []}
        self._user = collectors.user_name()
        self._health = {"available": True, "running": False, "checkedAt": 0, "reason": "",
                        "checks": [], "counts": {}, "warnings": 0, "failures": 0,
                        "clean": {"summary": "", "items": []}, "header": "",
                        "updates": {"known": False, "pacman": 0, "aur": 0, "total": 0, "source": ""}}
        cached = collectors.load_doctor_cache()
        if cached:
            self._health.update(cached)
            self._health["running"] = False

        self._doctor = None
        self._doctor_out = b""
        self._doctor_timer = QTimer(self, singleShot=True, interval=DOCTOR_TIMEOUT_MS)
        self._doctor_timer.timeout.connect(self._doctor_timeout)
        self._terminal = Runner(self)
        self._terminal.changed.connect(self.actionChanged)
        self._terminal.finished.connect(self._flow_finished)
        self._terminal.message.connect(self.notice)

        self._delivered.connect(self._on_delivered)
        self._fast = QTimer(self, interval=SYSTEM_INTERVAL_MS)
        self._fast.timeout.connect(self._poll_fast)
        self._slow = QTimer(self, interval=SLOW_INTERVAL_MS)
        self._slow.timeout.connect(self._poll_slow)

    # ── Start und Abfragen ───────────────────────────────────────────────────

    # Startet die Abfragen; der Doctor läuft nur, wenn der Zwischenspeicher zu alt ist.
    def start(self):
        self._poll_fast()
        self._poll_slow()
        self._fast.start()
        self._slow.start()
        if time.time() - self._health.get("checkedAt", 0) > DOCTOR_MAX_AGE_S:
            self.recheckHealth()

    # Beendet laufende Hintergrundarbeit beim Schließen.
    def shutdown(self):
        self._fast.stop()
        self._slow.stop()
        if self._doctor and self._doctor.state() != QProcess.NotRunning:
            self._doctor.kill()
            self._doctor.waitForFinished(1000)
        self._terminal.shutdown()
        self._pool.shutdown(wait=False, cancel_futures=True)

    # Führt einen Sammler im Hintergrund aus, höchstens einmal gleichzeitig je Art.
    def _submit(self, kind, func):
        if kind in self._pending:
            return
        self._pending.add(kind)

        def job():
            try:
                result = func()
            except Exception as error:  # noqa: BLE001 – ein defekter Sammler darf die App nicht stoppen
                result = error
            self._delivered.emit(kind, result)

        self._pool.submit(job)

    # Schnelle Werte: CPU, RAM, Temperatur, Akku, GPU-Zustand.
    def _poll_fast(self):
        def collect():
            if self._plasma is None:
                self._plasma = collectors.plasma_version()
            return collectors.system_stats(), collectors.gpu_status()
        self._submit("system", collect)

    # Langsame Werte: Schnappschüsse und Commits im lokalen Scintilla-Repo.
    def _poll_slow(self):
        self._submit("snapshots", collectors.snapshots)

        def commits():
            repo = collectors.scintilla_repo()
            return repo, collectors.commits_behind(repo)
        self._submit("commits", commits)

    # Übernimmt ein Ergebnis aus dem Hintergrund im GUI-Thread.
    @Slot(str, object)
    def _on_delivered(self, kind, result):
        self._pending.discard(kind)
        if isinstance(result, Exception):
            print(f"scintilla-orbit: {kind} collector failed: {result}")
            return
        if kind == "system":
            stats, gpu = result
            self._cpu_history = (self._cpu_history + [stats["cpu"]])[-CPU_HISTORY:]
            stats["cpuHistory"] = list(self._cpu_history)
            stats["plasma"] = self._plasma or ""
            self._system = stats
            self.systemChanged.emit()
            if gpu != self._gpu:
                self._gpu = gpu
                self.gpuChanged.emit()
        elif kind == "snapshots":
            self._snapshots = {**result, "loading": False}
            self.snapshotsChanged.emit()
        elif kind == "commits":
            self._repo, behind = result
            self._commits = -1 if behind is None else behind
            self.updatesChanged.emit()

    # ── Doctor ───────────────────────────────────────────────────────────────

    # Startet "scintilla-doctor" ohne Argument (liest nur, ohne sudo) im Hintergrund.
    @Slot()
    def recheckHealth(self):
        if self._doctor is not None:
            return
        program = collectors.find_command("scintilla-doctor")
        if not program:
            self._health.update(available=False, running=False,
                                reason="scintilla-doctor not found. Install the Apps area of Scintilla OS.")
            self.healthChanged.emit()
            return
        self._doctor = QProcess(self)
        self._doctor_out = b""
        self._doctor.setProcessChannelMode(QProcess.SeparateChannels)
        self._doctor.setStandardInputFile(QProcess.nullDevice())
        self._doctor.readyReadStandardOutput.connect(self._doctor_read)
        self._doctor.finished.connect(self._doctor_finished)
        self._doctor.errorOccurred.connect(self._doctor_error)
        self._doctor.start(program, [])
        self._doctor_timer.start()
        self._health.update(available=True, running=True, reason="")
        self.healthChanged.emit()

    # Sammelt die Ausgabe des Doctors.
    def _doctor_read(self):
        self._doctor_out += bytes(self._doctor.readAllStandardOutput())

    # Bricht einen hängenden Doctor ab.
    def _doctor_timeout(self):
        if self._doctor:
            self._doctor.kill()

    # Meldet, wenn der Doctor nicht starten konnte.
    def _doctor_error(self, error):
        if error == QProcess.FailedToStart:
            self._doctor_done(None)

    # Wertet die Ausgabe aus (Exit-Code 1 heißt nur: mindestens ein FAIL).
    def _doctor_finished(self, _code, status):
        self._doctor_read()
        self._doctor_done(self._doctor_out.decode("utf-8", "replace") if status == QProcess.NormalExit else None)

    # Übernimmt das Ergebnis und speichert es für den nächsten Start.
    def _doctor_done(self, text):
        self._doctor_timer.stop()
        if self._doctor:
            self._doctor.deleteLater()
            self._doctor = None
        parsed = parsers.parse_doctor(text) if text else None
        if not parsed or not parsed["checks"]:
            self._health.update(running=False)
            self.healthChanged.emit()
            self.notice.emit("Health check failed or timed out.", "warn")
            return
        parsed["checkedAt"] = int(time.time())
        collectors.save_doctor_cache(parsed)
        self._health.update(parsed, running=False, available=True, reason="")
        self.healthChanged.emit()
        self.updatesChanged.emit()

    # ── Abläufe in der App ───────────────────────────────────────────────────

    # Startet einen Scintilla-Befehl eingebettet (Name, Argumente, Ablauf, Titel, Exit-Codes für Erfolg).
    def _launch(self, name, args, flow, title, ok_codes=(0,)):
        if self._terminal.running:
            self.notice.emit(f"{self._terminal.title} is still running.", "warn")
            return
        program = collectors.find_command(name)
        if not program:
            self.notice.emit(f"{name} not found. Install the Apps area of Scintilla OS.", "fail")
            return
        self._terminal.start(flow, title, [program, *args], ok_codes)

    # Nach einem Ablauf: Schnappschüsse und Commits neu lesen, nach Install und Update auch den Gesundheitscheck.
    def _flow_finished(self, flow, _code):
        self._poll_slow()
        if flow in ("install", "update"):
            self.recheckHealth()

    # Installiert Bereiche (leere Liste: alle).
    @Slot(list)
    def runInstall(self, areas):
        valid = {area["id"] for area in AREAS}
        chosen = [area for area in areas if area in valid]
        title = "Install " + (", ".join(chosen) if chosen else "all areas")
        self._launch("scintilla-install", chosen, "install", title)

    # Stellt das Plasma-Standardaussehen wieder her (install.sh reset-theme).
    @Slot()
    def resetTheme(self):
        self._launch("scintilla-install", ["reset-theme"], "install", "Reset theme")

    # Prüfungen, Updates und Aufräumen; Exit-Code 1 heißt nur: es bleiben Fehler (FAIL).
    @Slot()
    def runUpdate(self):
        self._launch("scintilla-doctor", ["--app"], "update", "Update & clean up", (0, 1))

    # Legt einen Schnappschuss an (Beschreibung optional); ohne --app, damit nichts auf Enter wartet.
    @Slot(str)
    def createSnapshot(self, description):
        description = " ".join(description.split())
        self._launch("scintilla-snapshot", ["create", *([description] if description else [])], "snapshot",
                     "Create snapshot")

    # Spielt einen Schnappschuss zurück; das Skript zeigt die Schritte und fragt selbst noch einmal.
    @Slot(int)
    def restoreSnapshot(self, number):
        if number > 0:
            self._launch("scintilla-snapshot", ["restore", str(number)], "snapshot", f"Restore snapshot #{number}")

    # Testablauf ohne Systemänderung (--demo-console): Skript aus tests/fixtures.
    def startDemo(self, script):
        self._terminal.start("install", "Demo flow", ["bash", str(script)])

    # Liest die Schnappschüsse sofort neu.
    @Slot()
    def refreshSnapshots(self):
        self._poll_slow()

    # ── Eigenschaften für QML ────────────────────────────────────────────────

    def _get_system(self):
        return self._system

    def _get_gpu(self):
        return self._gpu

    def _get_health(self):
        return {key: value for key, value in self._health.items() if key != "updates"}

    def _get_updates(self):
        return {**self._health.get("updates", {}), "commits": self._commits, "repo": self._repo}

    def _get_snapshots(self):
        return self._snapshots

    def _get_action(self):
        return self._terminal.title if self._terminal.running else ""

    def _get_terminal(self):
        return self._terminal

    def _get_user(self):
        return self._user

    def _get_areas(self):
        return AREAS

    system = Property("QVariantMap", _get_system, notify=systemChanged)
    gpu = Property("QVariantMap", _get_gpu, notify=gpuChanged)
    health = Property("QVariantMap", _get_health, notify=healthChanged)
    updates = Property("QVariantMap", _get_updates, notify=updatesChanged)
    snapshots = Property("QVariantMap", _get_snapshots, notify=snapshotsChanged)
    actionRunning = Property(str, _get_action, notify=actionChanged)
    terminal = Property(QObject, _get_terminal, constant=True)
    userName = Property(str, _get_user, constant=True)
    areas = Property("QVariantList", _get_areas, constant=True)
