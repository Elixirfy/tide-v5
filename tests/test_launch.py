#!/usr/bin/env python3
"""External launcher tests: synthetic controller scripts, no Git or desktop writes."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

WRAPPER = Path(__file__).resolve().parents[1] / "scripts/tide-launch"


class LaunchTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="tide-launch-")
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.project = self.base / "project with spaces"
        self.script = self.project / "scripts/tide-island"
        self.script.parent.mkdir(parents=True)
        self.launcher = self.base / "external-launch"
        shutil.copy2(WRAPPER, self.launcher)
        self.events = self.base / "events"
        self.env = dict(os.environ, TIDE_ISLAND_DIR=str(self.project),
                        XDG_RUNTIME_DIR=str(self.base / "runtime"), TIDE_EVENTS=str(self.events))

    def controller(self, code):
        self.script.write_text("#!/bin/sh\nset -eu\n" + code)
        self.script.chmod(0o700)

    def launch(self, expected=0, *args):
        result = subprocess.run([str(self.launcher), *args], cwd="/tmp", env=self.env,
                                text=True, capture_output=True, timeout=10)
        self.assertEqual(result.returncode, expected, (result.stdout, result.stderr))
        return result

    def log(self):
        return self.events.read_text().splitlines() if self.events.exists() else []

    def test_no_update_then_start(self):
        self.controller('printf "%s\\n" "$1" >> "$TIDE_EVENTS"\n')
        self.launch()
        self.assertEqual(self.log(), ["update", "start"])

    def test_explicit_independent_flag_forwarded(self):
        self.controller('printf "%s %s\\n" "$1" "$2" >> "$TIDE_EVENTS"\n')
        self.launch(0, "--independent-notifications")
        self.assertEqual(self.log(), ["update --independent-notifications", "start --independent-notifications"])

    def test_invalid_flag_refused(self):
        self.controller('exit 0\n')
        self.launch(1, "--unknown")
        self.launch(1, "--independent-notifications", "--unknown")
        self.assertEqual(self.log(), [])

    def test_new_controller_executed(self):
        self.controller('''[ "$1" = update ]
printf 'old update\\n' >> "$TIDE_EVENTS"
cat > "$0.new" <<'EOF'
#!/bin/sh
[ "$1" = start ] || exit 1
printf 'new start\\n' >> "$TIDE_EVENTS"
EOF
chmod 700 "$0.new"
mv "$0.new" "$0"
''')
        self.launch()
        self.assertEqual(self.log(), ["old update", "new start"])

    def test_update_failure(self):
        self.controller('printf "%s\\n" "$1" >> "$TIDE_EVENTS"\nexit 19\n')
        self.assertIn("startup not attempted", self.launch(19).stderr)
        self.assertEqual(self.log(), ["update"])

    def test_missing_replacement(self):
        self.controller('[ "$1" = update ]; rm "$0"\n')
        self.launch(1)
        self.assertEqual(self.log(), [])

    def test_symlink_refused(self):
        file = self.base / "other"
        file.write_text("#!/bin/sh\nexit 0\n")
        file.chmod(0o700)
        self.script.symlink_to(file)
        self.assertIn("unsafe startup", self.launch(1).stderr)

    def test_legacy_marker_refused(self):
        self.controller('printf "%s\\n" "$1" >> "$TIDE_EVENTS"\n')
        marker = Path(self.env["XDG_RUNTIME_DIR"]) / "dynamic-island/instance"
        marker.parent.mkdir(parents=True)
        marker.symlink_to(marker.parent / "missing")
        self.assertIn("Legacy Island", self.launch(1).stderr)
        self.assertEqual(self.log(), [])

    def test_legacy_marker_after_update_refused(self):
        self.controller('''printf "%s\\n" "$1" >> "$TIDE_EVENTS"
mkdir -p "$XDG_RUNTIME_DIR/dynamic-island"
touch "$XDG_RUNTIME_DIR/dynamic-island/instance"
''')
        self.assertIn("Legacy Island", self.launch(1).stderr)
        self.assertEqual(self.log(), ["update"])

    def test_relative_path_refused(self):
        self.env["TIDE_ISLAND_DIR"] = "relative"
        self.launch(1)

    def test_inside_checkout_refused(self):
        self.launcher = self.project / "scripts/tide-launch"
        shutil.copy2(WRAPPER, self.launcher)
        self.assertIn("outside", self.launch(1).stderr)

    def test_default_checkout_path(self):
        default = self.base / "home/Projects/tide-v5"
        default.parent.mkdir(parents=True)
        self.project.rename(default)
        self.script = default / "scripts/tide-island"
        self.env["HOME"] = str(self.base / "home")
        del self.env["TIDE_ISLAND_DIR"]
        self.controller('printf "%s\\n" "$1" >> "$TIDE_EVENTS"\n')
        self.launch()
        self.assertEqual(self.log(), ["update", "start"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
