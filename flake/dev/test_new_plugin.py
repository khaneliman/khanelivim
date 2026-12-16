"""Run with python3 -m unittest discover -s flake/dev -p 'test_*.py'."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

GENERATOR = Path(__file__).with_name("new-plugin.py").resolve()


class PluginGeneratorTests(unittest.TestCase):
    def setUp(self):
        cache = Path(os.environ.get("XDG_CACHE_HOME", Path.cwd() / ".planning"))
        cache.mkdir(parents=True, exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(dir=cache)
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.plugins = self.base / "modules/nixvim/plugins"
        self.plugins.mkdir(parents=True)

    def generate(self, name, template="custom"):
        return subprocess.run(
            [
                sys.executable,
                str(GENERATOR),
                name,
                template,
                "--base-path",
                str(self.base),
            ],
            capture_output=True,
            text=True,
            check=False,
        )

    def test_templates_create_parseable_modules_without_overwrite(self):
        for template in ("custom", "custom-lazy", "nixvim"):
            with self.subTest(template=template):
                self.assertEqual(self.generate(template, template).returncode, 0)
                output = self.plugins / template / "default.nix"
                original = output.read_bytes()
                subprocess.run(
                    ["nix-instantiate", "--parse", str(output)],
                    capture_output=True,
                    check=True,
                )
                self.assertNotEqual(self.generate(template).returncode, 0)
                self.assertEqual(output.read_bytes(), original)

    def test_profile_defaults_and_overrides(self):
        for name, template in (
            ("sample", "custom"),
            ("sample-lazy", "custom-lazy"),
            ("barbar", "nixvim"),
        ):
            result = self.generate(name, template)
            self.assertEqual(result.returncode, 0, result.stdout)
            self.assertIn(f"plugins.{name}.enable = true;", result.stdout)

        expression = """
          flake: let
            base = flake.lib.mkNixvimConfig { system = builtins.currentSystem; };
            dir = builtins.toPath (builtins.getEnv "PLUGIN_DIR");
            names = builtins.attrNames (builtins.readDir dir);
            evaluate = profile: overrides:
              let
                cfg = base.extendModules {
                  modules = map (name: dir + "/${name}") names ++ [
                    { khanelivim.profile = profile; plugins = overrides; }
                  ];
                };
              in map (name: cfg.config.plugins.${name}.enable) names;
            override = enable: flake.inputs.nixpkgs.lib.genAttrs names (_: { inherit enable; });
          in {
            minimal = evaluate "minimal" {};
            basic = evaluate "basic" {};
            standard = evaluate "standard" {};
            full = evaluate "full" {};
            debug = evaluate "debug" {};
            optIn = evaluate "minimal" (override true);
            optOut = evaluate "standard" (override false);
          }
        """
        output = subprocess.check_output(
            [
                "nix",
                "eval",
                "--offline",
                "--no-write-lock-file",
                "--impure",
                "--json",
                "--file",
                "local.nix",
                "flake",
                "--apply",
                expression,
            ],
            cwd=GENERATOR.parents[2],
            env={**os.environ, "PLUGIN_DIR": str(self.plugins)},
        )
        results = json.loads(output)
        for case, values in results.items():
            with self.subTest(case=case):
                self.assertEqual(
                    values, [case not in ("minimal", "basic", "optOut")] * 3
                )

    def test_invalid_names_do_not_escape_plugin_directory(self):
        for name in (
            "",
            ".",
            "..",
            "../escape",
            "nested/name",
            "/absolute",
            "trailing/",
        ):
            with self.subTest(name=name):
                self.assertNotEqual(self.generate(name).returncode, 0)
                self.assertEqual(list(self.plugins.iterdir()), [])

    def test_existing_symlinks_are_not_followed(self):
        plugin = self.plugins / "sample"
        plugin.mkdir()
        target = self.base / "target"
        target.write_bytes(b"preserve\x00\xff")
        output = plugin / "default.nix"
        output.symlink_to(target)
        self.assertNotEqual(self.generate("sample").returncode, 0)
        self.assertEqual(target.read_bytes(), b"preserve\x00\xff")
        output.unlink()
        output.symlink_to(self.base / "absent")
        self.assertNotEqual(self.generate("sample").returncode, 0)
        self.assertFalse((self.base / "absent").exists())
