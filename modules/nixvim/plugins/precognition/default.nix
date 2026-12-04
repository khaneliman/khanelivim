{ lib, config, ... }:
{
  plugins.precognition = {
    # precognition.nvim documentation
    # See: https://github.com/tris203/precognition.nvim
    enable = lib.mkDefault true;

    lazyLoad.settings.cmd = "Precognition";

    settings = {
      startVisible = false;
    };
  };

  keymaps = lib.optionals config.plugins.precognition.enable [
    {
      mode = "n";
      key = "<leader>vp";
      action.__raw = ''
        function()
          local toggled = require("precognition").toggle()
          if toggled then
              vim.notify("Precognition on", vim.log.levels.INFO)
          else
              vim.notify("Precognition off", vim.log.levels.INFO)
          end
        end
      '';

      options = {
        desc = "Precognition Toggle";
        silent = true;
      };
    }
  ];
}
