{
  config,
  lib,
  pkgs,
  ...
}:
let
  stripBlink =
    pkg:
    pkg.overrideAttrs (old: {
      dependencies = builtins.filter (d: (d.pname or "") != "blink.cmp") (old.dependencies or [ ]);
      doCheck = false;
    });
  mkBlinkExtraPlugin = pkg: {
    plugin = stripBlink pkg;
    optional = config.plugins.blink-cmp.lazyLoad.enable;
  };
in
{
  extraPackages = lib.mkIf config.plugins.blink-cmp.enable (
    with pkgs;
    [
      # blink-cmp-git
      gh
      # blink-cmp-dictionary
      wordnet
      # blink use for gitlab ?
      glab
    ]
  );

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
