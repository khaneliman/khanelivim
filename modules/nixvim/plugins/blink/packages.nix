{
  config,
  lib,
  pkgs,
  withoutPluginDeps,
  ...
}:
let
  remoteGit =
    config.plugins.blink-cmp-git.enable && config.khanelivim.integrations.accountBacked.enable;
  mkBlinkExtraPlugin = pkg: {
    plugin = withoutPluginDeps [ "blink.cmp" ] pkg;
    optional = config.plugins.blink-cmp.lazyLoad.enable;
  };
in
{
  dependencies.gh.enable = lib.mkIf remoteGit (lib.mkDefault true);
  extraPackages =
    lib.optional config.plugins.blink-cmp.enable pkgs.wordnet ++ lib.optional remoteGit pkgs.glab;

  extraPlugins =
    with pkgs.vimPlugins;
    lib.optionals config.plugins.blink-cmp.enable (
      map mkBlinkExtraPlugin [
        blink-cmp-conventional-commits
        blink-cmp-npm-nvim
        blink-cmp-yanky
        blink-nerdfont-nvim
      ]
    );
}
