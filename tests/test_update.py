#!/usr/bin/env python3
"""Updater entry-point tests with real local Git repositories and synthetic desktop CLIs."""
import os
from pathlib import Path
import shutil
import subprocess
import unittest

from test_supervisor import Session, SCRIPT, proc_record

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
        (self.remote / "services").mkdir()
        (self.remote / "services/independent_notification_server.py").write_text(
            "import ctypes, signal, os\np=os.getppid()\n"
            "assert ctypes.CDLL(None).prctl(1,signal.SIGKILL,0,0,0)==0\n"
            "if os.getppid()!=p: raise SystemExit(1)\nwhile True: signal.pause()\n")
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

    def cmd(self, action, expected=0, independent=False):
        args=[str(self.repo / "scripts/tide-island"), action]+(["--independent-notifications"] if independent else [])
        result = subprocess.run(args,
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

    def independent_launch(self, expected=0):
        launcher = self.s.base / "external-independent-launch"
        shutil.copy2(SCRIPT.parent / "tide-launch", launcher)
        self.s.env["TIDE_ISLAND_DIR"] = str(self.repo)
        result = subprocess.run([str(launcher), "--independent-notifications"], env=self.s.env,
                                text=True, capture_output=True, timeout=70)
        self.assertEqual(result.returncode, expected, (result.stdout, result.stderr))
        return result

    def start_independent(self):
        self.s.state(notification_config="false")
        self.cmd("start", independent=True)
        return self.s.record()["notification_receiver"]["pid"]

    def test_independent_no_update_then_update_active(self):
        old_receiver=self.start_independent()
        self.independent_launch()
        self.assertEqual(self.s.record()["notification_receiver"]["pid"], old_receiver)
        self.assertNotIn("show", self.s.state()["events"])
        target=self.advance()
        self.independent_launch()
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),target)
        self.assertTrue(self.s.record()["independent_notifications"])
        self.assertFalse(self.s.state()["bar"])
        self.assertNotEqual(self.s.record()["notification_receiver"]["pid"],old_receiver)
        self.assertIsNone(proc_record(old_receiver))
        self.assertEqual(self.s.state()["notification_config"],"false")

    def test_independent_dirty_diverged_and_default_refusal(self):
        old_receiver=self.start_independent()
        self.advance()
        self.cmd("update",1)
        (self.repo/"shell.qml").write_text("// dirty\n")
        self.cmd("update",1,independent=True)
        self.commit(self.repo,"diverged")
        head=self.git(self.repo,"rev-parse","HEAD")
        self.cmd("update",1,independent=True)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),head)
        self.assertEqual(self.s.record()["notification_receiver"]["pid"],old_receiver)
        self.assertFalse(self.s.state()["bar"])

    def test_independent_conflicting_owner(self):
        self.advance()
        self.s.state(notification_config="false",notification_competitor=os.getpid())
        self.cmd("update",1,independent=True)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),self.old)
        self.assertEqual(self.s.state()["notification_competitor"],os.getpid())
        self.assertTrue(self.s.state()["bar"])

    def test_independent_pending_rollback_refuses_noop_update_and_start(self):
        self.start_independent()
        marker=self.s.scope/("rollback."+self.s.record()["generation"])
        marker.touch(mode=0o600)
        self.cmd("update",1,independent=True)
        self.cmd("start",1,independent=True)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),self.old)
        self.s.fallback(timeout=20)

    def test_independent_rollback_failure(self):
        receiver=self.start_independent()
        self.advance()
        self.s.state(show_fail=True)
        self.cmd("update",1,independent=True)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),self.old)
        self.assertTrue(proc_record(receiver))
        self.s.state(show_fail=False)

    def test_independent_new_check_failure_no_start(self):
        receiver=self.start_independent()
        script=self.remote/"scripts/tide-island"
        script.write_text(script.read_text().replace('if action == "check":\n',
                'if action == "check":\n            required(not args.independent_notifications, "synthetic independent check failure")\n'))
        target=self.commit(self.remote,"check failure")
        self.independent_launch(expected=1)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),target)
        self.assertTrue(self.s.state()["bar"])
        self.assertIsNone(proc_record(receiver))
        self.assertFalse(self.s.record()["restore"])
        self.assertEqual(self.s.state()["notification_config"],"false")

    def test_independent_new_start_failure_fallback(self):
        receiver=self.start_independent()
        target=self.advance()
        self.s.state(hide_fail=True)
        self.independent_launch(expected=1)
        self.assertEqual(self.git(self.repo,"rev-parse","HEAD"),target)
        self.s.fallback()
        self.assertIsNone(proc_record(receiver))
        self.assertFalse(self.s.state().get("receiver"))
        self.assertEqual(self.s.state()["notification_config"],"false")

    def test_rollback_failure_never_updated(self):
        self.advance()
        self.cmd("start")
        self.s.state(show_fail=True)
        self.cmd("update", 1)
        self.assertEqual(self.git(self.repo, "rev-parse", "HEAD"), self.old)
        self.s.state(show_fail=False)


if __name__ == "__main__":
    unittest.main(verbosity=2)
