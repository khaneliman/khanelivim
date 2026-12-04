{
  config,
  lib,
  pkgs,
  ...
}:
{
  plugins = {
    windsurf-nvim = {
      # windsurf.nvim documentation
      # See: https://github.com/Exafunction/windsurf.nvim
      enable = builtins.elem "windsurf" config.khanelivim.ai.plugins;

      lazyLoad.settings = {
        cmd = [ "Codeium" ];
        event = [ "InsertEnter" ];
      };

      settings = {
        enable_chat = config.khanelivim.ai.chatEnable;
        enable_cmp_source = false;
        virtual_text = {
          enabled = true;
          key_bindings = {
            accept = "<M-y>";
          };
        };

        tools = {
          curl = lib.getExe pkgs.curl;
          gzip = lib.getExe pkgs.gzip;
          uname = lib.getExe' pkgs.coreutils "uname";
          uuidgen = lib.getExe' pkgs.util-linux "uuidgen";
        };
      };
    };
  };

  keymaps = lib.mkIf (config.plugins.windsurf-nvim.enable && config.khanelivim.ai.chatEnable) [
    {
      mode = "n";
      key = "<leader>aC";
      action = "<cmd>Codeium Chat<CR>";
      options = {
        desc = "Codeium Chat";
      };
    }
  ];
}
