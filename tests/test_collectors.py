"""Tests für die Datensammler mit nachgebauten /sys- und /proc-Ordnern."""

import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from scintilla_orbit import collectors

FIXTURES = Path(__file__).parent / "fixtures"


# Legt eine Datei samt Ordnern an.
def put(root, path, text):
    target = Path(root, path.lstrip("/"))
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")


class GpuTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = self.tmp.name
        put(self.root, "/sys/bus/pci/devices/0000:00:02.0/vendor", "0x8086\n")
        put(self.root, "/sys/bus/pci/devices/0000:00:02.0/class", "0x030000\n")
        put(self.root, "/usr/share/hwdata/pci.ids", (FIXTURES / "pci.ids").read_text())

    def tearDown(self):
        self.tmp.cleanup()

    def add_nvidia(self, state, cls="0x030000", slot="0000:01:00.0"):
        base = f"/sys/bus/pci/devices/{slot}"
        put(self.root, f"{base}/vendor", "0x10de\n")
        put(self.root, f"{base}/class", f"{cls}\n")
        put(self.root, f"{base}/device", "0x2d19\n")
        put(self.root, f"{base}/power/runtime_status", f"{state}\n")

    def test_sleeping(self):
        self.add_nvidia("suspended")
        self.add_nvidia("active", cls="0x040300", slot="0000:01:00.1")  # Audio-Teil zählt nicht
        put(self.root, "/proc/driver/nvidia/version", (FIXTURES / "nvidia-version.txt").read_text())
        gpu = collectors.gpu_status(self.root)
        self.assertEqual((gpu["present"], gpu["state"], gpu["slot"]), (True, "sleeping", "0000:01:00.0"))
        self.assertEqual(gpu["name"], "GB206M [GeForce RTX 5060 Max-Q / Mobile]")
        self.assertEqual(gpu["driver"], "620.85.02")

    def test_active_without_driver(self):
        self.add_nvidia("active")
        gpu = collectors.gpu_status(self.root)
        self.assertEqual(gpu["state"], "active")
        self.assertEqual(gpu["driver"], "")

    def test_no_nvidia(self):
        gpu = collectors.gpu_status(self.root)
        self.assertFalse(gpu["present"])
        self.assertEqual(gpu["state"], "none")


class PowerTest(unittest.TestCase):
    def test_mains(self):
        with tempfile.TemporaryDirectory() as root:
            self.assertIsNone(collectors.mains_online(root))
            put(root, "/sys/class/power_supply/BAT0/type", "Battery\n")
            put(root, "/sys/class/power_supply/ACAD/type", "Mains\n")
            put(root, "/sys/class/power_supply/ACAD/online", "1\n")
            self.assertTrue(collectors.mains_online(root))


class CacheTest(unittest.TestCase):
    def test_round_trip(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root, "sub", "doctor.json")
            self.assertIsNone(collectors.load_doctor_cache(path))
            data = {"checks": [{"status": "OK", "name": "Kernel", "detail": "x"}], "checkedAt": 1}
            collectors.save_doctor_cache(data, path)
            self.assertEqual(collectors.load_doctor_cache(path), data)
            path.write_text("not json")
            self.assertIsNone(collectors.load_doctor_cache(path))


class CommandTest(unittest.TestCase):
    def test_run_missing_command(self):
        self.assertEqual(collectors.run(["scintilla-orbit-no-such-command"]), (None, ""))

    def test_snapshots_without_snapper(self):
        with mock.patch.object(collectors, "find_command", return_value=""):
            result = collectors.snapshots()
        self.assertFalse(result["available"])
        self.assertIn("Snapper", result["reason"])

    def test_snapshots_not_readable(self):
        with mock.patch.object(collectors, "find_command", return_value="/usr/bin/snapper"), \
             mock.patch.object(collectors, "run", return_value=(1, "")):
            result = collectors.snapshots()
        self.assertFalse(result["available"])

    def test_commits_behind_without_repo(self):
        with tempfile.TemporaryDirectory() as root:
            self.assertIsNone(collectors.commits_behind(root))

    def test_repo_fallback(self):
        with mock.patch.object(collectors, "find_command", return_value=""):
            self.assertEqual(collectors.scintilla_repo(), str(collectors.DEFAULT_REPO))

    def test_system_stats_shape(self):
        stats = collectors.system_stats()
        for key in ("hostname", "kernel", "cpu", "ramTotal", "uptime", "battery", "disks"):
            self.assertIn(key, stats)
        self.assertTrue(any(d["mount"] == "/" for d in stats["disks"]))

    def test_user_name(self):
        self.assertIsInstance(collectors.user_name(), str)


if __name__ == "__main__":
    unittest.main()
