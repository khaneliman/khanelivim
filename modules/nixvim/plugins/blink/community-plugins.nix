{ config, ... }:
let
  blinkEnabled = config.khanelivim.completion.tool == "blink";
  stripBlink =
    pkg:
    pkg.overrideAttrs (old: {
      dependencies = builtins.filter (d: (d.pname or "") != "blink.cmp") (old.dependencies or [ ]);
      doCheck = false;
    });
  mkBlinkPlugin =
    {
      enable ? true,
      ...
    }@args:
    {
      enable = blinkEnabled && enable;
      lazyLoad.settings.event = [
        "InsertEnter"
        "CmdlineEnter"
      ];
    }
    // (removeAttrs args [ "enable" ]);
in
{
  plugins = {
    # keep-sorted start block=yes
    blink-cmp-avante = mkBlinkPlugin {
      inherit (config.plugins.avante) enable;
    };
    blink-cmp-dictionary = mkBlinkPlugin {
      enable = config.khanelivim.completion.wordProvider == "dictionary";
    };
    blink-cmp-git = mkBlinkPlugin { };
    blink-cmp-spell = mkBlinkPlugin { };
    blink-cmp-words = mkBlinkPlugin {
      enable = config.khanelivim.completion.wordProvider == "words";
      packageDecorator = stripBlink;
    };
    blink-copilot = mkBlinkPlugin {
      enable =
        builtins.elem "copilot" config.khanelivim.ai.plugins
        && config.khanelivim.completion.tool == "blink";
    };
    blink-emoji = mkBlinkPlugin {
      packageDecorator = stripBlink;
    };
    blink-ripgrep = mkBlinkPlugin { };
    # keep-sorted end
  };
}
