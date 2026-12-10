"""Datensammler für das Dashboard: lesen nur, ohne sudo und ohne Qt (damit testbar)."""

import glob
import json
import os
import platform
import pwd
import shutil
import socket
import subprocess
import time
from pathlib import Path

from . import parsers

try:
    import psutil
except ImportError:  # Ohne psutil zeigt das Dashboard nur, was es aus /proc und /sys bekommt.
    psutil = None

COMMANDS_DIR = "/usr/local/bin"
DEFAULT_REPO = Path.home() / "code" / "scintilla-os"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "scintilla-orbit"
DOCTOR_CACHE = CACHE_DIR / "doctor.json"
PCI_IDS = ("/usr/share/hwdata/pci.ids", "/usr/share/misc/pci.ids")
NVIDIA_VENDOR = "0x10de"
# Englische Ausgabe, damit das Auslesen unabhängig von der Systemsprache klappt.
C_ENV = {**os.environ, "LC_ALL": "C", "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0"}


# Führt einen Befehl nur lesend aus; gibt (Exit-Code, Ausgabe) zurück, (None, "") wenn er fehlt oder hängt.
def run(args, timeout=10):
    try:
        done = subprocess.run(args, capture_output=True, text=True, timeout=timeout, env=C_ENV,
                              stdin=subprocess.DEVNULL, check=False)
    except (OSError, subprocess.SubprocessError):
        return None, ""
    return done.returncode, done.stdout


# Liest eine Textdatei; leer, wenn sie fehlt oder nicht lesbar ist.
def read_text(path):
    try:
        return Path(path).read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


# Findet einen Scintilla-Befehl im PATH oder in /usr/local/bin (leer, wenn er fehlt).
def find_command(name):
    found = shutil.which(name)
    if found:
        return found
    candidate = Path(COMMANDS_DIR) / name
    return str(candidate) if os.access(candidate, os.X_OK) else ""


# Gibt den Vornamen aus dem Benutzerkonto zurück, sonst den Benutzernamen.
def user_name():
    try:
        entry = pwd.getpwuid(os.getuid())
    except KeyError:
        return ""
    full = entry.pw_gecos.split(",")[0].strip()
    return full.split()[0] if full else entry.pw_name.split("-")[0].capitalize()


# Fragt die Plasma-Version einmal bei plasmashell ab (leer ohne Plasma).
def plasma_version():
    code, out = run(["plasmashell", "--version"], timeout=5)
    if code != 0:
        return ""
    return out.strip().rpartition(" ")[2]


# Wählt die aussagekräftigste Temperatur (CPU-Paket zuerst).
def cpu_temperature(sensors):
    preferred = (("coretemp", "Package id 0"), ("k10temp", "Tctl"), ("zenpower", "Tdie"), ("acpitz", ""))
    for chip, label in preferred:
        for entry in sensors.get(chip, []):
            if entry.label == label or not label:
                return float(entry.current)
    for entries in sensors.values():
        if entries:
            return float(entries[0].current)
    return None


# Prüft in /sys, ob ein Netzteil angeschlossen ist (None: unbekannt).
def mains_online(sysroot=""):
    for supply in glob.glob(f"{sysroot}/sys/class/power_supply/*"):
        if read_text(f"{supply}/type").strip() == "Mains":
            return read_text(f"{supply}/online").strip() == "1"
    return None


# Sammelt Akku und Netzteil.
def battery():
    info = psutil.sensors_battery() if psutil else None
    if info is None:
        return {"present": False, "percent": 0, "plugged": mains_online(), "secsLeft": -1}
    plugged = info.power_plugged if info.power_plugged is not None else mains_online()
    secs = info.secsleft if isinstance(info.secsleft, int) and info.secsleft > 0 else -1
    return {"present": True, "percent": round(info.percent), "plugged": plugged, "secsLeft": secs}


# Belegung der Laufwerke / und /home.
def disks(mounts=("/", "/home")):
    result = []
    for mount in mounts:
        try:
            usage = psutil.disk_usage(mount) if psutil else shutil.disk_usage(mount)
        except OSError:
            continue
        percent = usage.used / usage.total * 100 if usage.total else 0
        result.append({"mount": mount, "used": usage.used, "total": usage.total, "percent": round(percent, 1)})
    return result


