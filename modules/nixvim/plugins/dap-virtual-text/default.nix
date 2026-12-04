{ config, lib, ... }:
let
  stripDap =
    pkg:
    pkg.overrideAttrs (old: {
      dependencies = builtins.filter (d: (d.pname or "") != "nvim-dap") (old.dependencies or [ ]);
      doCheck = false;
    });
in
{
  plugins = {
    dap-virtual-text = {
      # nvim-dap-virtual-text documentation
      # See: https://github.com/theHamsta/nvim-dap-virtual-text
      enable = lib.elem "dap-virtual-text" config.khanelivim.debugging.adapters;
      packageDecorator = stripDap;

      lazyLoad.settings = {
        before.__raw = lib.mkIf config.plugins.lz-n.enable ''
          function()
            require('lz.n').trigger_load('nvim-dap')
          end
        '';
        cmd = [
          "DapVirtualTextEnable"
          "DapVirtualTextForceRefresh"
          "DapVirtualTextToggle"
        ];
      };
    };
  };
}
