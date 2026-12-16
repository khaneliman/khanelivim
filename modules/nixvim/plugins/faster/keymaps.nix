{ config, lib, ... }:
let
  toggle = feature: key: desc: {
    mode = "n";
    key = "<leader>ux${key}";
    action.__raw = ''function() require("khanelivim.faster").toggle("${feature}") end'';
    options.desc = "Toggle ${desc}";
  };
in
{
  keymaps = lib.optionals config.plugins.faster.enable (
    [
      (toggle "features" "a" "Active Features Until Leaving Buffer")
      (toggle "bigfile" "b" "Bigfile Behavior")
      (toggle "fastmacro" "m" "Fastmacro Behavior")
      (toggle "lsp" "l" "LSP")
      (toggle "treesitter" "t" "Treesitter")
      (toggle "syntax" "s" "Syntax")
      (toggle "matchparen" "p" "Matchparen")
      (toggle "vimopts" "y" "Display Options")
      (toggle "filetype" "v" "Filetype")
    ]
    ++ lib.optional config.plugins.noice.enable (toggle "noice" "n" "Noice")
    ++ lib.optional config.plugins.lualine.enable (toggle "lualine" "u" "Lualine")
    ++ lib.optional config.plugins.bufferline.enable (toggle "bufferline" "o" "Bufferline")
    ++ lib.optional config.plugins.gitsigns.enable (toggle "gitsigns" "g" "Gitsigns")
    ++ lib.optional config.plugins.mini-indentscope.enable (
      toggle "mini_indentscope" "I" "Mini Indentscope"
    )
    ++ lib.optional config.plugins.blink-indent.enable (toggle "blink_indent" "d" "Blink Indent")
    ++ lib.optional config.plugins.snacks.enable (toggle "snacks" "k" "Snacks Scroll")
  );

  plugins.which-key.settings.spec = lib.mkIf config.plugins.faster.enable [
    {
      __unkeyed-1 = "<leader>ux";
      group = "Faster Toggles";
      icon = "󰔡";
    }
  ];
}
