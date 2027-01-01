import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock

from flake.apps.scripts.grammar_sizes import grammar_sizes


class GrammarSizesTests(unittest.TestCase):
    def test_resolves_nested_links_before_batching_sizes(self):
        cache = Path(os.environ.get("XDG_CACHE_HOME", ".planning"))
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=cache) as directory:
            store = Path(directory).resolve()
            pack = store / "start"
            parsers = pack / "plugin" / "parser"
            parsers.mkdir(parents=True)
            bundle = store / "bundle"
            bundle.mkdir()
            run = Mock()
            self.assertEqual(grammar_sizes(pack, store, run), [])
            run.assert_not_called()

            for name, suffix in [("lua", ".so"), ("nix", ".wasm")]:
                source = store / name / "parser"
                source.parent.mkdir()
                source.touch()
                link = bundle / (name + suffix)
                link.symlink_to(source)
                (parsers / link.name).symlink_to(link)

            lua, nix = str(store / "lua"), str(store / "nix")
            run.return_value = f"{nix} 20\n{lua} 10"
            sizes = grammar_sizes(pack, store, run)
            run.assert_called_once_with(["nix", "path-info", "-S", lua, nix])
            self.assertEqual(dict(sizes), {"lua": 10, "nix": 20})
