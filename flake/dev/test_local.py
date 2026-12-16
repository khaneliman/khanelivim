import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def flake_source(root):
    output = subprocess.check_output(
        ["nix", "eval", "--offline", "--raw", "--file", "local.nix", "flake.outPath"],
        cwd=root,
        text=True,
    )
    return Path(output.strip())


class LocalProfileTests(unittest.TestCase):
    def test_excludes_private_scratch(self):
        scratch = ROOT / ".planning"
        scratch.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=scratch) as tmp:
            archive = Path(tmp)
            shutil.copy(ROOT / "local.nix", archive)
            (archive / "flake.nix").write_text("{ outputs = _: {}; }")
            markers = [
                ".claude/settings.local.json",
                "examples/.claude/settings.local.json",
                ".ccls-cache/check",
                "examples/.git/config",
                ".pre-commit-config.yaml",
                "profiles/result.json",
                ".planning/test-home",
                ".okf/local.md",
            ]
            for name in markers:
                marker = archive / name
                marker.parent.mkdir(parents=True, exist_ok=True)
                marker.touch()

            for root in (ROOT, archive):
                with self.subTest(root=root):
                    source = flake_source(root)
                    self.assertTrue((source / "flake.nix").is_file())
                    self.assertFalse((source / scratch.name).exists())
                    for name in markers:
                        self.assertFalse((source / name).exists(), name)
