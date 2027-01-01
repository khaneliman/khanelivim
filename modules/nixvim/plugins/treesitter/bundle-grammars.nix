{
  lib,
  pkgs,
  grammars,
}:
pkg:
let
  selected = pkg.withPlugins (_: grammars);
  node = plugin: {
    key = plugin.name;
    inherit plugin;
  };
  # Query dependencies can include languages without their own selected parser.
  assets = builtins.genericClosure {
    startSet = map node selected.dependencies;
    operator = { plugin, ... }: map node (plugin.dependencies or [ ]);
  };
  canBundle =
    { plugin, ... }:
    (plugin.isTreesitterQuery or false)
    || ((plugin.isTreesitterGrammar or false) && !(plugin.installQueries or true));

  manifest = map (
    { plugin, ... }:
    if plugin.isTreesitterQuery or false then
      { query = plugin.language; }
    else
      {
        parser = plugin.grammarName;
        src = plugin.origGrammar;
      }
  ) assets;

  bundle =
    pkgs.runCommandLocal "nvim-treesitter-assets"
      {
        passthru.vimPlugin = true;
        files = builtins.toJSON manifest;
        passAsFile = [ "files" ];
      }
      ''
        ${lib.getExe pkgs.buildPackages.python3} - "$out" "$filesPath" "${pkg}/runtime/queries" <<'PYTHON'
        import json
        import sys
        from pathlib import Path

        out, files, queries = map(Path, sys.argv[1:])
        (out / "queries").mkdir(parents=True)
        (out / "parser").mkdir()
        for item in json.loads(files.read_text()):
            if "query" in item:
                src = queries / item["query"]
                if not src.is_dir():
                    raise NotADirectoryError(src)
                (out / "queries" / item["query"]).symlink_to(src)
            else:
                grammar = Path(item["src"])
                wasm = grammar / "parser.wasm"
                src = wasm if wasm.is_file() else grammar / "parser"
                if not src.is_file():
                    raise FileNotFoundError(src)
                name = item["parser"] + (src.suffix or ".so")
                (out / "parser" / name).symlink_to(src)
        PYTHON
      '';
in
if builtins.all canBundle assets then
  selected.overrideAttrs (old: {
    passthru = old.passthru // {
      dependencies = [ bundle ];
    };
  })
else
  selected
