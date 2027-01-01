#!/usr/bin/env python3
"""Adversarial controller tests, exact production guard + artificial CLI state only."""
from concurrent.futures import ThreadPoolExecutor, as_completed
import fcntl
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time
import traceback

from test_supervisor import Session, proc_record, SCRIPT

def summary(s):
    st=s.state(); r=s.record()
    return {"bar":st["bar"],"online":st["native_online"],"owner":st["owner"],"locked":st["locked"],
            "phase":r.get("phase"),"reason":r.get("reason"),"events":st["events"]}

def check_not_activated(s, result, label):
    actual=summary(s)
    assert result.returncode != 0, (label, result.stdout.strip(),actual)
    assert "hide-attempt" not in actual["events"] or actual["bar"], actual

def startup_final_native_crash():
    with Session(mutate_on_post_hide_health={"native_online":False,"bar":False}) as s:
        result=s.cmd("start",expected=None)
        evidence=summary(s)
        # Core daemon can recover after its real-world notification crash. No manual core restart is allowed.
        s.state(native_online=True,bar=True)
        s.fallback(timeout=20)
        assert result.returncode!=0,("start returned success after native daemon disappeared during transfer", result.stdout.strip(),evidence)

def startup_final_kwin_owner():
    with Session(mutate_on_post_hide_health={"owner":":1.88"}) as s:
        result=s.cmd("start",expected=None)
        evidence=summary(s)
        s.fallback(timeout=18)
        assert result.returncode!=0,("start returned success after KWin owner changed during transfer",result.stdout.strip(),evidence)

def startup_locked_during_hide():
    with Session(lock_after_hide=True) as s:
        result=s.cmd("start",expected=None)
        evidence=summary(s)
        s.cmd("--rollback",expected=None)
        s.fallback(timeout=12)
        assert result.returncode!=0,("start claimed success after desktop locked during bar-hide",result.stdout.strip(),evidence)

def startup_restarted_core_before_hide_confirmation():
    with Session(native_restart_after_hide=True) as s:
        result=s.cmd("start",expected=1)
        s.fallback(timeout=12)
        evidence=summary(s)
        assert "hide" in evidence["events"] and evidence["bar"] and evidence["phase"]=="fallback"

def startup_socket_replaced():
    with Session(ready_delay=1.5) as s:
        # Cloud AF_UNIX is blocked. Model only the socket-kind predicate using
        # a test-local sitecustomize; real inode replacement and production
        # Runtime/CLI/guard code remain unchanged. No production override.
        shim=s.base/"socket-kind-model"; shim.mkdir()
        (shim/"sitecustomize.py").write_text(
            "import stat\n_real=stat.S_ISSOCK\nstat.S_ISSOCK=lambda mode: _real(mode) or stat.S_ISREG(mode)\n")
        s.env["PYTHONPATH"]=str(shim)
        path=s.runtime/"wayland-fixture"
        path.write_text("first synthetic socket inode")
        original=path.stat().st_ino
        proc=s.spawn("start")
        s.wait_for(lambda: s.record().get("child") is not None,timeout=10)
        replacement=s.runtime/"replacement"; replacement.write_text("replacement inode")
        os.replace(replacement,path)
        assert path.stat().st_ino!=original
        out,err=proc.communicate(timeout=22)
        first=summary(s)
        s.wait_for(lambda:s.record().get("phase")=="fallback",timeout=15)
        after=summary(s)
        assert proc.returncode!=0 and "hide-attempt" not in first["events"] and after["bar"], (
            "Wayland socket inode changed during startup; guard must fail before hide",proc.returncode,out.strip(),first,after)

def frontend_cancel(signal_to_send):
    with Session(ready_delay=1.6) as s:
        proc=s.spawn("start")
        s.wait_for(lambda:s.record().get("child") is not None,timeout=10)
        proc.send_signal(signal_to_send)
        out,err=proc.communicate(timeout=5)
        assert proc.returncode!=0
        s.wait_for(lambda:s.record().get("phase") in ("active","fallback","recovering"),timeout=16)
        evidence=summary(s)
        s.cmd("--rollback",expected=None); s.fallback()
        assert "hide-attempt" not in evidence["events"] and evidence["bar"] and evidence["phase"]!="active",(
            "user canceled start before native bar hide, detached supervisor activated anyway",signal_to_send.name,proc.returncode,evidence)

def frontend_cancel_during_hide():
    with Session(hide_delay=1.8) as s:
        proc=s.spawn("start")
        s.wait_for(lambda:"hide-attempt" in s.state()["events"],timeout=15)
        proc.send_signal(signal.SIGINT)
        out,err=proc.communicate(timeout=16)
        assert proc.returncode!=0,(out,err,summary(s))
        s.fallback(timeout=15)
        events=s.state()["events"]
        assert s.state()["bar"] and "show" in events and "child-stop" in events
        assert "hide" not in events or events.index("hide")<events.index("show")<events.index("child-stop"),events
        time.sleep(.5);assert s.state()["bar"]

