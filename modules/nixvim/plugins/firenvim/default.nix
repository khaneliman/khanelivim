{ config, lib, ... }:
{
  plugins = {
    firenvim = {
      # firenvim documentation
      # See: https://github.com/glacambre/firenvim
      enable = lib.mkDefault true;
      # NOTE: Call the installation for first time use
      # :call firenvim#install(0)

      settings = {
        localSettings = {
          ".*" = {
            cmdline = "neovim";
            content = "text";
            priority = 0;
            selector = "textarea";
            takeover = "never";
          };
        };
      };
    };
  };

  autoCmd = lib.optionals config.plugins.firenvim.enable [
    {
      event = "UIEnter";
      callback = {
        __raw = ''
          function()
              if not (vim.v.event and vim.v.event.chan) then
                  return
              end
              local client = vim.api.nvim_get_chan_info(vim.v.event.chan).client
              if client ~= nil and client.name == "Firenvim" then
                  vim.o.laststatus = 0
                  vim.o.showtabline = 0
                  require('lualine').hide()
                  pcall(vim.cmd, "colorscheme sorbet")
              end
          end
        '';
      };
    }
  ];
}
