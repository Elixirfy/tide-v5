#!/usr/bin/env python3
"""Updater entry-point tests with real local Git repositories and synthetic desktop CLIs."""
import os
from pathlib import Path
import shutil
import subprocess
import unittest

from test_supervisor import Session, SCRIPT

URL = "https://github.com/Elixirfy/tide-v5.git"
GIT = shutil.which("git")


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.s = Session()
        self.addCleanup(self.s.__exit__, None, None, None)
        self.repo = self.s.config
        self.remote = self.s.base / "remote"
        self.remote.mkdir()
        self.git(self.remote, "init", "-b", "main")
        (self.remote / "scripts").mkdir()
        shutil.copy2(SCRIPT, self.remote / "scripts/tide-island")
        (self.remote / "shell.qml").write_text("// fixture\n")
        self.commit(self.remote, "initial")
        self.git(self.repo, "init", "-b", "main")
        self.git(self.repo, "fetch", str(self.remote), "main")
        self.git(self.repo, "reset", "--hard", "FETCH_HEAD")
        self.git(self.repo, "remote", "add", "origin", URL)
        self.old = self.git(self.repo, "rev-parse", "HEAD")
        self.s.env["UPDATE_FIXTURE_REMOTE"] = str(self.remote)
        wrapper = self.s.bin / "git"
        wrapper.write_text(f'''#!/usr/bin/env python3
import os, sys
args = sys.argv[1:]
if "fetch" in args:
    assert args[-3] == {URL!r} and args[-2] == "refs/heads/main:refs/remotes/origin/main" and args[-1].startswith("refs/heads/main:refs/tide-update/"), args
    args[-3] = os.environ["UPDATE_FIXTURE_REMOTE"]
os.execv({GIT!r}, [{GIT!r}, *args])
''')
        wrapper.chmod(0o700)

    def git(self, repo, *args):
        return subprocess.check_output([GIT, "-C", str(repo), "-c", "user.email=fixture@example.invalid",
                                        "-c", "user.name=Fixture", *args], text=True,
                                       stderr=subprocess.STDOUT).strip()

    def commit(self, repo, message):
        self.git(repo, "add", ".")
        self.git(repo, "commit", "-m", message)
        return self.git(repo, "rev-parse", "HEAD")

    def advance(self):
        (self.remote / "shell.qml").write_text("// update\n")
        return self.commit(self.remote, "update")

    def cmd(self, action, expected=0):
        result = subprocess.run([str(self.repo / "scripts/tide-island"), action],
                                env=self.s.env, text=True, capture_output=True, timeout=40)
        self.assertEqual(result.returncode, expected, (result.stdout, result.stderr))
        return result

    def test_current_active_untouched(self):
        self.cmd("start")
        self.assertIn("already up to date", self.cmd("update").stdout)
        self.assertFalse(self.s.state()["bar"])
        self.assertNotIn("show", self.s.state()["events"])

    def test_fast_forward_while_active(self):
        target = self.advance()
        self.cmd("start")
        self.assertIn("Noctalia retained", self.cmd("update").stdout)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), target)
        self.assertEqual(self.git(self.repo, "rev-parse", "origin/main"), target)
        self.s.fallback()

    def test_dirty_and_divergent(self):
        self.advance()
        (self.repo / "shell.qml").write_text("// local\n")
        self.cmd("update", 1)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), self.old)
        self.commit(self.repo, "local")
        result = self.cmd("update", 1)
        self.assertIn("history differs", result.stderr)

    def test_failed_preflight(self):
        target = self.advance()
        self.s.state(config_ok=False)
        self.assertIn("Compatibility check failed", self.cmd("update", 1).stderr)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), target)
        self.assertTrue(self.s.state()["bar"])

    def test_hidden_index_changes_refused(self):
        self.advance()
        for flag in ("--assume-unchanged", "--skip-worktree"):
            self.git(self.repo, "update-index", flag, "shell.qml")
            self.assertIn("full checkout", self.cmd("update", 1).stderr)
            self.git(self.repo, "update-index", "--no-" + flag[2:], "shell.qml")

    def test_fresh_controller_checked(self):
        script = self.remote / "scripts/tide-island"
        script.write_text(script.read_text().replace("Read-only compatibility preflight passed", "NEW controller checked"))
        self.commit(self.remote, "new controller")
        self.assertIn("NEW controller checked", self.cmd("update").stdout)

    def test_manual_instance_never_updated(self):
        self.advance()
        self.s.state(manual=True)
        self.cmd("update", 1)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), self.old)

    def test_external_launcher_update_and_start(self):
        launcher = self.s.base / "tide-launch"
        shutil.copy2(SCRIPT.parent / "tide-launch", launcher)
        self.s.env["TIDE_ISLAND_DIR"] = str(self.repo)
        def launch():
            result = subprocess.run([str(launcher)], env=self.s.env, text=True,
                                    capture_output=True, timeout=45)
            self.assertEqual(result.returncode, 0, (result.stdout, result.stderr))
        self.cmd("start")
        launch()
        self.assertEqual(self.s.state()["events"].count("child-start"), 1)
        target = self.advance()
        launch()
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), target)
        self.assertEqual(self.s.state()["events"].count("child-start"), 2)
        self.assertFalse(self.s.state()["bar"])

    def test_rollback_failure_never_updated(self):
        self.advance()
        self.cmd("start")
        self.s.state(show_fail=True)
        self.cmd("update", 1)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), self.old)
        self.s.state(show_fail=False)


if __name__ == "__main__":
    unittest.main(verbosity=2)
