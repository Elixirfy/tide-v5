#!/usr/bin/env python3
"""Synthetic CLI ownership gate tests. Never acquire a real D-Bus name."""
import os
import signal
import subprocess
import sys
import unittest
from pathlib import Path
from test_supervisor import Session, SCRIPT, proc_record


class ManualHandoffTests(unittest.TestCase):
    def command(self, s, *args, expected=0):
        result = subprocess.run([str(SCRIPT), "--config", str(s.config), *args],
                                env=s.env, capture_output=True, text=True, timeout=35)
        self.assertEqual(result.returncode, expected, result.stderr)
        return result

    def setup_receiver(self, s):
        services = s.config / "services"
        services.mkdir()
        (services / "independent_notification_server.py").write_text(
            "import ctypes, signal, os\np=os.getppid()\n"
            "assert ctypes.CDLL(None).prctl(1,signal.SIGKILL,0,0,0)==0\n"
            "if os.getppid()!=p: raise SystemExit(1)\nwhile True: signal.pause()\n")

    def test_default_scrubs_environment(self):
        with Session() as s:
            s.env["TIDE_INDEPENDENT_NOTIFICATIONS"] = "1"
            s.started()
            self.assertFalse(s.state()["independent_fixture"])
            s.cmd("stop")
            s.fallback()

    def test_refuse_native_or_competitor_or_malformed(self):
        for overrides in ({}, {"notification_config":"false","notification_competitor":os.getpid()},
                          {"notification_config":"false","notification_bus_bad":True}):
            with self.subTest(overrides=overrides), Session(**overrides) as s:
                self.command(s, "start", "--independent-notifications", expected=1)
                self.assertNotIn("hide-attempt", s.state()["events"])
                self.assertNotIn("child-start", s.state()["events"])

    def test_manual_opt_in_and_rollback(self):
        with Session(notification_config="false") as s:
            self.setup_receiver(s)
            self.command(s, "check", "--independent-notifications")
            self.command(s, "start", "--independent-notifications")
            self.assertEqual(s.record()["phase"], "active")
            self.assertTrue(s.record()["notification_receiver"])
            self.command(s, "start", expected=1)
            s.cmd("stop")
            result=s.fallback()
            self.assertIn("manually disabled", result["reason"])
            self.assertEqual(s.state()["notification_config"],"false")

    def test_hard_kill_receiver_and_fallback(self):
        with Session(notification_config="false") as s:
            self.setup_receiver(s)
            self.command(s,"start","--independent-notifications")
            data=s.record()
            receiver=data["notification_receiver"]["pid"]
            os.kill(data["child"]["pid"],signal.SIGKILL)
            s.fallback(expect_stopped=False)
            s.wait_for(lambda: proc_record(receiver) is None, timeout=5)
            self.assertEqual(s.state()["notification_config"],"false")

    def test_default_refuses_manually_disabled_native(self):
        with Session(notification_config="false") as s:
            self.command(s,"start",expected=1)
            self.assertNotIn("child-start",s.state()["events"])
            self.assertNotIn("hide-attempt",s.state()["events"])

    def test_hard_kill_guard_and_fallback(self):
        with Session(notification_config="false") as s:
            self.setup_receiver(s)
            self.command(s,"start","--independent-notifications")
            data=s.record()
            receiver=data["notification_receiver"]["pid"]
            os.kill(data["guard"]["pid"],signal.SIGKILL)
            s.fallback()
            s.wait_for(lambda: proc_record(receiver) is None, timeout=5)
            self.assertEqual(s.state()["notification_config"],"false")

    def test_update_refuses_active_independent(self):
        with Session(notification_config="false") as s:
            self.setup_receiver(s)
            self.command(s,"start","--independent-notifications")
            result=self.command(s,"update",expected=1)
            self.assertIn("Stop independent Island explicitly",result.stderr)
            self.assertEqual(s.record()["phase"],"active")
            self.assertFalse(s.state()["bar"])
            s.cmd("stop")
            s.fallback()

    def test_competitor_on_post_hide(self):
        with Session(notification_config="false",mutate_on_post_hide_health={"notification_competitor":os.getpid()}) as s:
            self.setup_receiver(s)
            self.command(s,"start","--independent-notifications",expected=1)
            s.fallback()
            self.assertEqual(s.state()["notification_competitor"],os.getpid())

if __name__ == "__main__":
    unittest.main(verbosity=2)
