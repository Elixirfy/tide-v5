#!/usr/bin/env python3
"""Test only an isolated shell-state bool, with hostile file shapes and paths."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HELPER = Path(__file__).resolve().parents[1] / "config" / "notification_preference.py"


class PreferenceTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.state = self.root / "state"
        self.state.mkdir()
        self.file = self.state / "notification-preview"

    def tearDown(self):
        self.tmp.cleanup()

    def run_helper(self, *args, directory=None):
        return subprocess.run([sys.executable, str(HELPER), str(directory or self.state), *args],
                              capture_output=True, text=True, timeout=3)

    def test_missing_and_durable_bool(self):
        self.assertEqual(self.run_helper("read").stdout, "missing\n")
        for value in ("false", "true", "false"):
            result = self.run_helper("write", value)
            self.assertEqual((result.returncode, result.stdout), (0, "ok\n"))
            self.assertEqual(self.file.read_bytes(), (value + "\n").encode())
            self.assertEqual(self.file.stat().st_mode & 0o777, 0o600)
            self.assertEqual(self.run_helper("read").stdout, value + "\n")
        self.assertEqual(list(self.state.iterdir()), [self.file])

    def test_only_strict_bool(self):
        for value in (b"", b"true", b"false\nextra", b"TRUE\n", b" true\n", b"x" * 8192):
            self.file.write_bytes(value)
            result = self.run_helper("read")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, "")
        self.assertNotEqual(self.run_helper("write", "invalid").returncode, 0)
        self.assertEqual(self.file.read_bytes(), b"x" * 8192)
        self.assertEqual(self.run_helper("write", "false").returncode, 0)

    def test_state_symlink_never_touches_target(self):
        target = self.root / "unrelated"
        target.write_bytes(b"false\n")
        self.file.symlink_to(target)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.assertEqual(target.read_bytes(), b"false\n")
        self.assertTrue(self.file.is_symlink())

    def test_parent_symlink_never_traversed(self):
        alias = self.root / "alias"
        alias.symlink_to(self.state, target_is_directory=True)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args, directory=alias).returncode, 0)
        self.assertFalse(self.file.exists())

    def test_group_or_world_writable_state_rejected(self):
        self.file.write_bytes(b"false\n")
        self.file.chmod(0o666)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.file.chmod(0o600)
        self.state.chmod(0o777)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.assertEqual(self.file.read_bytes(), b"false\n")

    def test_fifo_directory_and_hardlink_rejected(self):
        os.mkfifo(self.file)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.file.unlink()
        self.file.mkdir()
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.file.rmdir()
        target = self.root / "unrelated"
        target.write_bytes(b"false\n")
        os.link(target, self.file)
        for args in (("read",), ("write", "true")):
            self.assertNotEqual(self.run_helper(*args).returncode, 0)
        self.assertEqual(target.read_bytes(), b"false\n")


if __name__ == "__main__":
    unittest.main(verbosity=2)
