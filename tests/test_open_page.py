#!/usr/bin/env python3
"""Guarded internal page shortcuts; only temporary fixture processes."""
import fcntl
import json
import subprocess
import unittest

from test_supervisor import Session, SCRIPT


class PageTests(unittest.TestCase):
    def setUp(self):
        self.s = Session()
        self.addCleanup(self.s.__exit__, None, None, None)

    def cmd(self, page, expected=0, config=None):
        result = subprocess.run([str(SCRIPT), "--config", str(config or self.s.config),
                                 "open-page", page], env=self.s.env,
                                stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=7)
        self.assertEqual(result.returncode, expected, (page, result.stdout, result.stderr))
        return result

    def attempts(self):
        return [event for event in self.s.state()["events"] if event.startswith("page-attempt:")]

    def mutations(self):
        return [event for event in self.s.state()["events"]
                if event.startswith(("show", "hide", "child-", "UNEXPECTED"))]

    def test_inactive_and_invalid_never_launch(self):
        for page in ("search", "wallpaper", "theme", "control", "overview", "openWallpaper", "power"):
            self.cmd(page, 1)
        self.assertEqual(self.attempts(), [])
        self.assertEqual(self.mutations(), [])
        self.assertTrue(self.s.state()["bar"])

    def test_exact_methods_and_idempotent(self):
        self.s.started()
        before = self.mutations()
        modes = {"search": "launcher", "wallpaper": "wallpaper", "theme": "theme",
                 "control": "controlCenter", "overview": "expanded"}
        for page, mode in modes.items():
            self.cmd(page)
            self.assertEqual(self.s.state()["base_mode"], mode)
        self.cmd("overview")
        self.assertEqual(self.s.state()["base_mode"], "expanded")
        self.assertEqual(self.attempts(), ["page-attempt:" + mode for mode in modes.values()] + ["page-attempt:expanded"])
        self.assertEqual(self.mutations(), before)
        self.assertFalse(self.s.state()["bar"])
        self.assertEqual(self.s.state()["events"].count("child-start"), 1)

    def test_other_checkout_invalid_page_and_busy_lock(self):
        self.s.started()
        before = self.mutations()
        other = self.s.base / "different-checkout"; other.mkdir()
        self.cmd("search", 1, other)
        self.cmd("openPanel", 1)
        self.cmd("wallhaven", 1)
        with (self.s.scope / "control.lock").open("r+") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.cmd("theme", 1)
        self.assertEqual(self.attempts(), [])
        self.assertEqual(self.mutations(), before)

    def test_stale_or_pending_journal_never_dispatch(self):
        record = self.s.started()
        before = self.mutations()
        try:
            for invalid in ({**record, "phase": "starting"}, {**record, "transfer_pending": True},
                            {**record, "child": {**record["child"], "stamp": "stale"}},
                            {**record, "guard": {**record["guard"], "argv": "invalid"}},
                            {**record, "sentinel": {**record["sentinel"], "stamp": "stale"}},
                            {**record, "session_stamp": [1, 2]}):
                self.s.journal.write_text(json.dumps(invalid))
                self.cmd("search", 1)
        finally:
            self.s.journal.write_text(json.dumps(record))
        self.assertEqual(self.attempts(), [])
        self.assertEqual(self.mutations(), before)

    def test_locked_native_restored_or_unready_no_dispatch(self):
        self.s.started()
        before = self.mutations()
        self.s.state(locked=True)
        self.cmd("search", 1)
        self.s.state(locked=False, bar=True)
        self.cmd("control", 1)
        self.s.state(bar=False, missing_ipc=True)
        self.cmd("theme", 1)
        self.s.state(missing_ipc=False, native_online=False)
        self.cmd("wallpaper", 1)
        self.s.state(native_online=True)
        self.assertEqual(self.attempts(), [])
        self.assertEqual(self.mutations(), before)

    def test_rejected_page_has_no_native_fallback(self):
        self.s.started()
        before = self.mutations()
        self.s.state(page_reply=False)
        self.cmd("wallpaper", 1)
        self.assertEqual(self.attempts(), ["page-attempt:wallpaper"])
        self.assertEqual(self.mutations(), before)
        self.assertFalse(self.s.state()["bar"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
