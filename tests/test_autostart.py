#!/usr/bin/env python3
"""Autostart lifecycle tests, no actual bus/systemd/session changes."""
from contextlib import nullcontext
import os
from pathlib import Path
import runpy
import sys
import unittest
from unittest.mock import patch, Mock

ROOT=Path(__file__).resolve().parents[1]
main=runpy.run_path(str(ROOT/"scripts/tide-autostart"))["main"]
M=main.__globals__
Failure=M["Failure"]


class AutostartTests(unittest.TestCase):
    def setUp(self):
        self.rt=Mock()
        self.rt.lock.side_effect=lambda *args, **kwargs: nullcontext()
        self.rt.load.return_value=None
        self.rt.session_alive.return_value=True
        self.rt.socket_stamp=(1,2)
        self.group="/user.slice/user-1000.slice/user@1000.service/app.slice/tide-island-autostart.service"
        self.calls=[]
        self.child=Mock()
        self.child.wait.return_value=0
        self.identity=({"pid":100,"stamp":"1"},(1,2),":1.5")
        self.controller={
            "Runtime":Mock(return_value=self.rt), "owned_guard":lambda d: bool(d and d.get("guard")),
            "owned_child":lambda d:False, "pending_alive":lambda d:False,
            "independent_preflight":Mock(), "idle_instance":Mock(return_value=True),
            "same_process":lambda r:False, "request_stop":Mock(),
        }
        self.patches=[
            patch.dict(os.environ,{"XDG_SESSION_TYPE":"wayland","XDG_CURRENT_DESKTOP":"KineticWE","XDG_SESSION_DESKTOP":"KineticWE"}),
            patch.object(sys,"argv",["tide-autostart","--independent-notifications"]),
            patch.dict(M,{"C":self.controller,"session_identity":Mock(return_value=self.identity),
                          "native_ready":Mock(return_value=True),"cgroup":Mock(return_value=self.group),
                          "members_alive":Mock(return_value=False)}),
            patch("subprocess.Popen",return_value=self.child),
            patch("signal.signal"), patch("time.sleep"),
        ]
        for p in self.patches: p.start(); self.addCleanup(p.stop)

    def test_wrong_session(self):
        with patch.dict(os.environ,{"XDG_CURRENT_DESKTOP":"KDE"}):
            with self.assertRaises(Failure): main()
        M["session_identity"].assert_not_called()

    def test_wrong_cgroup(self):
        M["cgroup"].return_value="/user.slice/app.slice/terminal.scope"
        with self.assertRaises(Failure): main()

    def test_duplicate_managed(self):
        self.rt.load.return_value={"guard":True,"restore":True}
        self.assertEqual(main(),0)
        self.controller["independent_preflight"].assert_not_called()
        self.child.wait.assert_not_called()

    def test_one_guarded_start_no_update(self):
        self.assertEqual(main(),0)
        self.controller["independent_preflight"].assert_called_once_with(require_free=True)
        self.child.wait.assert_called_once()
        import subprocess
        args=subprocess.Popen.call_args.args[0]
        self.assertEqual(args,[str(ROOT/"scripts/tide-island"),"start","--independent-notifications"])

    def test_competing_owner_refused(self):
        self.controller["independent_preflight"].side_effect=Failure("occupied")
        with self.assertRaises(Failure): main()
        self.child.wait.assert_not_called()

    def test_nonmanaged_instance_refused(self):
        self.controller["idle_instance"].return_value=False
        with self.assertRaises(Failure): main()
        self.child.wait.assert_not_called()

    def test_readiness_timeout_no_restart(self):
        M["native_ready"].return_value=False
        with patch("time.monotonic",side_effect=[0,1,61]):
            self.assertEqual(main(),0)
        self.child.wait.assert_not_called()

    def test_session_identity_changes_refused(self):
        M["native_ready"].return_value=False
        M["session_identity"].side_effect=[self.identity,({"pid":101,"stamp":"2"},(1,3),":1.6")]
        with self.assertRaises(Failure): main()
        self.child.wait.assert_not_called()

    def test_sigterm_stops_only_owned_generation(self):
        import signal, subprocess
        callbacks={}
        data={"guard":{"pid":123},"generation":"a"*32,"config":str(ROOT),"session_stamp":(1,2)}
        self.rt.load.side_effect=[None,data,data]
        M["members_alive"].side_effect=[True,False]
        self.child.poll.return_value=None
        def wait():
            callbacks[signal.SIGTERM]()
            return 0
        self.child.wait.side_effect=wait
        with patch("signal.signal",side_effect=lambda number,fn:callbacks.update({number:fn})), patch("subprocess.run") as run:
            self.assertEqual(main(),0)
            self.child.terminate.assert_called_once()
            self.controller["request_stop"].assert_called_once_with(self.rt,data)
            self.rt.lock.assert_called_once_with("control.lock",seconds=3)
            run.assert_not_called()

    def test_sigterm_never_stops_different_generation(self):
        import signal
        callbacks={}
        data={"guard":{"pid":123},"generation":"a"*32,"config":str(ROOT),"session_stamp":(1,2)}
        other=dict(data,generation="b"*32)
        self.rt.load.side_effect=[None,data,other]
        M["members_alive"].side_effect=[True,False]
        def wait():
            callbacks[signal.SIGTERM]()
            return 0
        self.child.wait.side_effect=wait
        with patch("signal.signal",side_effect=lambda number,fn:callbacks.update({number:fn})), patch("subprocess.run") as run:
            self.assertEqual(main(),0)
            self.controller["request_stop"].assert_not_called()
            run.assert_not_called()

    def test_cancel_during_preflight_never_spawns(self):
        import signal, subprocess
        callbacks={}
        self.controller["independent_preflight"].side_effect=lambda **kw:callbacks[signal.SIGTERM]()
        with patch("signal.signal",side_effect=lambda number,fn:callbacks.update({number:fn})):
            self.assertEqual(main(),0)
            subprocess.Popen.assert_not_called()

    def test_cancel_during_popen_terminates_frontend(self):
        import signal, subprocess
        callbacks={}
        self.child.poll.return_value=None
        def spawn(*args,**kwargs):
            callbacks[signal.SIGTERM]()
            return self.child
        subprocess.Popen.side_effect=spawn
        with patch("signal.signal",side_effect=lambda number,fn:callbacks.update({number:fn})):
            self.assertEqual(main(),0)
            self.child.terminate.assert_called_once()

    def test_stale_prior_session_restore_permits_controller_recovery(self):
        self.rt.load.return_value={"restore":True,"session_stamp":(9,9)}
        self.assertEqual(main(),0)
        self.child.wait.assert_called_once()

    def test_stale_prior_session_with_pending_or_live_process_refuses(self):
        import subprocess
        for extra in ({"transfer_pending":True},{"launch_pending":True},{"sentinel":{"pid":123}}):
            with self.subTest(extra=extra):
                self.rt.load.return_value={"restore":True,"session_stamp":(9,9),**extra}
                self.controller["same_process"]=lambda r:bool(r)
                with patch("time.monotonic",side_effect=[0,1,61]):
                    self.assertEqual(main(),0)
                subprocess.Popen.assert_not_called()

    def test_prior_session_recovery_overlaps_login(self):
        import subprocess
        busy={"restore":True,"guard":{"pid":123},"session_stamp":(9,9)}
        settled={"restore":False,"session_stamp":(9,9)}
        self.rt.load.side_effect=[busy,busy,settled,settled]
        self.assertEqual(main(),0)
        subprocess.Popen.assert_called_once()
        self.controller["request_stop"].assert_not_called()

    def test_prior_session_wait_never_adopts_current_generation(self):
        import subprocess
        busy={"restore":True,"guard":{"pid":123},"session_stamp":(9,9)}
        current=dict(busy,session_stamp=(1,2))
        self.rt.load.side_effect=[busy,current]
        self.assertEqual(main(),0)
        subprocess.Popen.assert_not_called()

    def test_ambiguous_stamp_does_not_wait_or_start(self):
        import subprocess
        self.rt.load.return_value={"restore":True,"guard":{"pid":123},"session_stamp":"malformed"}
        self.assertEqual(main(),0)
        subprocess.Popen.assert_not_called()

    def test_stop_checks_generation_after_lock_acquisition(self):
        data={"guard":{"pid":123},"generation":"a"*32,"config":str(ROOT),"session_stamp":(1,2)}
        self.rt.load.return_value=data
        def lock(*args,**kwargs):
            self.rt.load.return_value=dict(data,generation="b"*32)
            return nullcontext()
        self.rt.lock.side_effect=lock
        M["stop_generation"](self.rt,"a"*32,self.group)
        self.controller["request_stop"].assert_not_called()

    def test_unit_session_lifecycle(self):
        unit=(ROOT/"scripts/systemd/tide-island-autostart.service").read_text()
        self.assertIn("WantedBy=kineticwe-session.target",unit)
        self.assertIn("PartOf=kineticwe-session.target graphical-session.target",unit)
        self.assertIn("Type=simple",unit)
        self.assertIn("Restart=no",unit)
        self.assertIn("KillMode=mixed",unit)
        self.assertNotIn("update",unit)
        self.assertNotIn("After=",unit)


if __name__=="__main__":
    unittest.main(verbosity=2)
