{
  config,
  lib,
  ...
}:
{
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
