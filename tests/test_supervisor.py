#!/usr/bin/env python3
"""End-to-end controller tests: actual executable/locks/processes; only CLIs are fake."""
from concurrent.futures import ThreadPoolExecutor, as_completed
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import traceback

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/tide-island"
FIXTURE = ROOT / "tests/supervisor-bin/fixture"


def proc_record(pid):
    try:
        path = Path(f"/proc/{pid}")
        fields = (path / "stat").read_text().rsplit(") ", 1)[1].split()
        if fields[0] == "Z": return None
        return {"pid": pid, "stamp": fields[19], "argv": hashlib.sha256((path / "cmdline").read_bytes()).hexdigest()}
    except OSError:
        return None


class Session:
    def __init__(self, **overrides):
        self.tmp = tempfile.TemporaryDirectory(prefix="island-control-fixture-")
        self.base = Path(self.tmp.name)
        self.bin = self.base / "bin"; self.bin.mkdir()
        self.runtime = self.base / "run"; self.runtime.mkdir(mode=0o700)
        self.home = self.base / "home"; self.home.mkdir()
        self.fixture = self.base / "fixture.json"
        self.env = {**os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.runtime),
                    "XDG_CONFIG_HOME": str(self.home / ".config"), "XDG_CACHE_HOME": str(self.home / ".cache"),
                    "XDG_DATA_HOME": str(self.home / ".local/share"), "XDG_STATE_HOME": str(self.home / ".local/state"),
                    "WAYLAND_DISPLAY": "wayland-fixture", "PATH": str(self.bin) + ":" + os.environ["PATH"],
                    "TIDE_SUPERVISOR_FIXTURE": "1", "TIDE_FIXTURE_STATE": str(self.fixture), "TIDE_FIXTURE_OWNER_PID": str(os.getpid())}
        self.env.pop("DISPLAY", None); self.env.pop("DBUS_SESSION_BUS_ADDRESS", None)
        self.scope = self.runtime / "tide-island" / hashlib.sha256(str(self.runtime / "wayland-fixture").encode()).hexdigest()[:20]
        self.journal = self.scope / "state.json"
        self.config = self.base / "project"; self.config.mkdir()
        (self.config / "shell.qml").write_text("// synthetic config only\n")
        for name in ("qs", "noctalia-kwe", "busctl"):
            shutil.copy2(FIXTURE, self.bin / name)
        self.fixture.write_text(json.dumps({"bar": True, "locked": False, "native_online": True, "show_fail": False,
            "hide_fail": False, "hide_delay": 0, "bad_status": False, "config_ok": True, "bad_bar": False, "multiple_bars": False,
            "auto_hide": False, "smart_auto_hide": False, "monitor_override": False,
            "noctalia_version": "5.8.0", "qs_version": "0.3.2", "kwin_online": True, "owner": ":1.77", "bad_kwin": False,
            "child": None, "start_time": 0, "manual": False, "missing_ipc": False, "hang_ipc": False,
            "ready_delay": 0, "outputs": 1, "protocol": 1, "lock_on_status": 0, "status_reads": 0, "events": [], **overrides}))

    def __enter__(self): return self

    def state(self, **changes):
        with self.fixture.open("r+") as fp:
            fcntl.flock(fp, fcntl.LOCK_EX)
            data = json.load(fp)
            if changes:
                data.update(changes); fp.seek(0); json.dump(data, fp); fp.truncate()
            return data

    def record(self):
        try: return json.loads(self.journal.read_text())
        except (OSError, ValueError): return {}

    def cmd(self, action, expected=0, timeout=40):
        result = subprocess.run([str(SCRIPT), "--config", str(self.config), action],
                                env=self.env, stdin=subprocess.DEVNULL, text=True, capture_output=True, timeout=timeout)
        if expected is not None:
            assert result.returncode == expected, (action, result.returncode, result.stdout, result.stderr, self.record())
        return result

    def spawn(self, action):
        return subprocess.Popen([str(SCRIPT), "--config", str(self.config), action], env=self.env,
                                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

    def wait_for(self, predicate, timeout=20):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if predicate(): return
            time.sleep(.08)
        raise AssertionError(("timeout", self.record(), self.state()))

    def started(self, starts=1):
        self.cmd("start")
        state = self.state(); record = self.record()
        assert not state["bar"] and state["events"].count("child-start") == starts and record["phase"] == "active"
        assert record["restore"] and proc_record(record["child"]["pid"]) == record["child"]
        assert state["events"].index("island-status") < state["events"].index("hide")
        return record

    def fallback(self, timeout=20, expect_stopped=True):
        self.wait_for(lambda: self.record().get("phase") == "fallback" and self.state()["bar"], timeout)
        st = self.state(); record = self.record()
        assert record["restore"] is False and not record.get("child") and not record.get("guard")
        if expect_stopped and "child-stop" in st["events"] and "show" in st["events"]:
            assert st["events"].index("show") < st["events"].index("child-stop")
        assert not any(e.startswith("UNEXPECTED") for e in st["events"])
        return record

    def __exit__(self, *_):
        # No process outside this fixture is targeted; restore fixture server first.
        try:
            self.state(native_online=True, show_fail=False, bad_status=False, bar=True)
            self.cmd("--rollback", expected=None, timeout=12)
            st = self.state(); r = self.record()
            for rec in (r.get("guard"), r.get("child")):
                if rec and proc_record(rec["pid"]) == rec and rec["pid"] != os.getpid():
                    os.kill(rec["pid"], signal.SIGKILL)
            if st.get("child") and proc_record(st["child"]):
                args = Path(f"/proc/{st['child']}/cmdline").read_bytes()
                if str(self.bin).encode() in args: os.kill(st["child"], signal.SIGKILL)
        finally:
            self.tmp.cleanup()


def start_stop():
    with Session() as s:
        s.cmd("check"); assert not s.state()["events"].count("child-start")
        s.started(); s.cmd("start"); s.cmd("status"); s.cmd("stop"); s.fallback()
        before = s.state()["events"].copy(); s.cmd("--rollback")
        assert s.state()["events"].count("hide") == 1 and s.state()["events"].count("show") == before.count("show")


def reject(**overrides):
    with Session(**overrides) as s:
        s.cmd("start", expected=1)
        result = s.state()
        assert "hide-attempt" not in result["events"] and "child-start" not in result["events"] and "show-attempt" not in result["events"]
        assert result["bar"] == overrides.get("bar", True)


def missing_ipc():
    with Session(missing_ipc=True) as s:
        s.cmd("start", expected=1); s.fallback()
        assert "hide-attempt" not in s.state()["events"] and "child-stop" in s.state()["events"]


def multi_output():
    with Session(outputs=2) as s:
        s.cmd("start", expected=1); s.fallback()
        assert "hide-attempt" not in s.state()["events"]


def unconfirmed_hide():
    with Session(hide_fail=True) as s:
        s.cmd("start", expected=1); s.fallback()
        assert "hide-attempt" in s.state()["events"] and "hide" not in s.state()["events"]


def crash_child():
    with Session() as s:
        r = s.started(); start = time.monotonic(); os.kill(r["child"]["pid"], signal.SIGKILL)
        s.fallback(timeout=10, expect_stopped=False)
        assert time.monotonic()-start < 7, "expected prompt pidfd exit wake"
        assert s.state()["events"].count("child-start") == 1


def crash_supervisor():
    with Session() as s:
        r = s.started(); os.kill(r["guard"]["pid"], signal.SIGKILL)
        result = s.fallback(timeout=12)
        assert "unexpectedly" in result["reason"] and proc_record(r["child"]["pid"]) is None


def crash_guard_during_delayed_hide():
    with Session(hide_delay=1.8) as s:
        proc=s.spawn("start")
        s.wait_for(lambda: "hide-attempt" in s.state()["events"], timeout=15)
        r=s.record(); assert r["restore"] and r["transfer_pending"]
        os.kill(r["guard"]["pid"], signal.SIGKILL)
        out,err=proc.communicate(timeout=15); assert proc.returncode!=0,(out,err)
        s.fallback(timeout=15)
        events=s.state()["events"]
        assert events.index("hide")<events.index("show")<events.index("child-stop"),events
        time.sleep(.5); assert s.state()["bar"]


def crash_hide_worker():
    with Session(hide_delay=1.8) as s:
        proc=s.spawn("start"); s.wait_for(lambda: "hide-attempt" in s.state()["events"], timeout=15)
        r=s.record(); assert r.get("hide_worker") and proc_record(r["hide_worker"]["pid"])==r["hide_worker"]
        os.kill(r["hide_worker"]["pid"],signal.SIGKILL)
        out,err=proc.communicate(timeout=20);assert proc.returncode!=0,(out,err)
        s.fallback(timeout=12)
        time.sleep(2.0); events=s.state()["events"]
        assert s.state()["bar"] and "show" in events and "child-stop" in events
        assert "hide" not in events or events.index("hide")<events.index("show")


def crash_sentinel():
    with Session() as s:
        r = s.started()
        assert r.get("sentinel") and proc_record(r["sentinel"]["pid"]) == r["sentinel"]
        os.kill(r["sentinel"]["pid"], signal.SIGKILL)
        result = s.fallback(timeout=10)
        assert "sentinel exited" in result["reason"] and s.state()["events"].count("child-start") == 1


def supervisor_during_start():
    with Session(ready_delay=3) as s:
        proc = s.spawn("start")
        s.wait_for(lambda: s.record().get("child") is not None, timeout=10)
        r = s.record(); os.kill(r["guard"]["pid"], signal.SIGKILL)
        out, err = proc.communicate(timeout=15)
        assert proc.returncode != 0, (out, err)
        s.wait_for(lambda: s.state()["bar"] and (not proc_record(r["child"]["pid"])), timeout=8)
        assert "hide-attempt" not in s.state()["events"]


def bar_changed_during_start():
    with Session(ready_delay=1.5) as s:
        proc=s.spawn("start"); s.wait_for(lambda: s.record().get("child") is not None, timeout=10)
        s.state(multiple_bars=True)
        out,err=proc.communicate(timeout=25); assert proc.returncode!=0,(out,err)
        s.fallback(); assert "hide-attempt" not in s.state()["events"]


def lock_changed_at_hide():
    with Session(lock_on_status=3) as s:
        s.cmd("start", expected=1); s.fallback()
        assert "hide-attempt" not in s.state()["events"] and s.state()["bar"]


def recovery_write_failure():
    with Session() as s:
        r=s.started(); s.journal.unlink(); s.journal.mkdir()
        os.kill(r["child"]["pid"], signal.SIGKILL)
        s.wait_for(lambda: s.state()["bar"], timeout=8)
        s.journal.rmdir(); s.cmd("--rollback")
        assert s.state()["bar"]


def guard_crash_missing_journal():
    with Session() as s:
        r=s.started(); s.journal.unlink(); os.kill(r["guard"]["pid"],signal.SIGKILL)
        # Missing identity means the sentinel may reveal native, but must not signal an unknown PID.
        s.wait_for(lambda: s.state()["bar"], timeout=10)
        assert proc_record(r["child"]["pid"])==r["child"]
        s.cmd("--rollback"); assert s.state()["bar"]


def runtime_journal_directory_removed():
    with Session() as s:
        r=s.started(); shutil.rmtree(s.scope)
        s.wait_for(lambda: s.state()["bar"] and proc_record(r["child"]["pid"]) is None, timeout=15)
        assert s.state()["events"].index("show") < s.state()["events"].index("child-stop")
        s.cmd("--rollback")


def show_failure_then_retry():
    with Session() as s:
        r=s.started(); s.state(show_fail=True)
        proc=s.spawn("--rollback")
        s.wait_for(lambda: s.record().get("phase")=="recovering",timeout=12)
        assert proc_record(r["child"]["pid"])==r["child"] and not s.state()["bar"]
        s.state(show_fail=False)
        out,err=proc.communicate(timeout=15); assert proc.returncode==0,(out,err)
        s.fallback()


def symlink_journal():
    with Session(bar=False) as s:
        s.scope.mkdir(parents=True, mode=0o700); s.scope.parent.chmod(0o700)
        target=s.base/"not-the-journal";target.write_text("fixture content")
        s.journal.symlink_to(target)
        s.cmd("--rollback"); assert s.state()["bar"] and target.read_text()=="fixture content"


def hung_ipc():
    with Session() as s:
        s.started(); s.state(hang_ipc=True)
        result = s.fallback(timeout=22)
        assert "IPC" in result["reason"] and s.state()["events"].count("child-start") == 1


def native_outage():
    with Session() as s:
        r = s.started(); s.state(native_online=False)
        s.wait_for(lambda: s.record().get("phase") == "recovering", timeout=20)
        assert proc_record(r["child"]["pid"]) == r["child"] and not s.state()["bar"]
        s.state(native_online=True)
        s.fallback(timeout=15)
        assert s.state()["events"].count("child-start") == 1


def dependency_change():
    with Session() as s:
        s.started(); f = s.bin / "qs"; f.write_text(f.read_text() + "\n# replaced package fixture\n")
        result = s.fallback(timeout=22)
        assert "dependency" in result["reason"].lower() and "explicit start required" in result["reason"]
        assert s.state()["events"].count("validate") >= 2 and s.state()["events"].count("child-start") == 1
        s.started(starts=2); s.cmd("stop"); s.fallback()


def incompatible_update():
    with Session() as s:
        s.started(); f = s.bin / "noctalia-kwe"; f.write_text(f.read_text()+"\n# updated fixture\n")
        s.state(noctalia_version="6.0.0")
        result = s.fallback(timeout=22)
        assert "Unverified" in result["reason"] and s.state()["events"].count("child-start") == 1
        s.cmd("start", expected=1)
        assert s.state()["events"].count("child-start") == 1 and s.state()["bar"]


def owner_change():
    with Session() as s:
        s.started(); s.state(owner=":1.88")
        result = s.fallback(timeout=22)
        assert "KWin owner changed" in result["reason"]


def external_restore():
    with Session() as s:
        s.started(); s.state(bar=True)
        result = s.fallback(timeout=22)
        assert "Native bar became visible" in result["reason"] and s.state()["events"].count("hide") == 1


def concurrent():
    with Session(ready_delay=1) as s:
        a=s.spawn("start"); b=s.spawn("start")
        for p in (a,b):
            out,err=p.communicate(timeout=40); assert p.returncode==0, (out,err)
        assert s.state()["events"].count("child-start")==1
        s.cmd("--rollback"); s.fallback()


def during_start():
    with Session(ready_delay=1.2) as s:
        a=s.spawn("start"); s.wait_for(lambda: s.record().get("phase")=="starting")
        b=s.spawn("--rollback")
        for p in (a,b):
            out,err=p.communicate(timeout=40); assert p.returncode==0, (out,err)
        s.fallback(); assert s.state()["events"].count("child-start")==1


def stale_and_invalid_journal():
    with Session(bar=False) as s:
        s.scope.mkdir(parents=True, mode=0o700); s.scope.parent.chmod(0o700)
        record = proc_record(os.getpid())
        s.journal.write_text(json.dumps({"schema":1,"generation":"a"*32,"restore":True,"guard":record,"child":record,
            "script":str(SCRIPT),"qs":str(s.bin/"qs"),"config":str(s.config),"phase":"active"})); s.journal.chmod(0o600)
        s.cmd("--rollback"); s.fallback(); assert proc_record(os.getpid()) == record
        s.state(bar=False); s.journal.write_text("invalid"); s.cmd("--rollback")
        assert s.state()["bar"] and proc_record(os.getpid()) == record


CASES = {
    "start, stop and idempotent rollback": start_stop,
    "initially hidden native bar untouched": lambda: reject(bar=False),
    "locked desktop start refused": lambda: reject(locked=True),
    "unknown Noctalia major": lambda: reject(noctalia_version="6.0.0"),
    "unsupported Quickshell version": lambda: reject(qs_version="0.2.0"),
    "malformed native config": lambda: reject(config_ok=False),
    "ambiguous native bar config": lambda: reject(multiple_bars=True),
    "malformed bar query": lambda: reject(bad_bar=True),
    "native auto-hide rejected": lambda: reject(auto_hide=True),
    "native smart auto-hide rejected": lambda: reject(smart_auto_hide=True),
    "conflicting native per-monitor override rejected": lambda: reject(monitor_override=True),
    "malformed native status": lambda: reject(bad_status=True),
    "bad KWin contract": lambda: reject(bad_kwin=True),
    "manual instance collision": lambda: reject(manual=True),
    "startup missing IPC timeout": missing_ipc,
    "multiple outputs fail closed": multi_output,
    "bar hide not confirmed": unconfirmed_hide,
    "child crash immediate fallback": crash_child,
    "supervisor SIGKILL sentinel fallback": crash_supervisor,
    "guard SIGKILL during delayed hide quiesces transfer": crash_guard_during_delayed_hide,
    "hide worker SIGKILL cannot leave delayed CLI": crash_hide_worker,
    "sentinel SIGKILL triggers guard fallback": crash_sentinel,
    "supervisor death during startup preserves native": supervisor_during_start,
    "native bar count changed during readiness": bar_changed_during_start,
    "symlink journal emergency rollback": symlink_journal,
    "lock changed immediately before hide": lock_changed_at_hide,
    "recovery journal write failure still shows native": recovery_write_failure,
    "runtime journal directory loss with live display restores native": runtime_journal_directory_removed,
    "guard crash missing journal reveals native without unknown signal": guard_crash_missing_journal,
    "bar-show failure retains Island then retries": show_failure_then_retry,
    "live child hung IPC fallback": hung_ipc,
    "Noctalia outage keeps Island until recovery": native_outage,
    "dependency update revalidation and explicit restart": dependency_change,
    "incompatible update remains native": incompatible_update,
    "KWin owner change fallback": owner_change,
    "native restart or external reveal fallback": external_restore,
    "concurrent activation serialized": concurrent,
    "rollback racing startup serialized": during_start,
    "stale and malformed state no unrelated process signal": stale_and_invalid_journal,
}

if __name__ == "__main__":
    selected = sys.argv[1:]
    cases = {name: case for name, case in CASES.items() if not selected or any(term.lower() in name.lower() for term in selected)}
    assert cases
    failures = []
    with ThreadPoolExecutor(max_workers=6) as pool:
        results = {pool.submit(case): name for name, case in cases.items()}
        for future in as_completed(results):
            name=results[future]
            try:
                future.result(); print("PASS", name, flush=True)
            except Exception:
                failures.append(name); print("FAIL", name, flush=True); traceback.print_exc()
    print(f"SUPERVISOR TESTS: {len(cases)-len(failures)}/{len(cases)} passed", flush=True)
    sys.exit(bool(failures))
