{ lib, ... }:
{
  # Shows the breadcrumb lsp node path in lualine
  plugins.navic = {
    # nvim-navic documentation
    # See: https://github.com/SmiteshP/nvim-navic
    enable = lib.mkDefault true;

    lazyLoad.settings.event = [
      "BufReadPost"
      "BufNewFile"
    ];

    settings = {
      lsp = {
        auto_attach = true;
        preference = [
          "clangd"
          "tsc"
          "vtsls"
          "ts_ls"
        ];
      };
    };
  };
}