def frontend_corrupt_journal_during_start():
    with Session(ready_delay=1.8) as s:
        proc=s.spawn("start")
        s.wait_for(lambda:s.record().get("reason")=="Waiting for owned Island IPC",timeout=10)
        s.journal.write_text("not JSON")
        out,err=proc.communicate(timeout=18)
        assert proc.returncode!=0,(out,err,summary(s))
        s.fallback(timeout=15)
        assert "hide-attempt" not in s.state()["events"],summary(s)

def fifo_journal_rollback():
    with Session(bar=False) as s:
        s.scope.mkdir(parents=True,mode=0o700); s.scope.parent.chmod(0o700)
        os.mkfifo(s.journal,0o600)
        proc=s.spawn("--rollback")
        try:
            try:
                out,err=proc.communicate(timeout=3)
                assert proc.returncode==0 and s.state()["bar"],(proc.returncode,out,err,summary(s))
            except subprocess.TimeoutExpired:
                proc.kill(); proc.communicate()
                raise AssertionError(("rollback hangs opening FIFO journal; native bar still hidden",s.state()["bar"],s.state()["events"]))
        finally:
            s.journal.unlink(missing_ok=True)
            # Test cleanup may use native-show after removing synthetic malformed journal.
            s.cmd("--rollback",expected=0)

def rollback_marker_with_denied_pidfd_signal():
    with Session() as s:
        r=s.started()
        shim=s.base/"deny-signal";shim.mkdir()
        (shim/"sitecustomize.py").write_text(
            "import signal\ndef deny(*a,**k): raise PermissionError('synthetic signal denied')\nsignal.pidfd_send_signal=deny\n")
        # Only the rollback frontend gets this denial; the guard/sentinel started
        # before the shim was added and still own their normal pidfd signaling.
        s.env["PYTHONPATH"]=str(shim)
        result=s.cmd("--rollback",expected=0,timeout=18)
        s.fallback(timeout=12)
        assert proc_record(r["child"]["pid"]) is None
        assert not (s.scope/("rollback."+r["generation"])).exists()
        before=s.state()["events"].copy()
        s.cmd("--rollback",expected=0)
        assert before==s.state()["events"],summary(s)

def corrupt_marker_rollback(kind):
    with Session() as s:
        r=s.started(); marker=s.scope/("rollback."+r["generation"])
        target=s.base/"untouched"; target.write_text("not a rollback marker")
        if kind=="fifo": os.mkfifo(marker,0o600)
        elif kind=="symlink": marker.symlink_to(target)
        else: marker.write_text("invalid marker")
        s.cmd("--rollback",expected=0,timeout=12);s.fallback()
        assert target.read_text()=="not a rollback marker"
        assert not marker.exists() and proc_record(r["child"]["pid"]) is None

def stale_marker_does_not_stop_current_generation():
    with Session() as s:
        r=s.started()
        marker=s.scope/("rollback."+("a"*32 if r["generation"]!="a"*32 else "b"*32))
        marker.touch(mode=0o600)
        # Must survive one health wake; only current generation markers carry authority.
        time.sleep(9)
        assert s.record().get("phase")=="active" and not s.state()["bar"],summary(s)
        assert proc_record(r["child"]["pid"])==r["child"]
        s.cmd("--rollback");s.fallback()

def rapid_toggle_burst():
    with Session(ready_delay=.25) as s:
        procs=[s.spawn("toggle") for i in range(4)]
        for p in procs:
            out,err=p.communicate(timeout=44)
            assert p.returncode==0,(p.returncode,out,err,summary(s))
        s.fallback(timeout=12)
        e=s.state()["events"]
        assert e.count("child-start")==2 and e.count("hide")==2 and e.count("show")==2 and e.count("child-stop")==2,e
        first=e.index("hide");show=e.index("show",first); stop=e.index("child-stop",show); second=e.index("hide",stop)
        assert first<show<stop<second<e.index("show",second)<e.index("child-stop",second),e

def explicit_rollback_after_external_native_restart():
    with Session() as s:
        r=s.started()
        s.state(native_online=False)
        s.wait_for(lambda:s.record().get("phase")=="recovering",timeout=20)
        assert proc_record(r["child"]["pid"])==r["child"],summary(s)
        # Native process's normal restart reveals its default bar, with no show command needed.
        s.state(native_online=True,bar=True)
        s.fallback(timeout=12)
        assert s.state()["events"].count("child-start")==1

def lost_backing_window():
    with Session() as s:
        r=s.started(); s.state(status_override={"ready":False})
        s.fallback(timeout=20)
        assert proc_record(r["child"]["pid"]) is None and s.state()["bar"]

def hotplug_output_live():
    with Session() as s:
        r=s.started(); s.state(outputs=2)
        s.fallback(timeout=18)
        assert "Single output required" in s.record()["reason"],summary(s)
        assert proc_record(r["child"]["pid"]) is None

