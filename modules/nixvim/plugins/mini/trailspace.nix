{ config, lib, ... }:
{
  plugins.mini-trailspace = lib.mkIf (config.khanelivim.text.whitespace == "mini-trailspace") {
    enable = true;
  };

  plugins.which-key.settings.spec = lib.optionals config.plugins.mini-trailspace.enable [
    {
      __unkeyed-1 = "<leader>lw";
      group = "Whitespace";
    }
  ];

  keymaps = lib.mkIf config.plugins.mini-trailspace.enable [
    {
      mode = "n";
      key = "<leader>lwt";
      action.__raw = "MiniTrailspace.trim";
      options = {
        desc = "Trim trailing whitespace";
      };
    }
    {
      mode = "n";
      key = "<leader>lwl";
      action.__raw = "MiniTrailspace.trim_last_lines";
      options = {
        desc = "Trim trailing empty lines";
      };
    }
  ];
}