# Laufende Werte des Systems: CPU, RAM, Temperatur, Akku, Laufwerke, Laufzeit.
def system_stats():
    stats = {"hostname": socket.gethostname(), "kernel": platform.release(),
             "cpu": 0.0, "ramUsed": 0, "ramTotal": 0, "ramPercent": 0.0, "temp": None, "uptime": 0}
    if psutil:
        stats["cpu"] = psutil.cpu_percent(interval=None)
        memory = psutil.virtual_memory()
        stats.update(ramUsed=memory.total - memory.available, ramTotal=memory.total, ramPercent=memory.percent)
        stats["uptime"] = int(time.time() - psutil.boot_time())
        try:
            stats["temp"] = cpu_temperature(psutil.sensors_temperatures())
        except (OSError, AttributeError):
            pass
    else:
        uptime = read_text("/proc/uptime").split()
        stats["uptime"] = int(float(uptime[0])) if uptime else 0
    stats["battery"] = battery()
    stats["disks"] = disks()
    return stats


# Zustand der Nvidia-Karte nur aus /sys und /proc: weckt die Karte nie auf (kein nvidia-smi, kein lspci).
def gpu_status(sysroot=""):
    status = {"present": False, "state": "none", "rawState": "", "name": "", "driver": "", "slot": ""}
    for device in sorted(glob.glob(f"{sysroot}/sys/bus/pci/devices/*")):
        if read_text(f"{device}/vendor").strip() != NVIDIA_VENDOR:
            continue
        if not read_text(f"{device}/class").strip().startswith("0x03"):
            continue
        raw = read_text(f"{device}/power/runtime_status").strip()
        state = {"suspended": "sleeping", "suspending": "sleeping", "active": "active", "resuming": "active"}
        device_id = read_text(f"{device}/device").strip().removeprefix("0x").lower()
        name = ""
        for ids in PCI_IDS:
            name = parsers.parse_pci_name(read_text(f"{sysroot}{ids}"), "10de", device_id)
            if name:
                break
        status.update(present=True, rawState=raw, state=state.get(raw, "unknown"),
                      name=name or "NVIDIA GPU", slot=os.path.basename(device))
        break
    status["driver"] = parsers.parse_nvidia_version(read_text(f"{sysroot}/proc/driver/nvidia/version"))
    return status


# Findet das Scintilla-OS-Repo wie scintilla-install (dort eingetragener Pfad, sonst ~/code/scintilla-os).
def scintilla_repo():
    installed = find_command("scintilla-install")
    repo = parsers.parse_install_repo(read_text(installed)) if installed else ""
    return repo if repo and Path(repo, "install.sh").is_file() else str(DEFAULT_REPO)


# Zählt Commits, die schon geholt, aber noch nicht übernommen sind; ohne fetch (None: unbekannt).
def commits_behind(repo):
    if not Path(repo, ".git").exists():
        return None
    code, out = run(["git", "-C", repo, "rev-list", "--count", "HEAD..@{u}"], timeout=5)
    if code != 0:
        return None
    try:
        return int(out.strip())
    except ValueError:
        return None


# Liest die Snapper-Schnappschüsse von / ohne sudo; ohne Rechte oder Snapper ein Leerzustand mit Grund.
def snapshots():
    if not find_command("snapper"):
        return {"available": False, "reason": "Snapper is not installed. Set it up with the Snapshots area.",
                "items": []}
    code, out = run(["snapper", "--csvout", "-c", "root", "list",
                     "--columns", "number,type,date,description,userdata"], timeout=15)
    if code != 0:
        return {"available": False, "reason": "Snapshots are not readable for your user. "
                "Run the Snapshots area to set up Snapper.", "items": []}
    return {"available": True, "reason": "", "items": parsers.parse_snapper_csv(out)}


# Lädt das zuletzt gespeicherte Doctor-Ergebnis (None, wenn keins da ist).
def load_doctor_cache(path=DOCTOR_CACHE):
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) and "checks" in data else None


# Speichert das Doctor-Ergebnis für den nächsten Start.
def save_doctor_cache(data, path=DOCTOR_CACHE):
    try:
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        tmp = Path(f"{path}.tmp")
        tmp.write_text(json.dumps(data, indent=1), encoding="utf-8")
        tmp.replace(path)
    except OSError:
        pass
