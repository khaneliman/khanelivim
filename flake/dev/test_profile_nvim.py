import json
import os
import pty
import select
import signal
import subprocess
import sys
import tempfile
import termios
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

# Only the packaged application needs Rich for rendering.
with patch.dict(sys.modules, {"rich.console": Mock(), "rich.table": Mock()}):
    from flake.apps.scripts import profile_nvim as profiler


class ProfilerTests(unittest.TestCase):
    def test_baselines_are_scoped_by_package_and_mode(self):
        cache = Path(os.environ.get("XDG_CACHE_HOME", ".planning"))
        cache.mkdir(parents=True, exist_ok=True)
        times = iter(range(1, 6))

        def export(_editor, path, event, interactive):
            data = {
                "event": event,
                "endpoint": "UIEnter" if interactive else "VimEnter (headless)",
                "startup_time_ms": next(times),
            }
            path.write_text(json.dumps(data))
            return True

        with (
            tempfile.TemporaryDirectory(dir=cache) as directory,
            patch.object(profiler, "CACHE_DIR", Path(directory)),
            patch.object(profiler, "build_nvim"),
            patch.object(profiler, "run_profile", export),
        ):
            for args in (
                ("--baseline", "-i"),
                ("--baseline",),
                ("--baseline", "-i", "--package", ".#default"),
                ("--baseline", "-i", "--package", "path:./other#full"),
                ("--compare", "-i", "--package", ".#default"),
            ):
                with patch.object(sys, "argv", ["profile", "--iterations", "1", *args]):
                    profiler.main()

            baselines = Path(directory).glob("baseline-*.json")
            self.assertCountEqual(
                [json.loads(p.read_text())["startup_time_ms"] for p in baselines],
                [1, 2, 3, 4],
            )
            diff = next(Path(directory).glob("diff-*.json"))
            self.assertEqual(json.loads(diff.read_text())["baseline_time_ms"], 3)

    def test_timeout_allows_cleanup_or_resets_a_killed_terminal(self):
        for handler, expected in (
            ("lambda *_: sys.exit(0)", 0),
            ("signal.SIG_IGN", -signal.SIGKILL),
        ):
            program = f"""
import signal, sys, tty
signal.alarm(8)
signal.signal(signal.SIGTERM, {handler})
tty.setraw(0)
print("ready", flush=True)
signal.pause()
"""
            master, slave = pty.openpty()
            with (
                self.subTest(handler=handler),
                os.fdopen(master, "rb", buffering=0) as terminal,
                os.fdopen(slave, "w") as stream,
                patch.object(sys, "stdin", stream),
                patch.object(sys, "stdout", stream),
            ):
                saved = termios.tcgetattr(slave)
                with subprocess.Popen(
                    [sys.executable, "-c", program],
                    stdin=stream,
                    stdout=stream,
                    stderr=stream,
                ) as editor:
                    self.assertTrue(select.select([master], [], [], 5)[0])
                    self.assertIn(b"ready", terminal.read(100))
                    profiler.stop_editor(editor, saved)
                    self.assertEqual(editor.returncode, expected)
                self.assertEqual(termios.tcgetattr(slave), saved)
                if expected == -signal.SIGKILL:
                    os.set_blocking(master, False)
                    output = terminal.read() or b""
                    for mode in (1002, 1006, 1004, 2004, 1049):
                        self.assertIn(f"\x1b[?{mode}l".encode(), output)
