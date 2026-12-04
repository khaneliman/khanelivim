{ config, lib, ... }:
{
  plugins = {
    colorizer = {
      # nvim-colorizer.lua documentation
      # See: https://github.com/norcalli/nvim-colorizer.lua
      enable = lib.mkDefault true;

      lazyLoad.settings.cmd = "ColorizerToggle";
    };
  };

  keymaps = lib.mkIf config.plugins.colorizer.enable [
    {
      mode = "n";
      key = "<leader>uac";
      action.__raw = ''
        function ()
         vim.g.colorizing_enabled = not vim.g.colorizing_enabled
         vim.cmd('ColorizerToggle')
         vim.notify(string.format("Colorizing %s", bool2str(vim.g.colorizing_enabled)), vim.log.levels.INFO)
        end
      '';
      options = {
        desc = "Colorizing toggle";
        silent = true;
      };
    }
  ];
}
