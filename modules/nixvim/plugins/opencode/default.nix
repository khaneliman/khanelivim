{
  config,
  lib,
  ...
}:
let
  triggerLoad = lib.optionalString config.plugins.lz-n.enable ''require("lz.n").trigger_load("opencode.nvim")'';
in
{
  plugins = {
    opencode = {
      # opencode.nvim documentation
      # See: https://github.com/nickjvandyke/opencode.nvim
      enable = builtins.elem "opencode" config.khanelivim.ai.plugins;

      lazyLoad.settings = {
        lazy = true;
        after.__raw = lib.mkIf config.plugins.snacks.enable ''
          function()
            require("opencode.config").opts.server.start = function()
              require("snacks.terminal").open("opencode --port", {
                win = {
                  position = "right",
                  enter = false,
                },
              })
            end
          end
        '';
      };

      settings = { };
    };

    which-key.settings.spec = lib.optionals config.plugins.opencode.enable [
      {
        __unkeyed-1 = "<leader>ao";
        group = "Opencode";
        icon = "";
        mode = [
          "n"
          "x"
        ];
      }
    ];
  };

  keymaps = lib.mkIf config.plugins.opencode.enable [
    {
      mode = "n";
      key = "<leader>aot";
      action.__raw =
        if config.plugins.snacks.enable then
          ''
            function()
              ${triggerLoad}
              require("snacks.terminal").toggle("opencode --port", {
                win = {
                  position = "right",
                  enter = true,
                },
              })
            end
          ''
        else
          ''
            function()
              ${triggerLoad}
              vim.cmd("vsplit term://opencode --port")
            end
          '';
      options.desc = "Toggle opencode";
    }
    {
      mode = "n";
      key = "<leader>aoA";
      action.__raw = "function() require('opencode').ask() end";
      options.desc = "Ask opencode";
    }
    {
      mode = [
        "n"
        "x"
      ];
      key = "<leader>aoa";
      action.__raw = "function() require('opencode').ask('@this: ') end";
      options.desc = "Ask opencode about this";
    }
    {
      mode = "n";
      key = "<leader>aon";
      action.__raw = "function() require('opencode').command('session.new') end";
      options.desc = "New opencode session";
    }
    {
      mode = "n";
      key = "<leader>aoi";
      action.__raw = "function() require('opencode').command('session.interrupt') end";
      options.desc = "Interrupt opencode session";
    }
    {
      mode = "n";
      key = "<leader>aou";
      action.__raw = "function() require('opencode').command('session.half.page.up') end";
      options.desc = "Scroll opencode up";
    }
    {
      mode = "n";
      key = "<leader>aod";
      action.__raw = "function() require('opencode').command('session.half.page.down') end";
      options.desc = "Scroll opencode down";
    }
    {
      mode = [
        "n"
        "x"
      ];
      key = "<leader>aos";
      action.__raw = "function() require('opencode').select() end";
      options.desc = "Select opencode prompt";
    }
    {
      mode = [
        "n"
        "x"
      ];
      key = "<leader>aoe";
      action.__raw = "function() require('opencode').prompt('Explain @this and its context') end";
      options.desc = "Explain this code";
    }
  ];
}
