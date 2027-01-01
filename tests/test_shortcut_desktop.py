#!/usr/bin/env python3
"""Render/validate optional KDE entry without installing or touching a desktop."""
from configparser import ConfigParser
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / "scripts"


class DesktopEntryTests(unittest.TestCase):
    def render(self, directory):
        return subprocess.run([sys.executable, str(directory / "tide-shortcuts")],
                              capture_output=True, text=True, check=False)

    def test_exact_four_actions_and_hidden_launcher(self):
        result = self.render(SCRIPTS)
        self.assertEqual(result.returncode, 0, result.stderr)
        entry = ConfigParser(interpolation=None)
        entry.optionxform = str
        entry.read_string(result.stdout)
        expected = {
            "Desktop Entry": ("search", "Meta+Alt+Space"),
            "Desktop Action Wallpaper": ("wallpaper", "Meta+Alt+W"),
            "Desktop Action Theme": ("theme", "Meta+Alt+T"),
            "Desktop Action Control": ("control", "Meta+Alt+C"),
        }
        self.assertEqual(set(entry.sections()), set(expected))
        for section, (page, key) in expected.items():
            self.assertEqual(entry[section]["Exec"], f"{SCRIPTS / 'tide-island'} open-page {page}")
            self.assertEqual(entry[section]["X-KDE-Shortcuts"], key)
        self.assertEqual(entry["Desktop Entry"]["Actions"], "Wallpaper;Theme;Control;")
        self.assertEqual(entry["Desktop Entry"]["NoDisplay"], "true")
        self.assertEqual(entry["Desktop Entry"]["Terminal"], "false")
        self.assertNotIn("Autostart", result.stdout)
        self.assertNotIn("@CONTROLLER@", result.stdout)
        validator = shutil.which("desktop-file-validate")
        if validator:
            with tempfile.TemporaryDirectory() as tmp:
                path = Path(tmp) / "local.tide.IslandShortcuts.desktop"
                path.write_text(result.stdout)
                subprocess.run([validator, str(path)], check=True)

    def test_render_only_from_exact_checkout(self):
        with tempfile.TemporaryDirectory(prefix="tide-shortcuts-") as tmp:
            path = Path(tmp) / "scripts"; path.mkdir()
            for name in ("tide-shortcuts", "tide-shortcuts.desktop.in", "tide-island"):
                shutil.copy2(SCRIPTS / name, path / name)
            before = set(Path(tmp).rglob("*"))
            result = self.render(path)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn(f"Exec={path / 'tide-island'} open-page search", result.stdout)
            self.assertEqual(set(Path(tmp).rglob("*")), before)
            (path / "tide-island").unlink()
            self.assertNotEqual(self.render(path).returncode, 0)
            self.assertNotIn("Exec=", self.render(path).stdout)

    def test_invalid_path_or_extra_arguments_refused(self):
        with tempfile.TemporaryDirectory(prefix="tide shortcuts ") as tmp:
            path = Path(tmp)
            for name in ("tide-shortcuts", "tide-shortcuts.desktop.in", "tide-island"):
                shutil.copy2(SCRIPTS / name, path / name)
            self.assertNotEqual(self.render(path).returncode, 0)
        result = subprocess.run([str(SCRIPTS / "tide-shortcuts"), "install"], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")


if __name__ == "__main__":
    unittest.main(verbosity=2)