def native_status_changed_schema_during_stop():
    with Session() as s:
        r=s.started(); s.state(native_status_override={"locked":"unknown"})
        s.cmd("stop"); s.fallback()
        assert proc_record(r["child"]["pid"]) is None

def status_incompatible(payload):
    with Session(status_override=payload) as s:
        result=s.cmd("start",expected=1);s.fallback()
        assert "hide-attempt" not in s.state()["events"],summary(s)

def invalid_effective_bar_table():
    with Session(bar_text='order=["main"]\n[main]\nenabled=true\nauto_hide=false\nsmart_auto_hide=false\n[main.monitor]\ntest="not a table"') as s:
        result=s.cmd("start",expected=1)
        assert s.state()["bar"] and "hide-attempt" not in s.state()["events"] and "child-start" not in s.state()["events"]

def corrupt_journal_symlink_after_active():
    with Session() as s:
        r=s.started()
        target=s.base/"unrelated"; target.write_text("unchanged fixture")
        s.journal.unlink(); s.journal.symlink_to(target)
        s.wait_for(lambda:s.state()["bar"] and proc_record(r["child"]["pid"]) is None,timeout=18)
        assert target.read_text()=="unchanged fixture"

def locked_control_serializes():
    with Session() as s:
        s.scope.mkdir(parents=True,mode=0o700);s.scope.parent.chmod(0o700)
        with (s.scope/"control.lock").open("w") as lock:
            os.chmod(lock.name,0o600)
            fcntl.flock(lock,fcntl.LOCK_EX)
            proc=s.spawn("start"); time.sleep(.5)
            assert proc.poll() is None and "child-start" not in s.state()["events"]
            fcntl.flock(lock,fcntl.LOCK_UN)
            out,err=proc.communicate(timeout=25)
            assert proc.returncode==0,(out,err)
        s.cmd("--rollback");s.fallback()

CASES={
 "startup_native_outage_after_hide_before_active": startup_final_native_crash,
 "startup_KWin_owner_swap_after_hide_before_active": startup_final_kwin_owner,
 "startup_locks_during_hide": startup_locked_during_hide,
 "Noctalia_restart_before_hide_confirmation": startup_restarted_core_before_hide_confirmation,
 "Wayland_socket_replaced_before_hide": startup_socket_replaced,
 "Ctrl_C_canceled_start_must_not_activate":lambda:frontend_cancel(signal.SIGINT),
 "TERM_canceled_start_must_not_activate":lambda:frontend_cancel(signal.SIGTERM),
 "cancel_during_delayed_hide_restores_first":frontend_cancel_during_hide,
 "frontend_corrupt_journal_cancels_pending_activation":frontend_corrupt_journal_during_start,
 "FIFO_corrupt_journal_rollback_must_not_hang":fifo_journal_rollback,
 "rollback_marker_cooperates_on_pidfd_denial":rollback_marker_with_denied_pidfd_signal,
 "rollback_replaces_corrupt_FIFO_marker":lambda:corrupt_marker_rollback("fifo"),
 "rollback_replaces_corrupt_symlink_marker":lambda:corrupt_marker_rollback("symlink"),
 "rollback_replaces_invalid_nonempty_marker":lambda:corrupt_marker_rollback("nonempty"),
 "stale_generation_marker_ignored":stale_marker_does_not_stop_current_generation,
 "four_rapid_toggles":rapid_toggle_burst,
 "native_crash_reappears_while_active":explicit_rollback_after_external_native_restart,
 "backing_window_lost_while_active":lost_backing_window,
 "external_monitor_hotplug_while_active":hotplug_output_live,
 "native_locked_schema_changed_on_stop":native_status_changed_schema_during_stop,
 "new_protocol_version_after_update":lambda:status_incompatible({"protocol":2}),
 "pill_entirely_offscreen":lambda:status_incompatible({"pill":{"x":1300,"y":8,"width":100,"height":32}}),
 "invalid_workspace_contract":lambda:status_incompatible({"workspace":0}),
 "negative_reserve_rejected":lambda:status_incompatible({"reservedTop":-1}),
 "reserve_outside_surface_rejected":lambda:status_incompatible({"reservedTop":674}),
 "unknown_monitor_override_schema":invalid_effective_bar_table,
 "journal_symlink_replaced_while_active":corrupt_journal_symlink_after_active,
 "held_control_lock_serializes":locked_control_serializes,
}
if __name__=="__main__":
    selected=sys.argv[1:]
    cases={name:case for name,case in CASES.items() if not selected or any(term.lower() in name.lower() for term in selected)}
    failures=[]
    with ThreadPoolExecutor(max_workers=4) as pool:
        jobs={pool.submit(case):name for name,case in cases.items()}
        for future in as_completed(jobs):
            name=jobs[future]
            try: future.result(); print("PASS",name,flush=True)
            except Exception:
                failures.append(name);print("FAIL",name,flush=True);traceback.print_exc()
    print(f"CHAOS SCENARIOS: {len(cases)-len(failures)}/{len(cases)} passed; failures: {', '.join(failures)}",flush=True)
    sys.exit(bool(failures))
