{
  config,
  lib,
  ...
}:
{
  # The editor supplies these dependencies separately from the plugin package.
  _module.args.withoutPluginDeps =
    names: pkg:
    pkg.overrideAttrs (old: {
      dependencies = builtins.filter (dep: !builtins.elem (dep.pname or "") names) (
        old.dependencies or [ ]
      );
      doCheck = false;
    });

  extraLuaPackages =
    ps:
    lib.optionals
      (
        # Plugins with known tiktoken_core usage
        config.plugins.copilot-lua.enable
        || config.plugins.avante.enable
        || config.plugins.codecompanion.enable
      )
      [
        ps.tiktoken_core
      ];
}
