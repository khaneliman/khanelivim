{
  config,
  lib,
  pkgs,
  ...
}:
{
  keymaps = lib.optionals config.plugins.iron.enable [
    {
      key = "<leader>ir";
      action = "<cmd>IronRepl<cr>";
      mode = "n";
      options = {
        desc = "Open REPL";
      };
    }
    {
      key = "<leader>iR";
      action = "<cmd>IronReplHere<cr>";
      mode = "n";
      options = {
        desc = "Open REPL here";
      };
    }
  ];

  plugins = {
    iron = {
      # iron.nvim documentation
      # See: https://github.com/Vigemus/iron.nvim
      enable = lib.mkDefault true;

      lazyLoad.settings.cmd = [
        "IronRepl"
        "IronReplHere"
      ];

      lazyLoad.settings.keys = lib.mapAttrsToList (name: key: {
        __unkeyed-1 = key;
        mode = if name == "visual_send" || name == "mark_visual" then "v" else "n";
      }) config.plugins.iron.settings.keymaps;

      settings = {
        config = {
          scratch_repl = true;
          ignore_blank_lines = true;
          repl_open_cmd.__raw = ''require("iron.config").repl_open_cmd'';
          repl_definition = {
            python = {
              env.PYTHON_BASIC_REPL = "1";
              command.__raw = ''
                function()
                  local python = vim.fn.exepath("python3")
                  return { python ~= "" and python or "${lib.getExe pkgs.python3}" }
                end
              '';
              format.__raw = ''
                require("iron.fts.common").bracketed_paste_python
              '';
            };
            nix = {
              command = [
                "nix"
                "repl"
              ];
            };
          };
        };
        keymaps = {
          send_motion = "<leader>im";
          visual_send = "<leader>iv";
          send_file = "<leader>if";
          send_line = "<leader>il";
          send_paragraph = "<leader>ip";
          send_until_cursor = "<leader>iu";
          send_mark = "<leader>is";
          mark_motion = "<leader>ic";
          mark_visual = "<leader>ic";
          remove_mark = "<leader>id";
          cr = "<leader>i<cr>";
          interrupt = "<leader>i<space>";
          exit = "<leader>iq";
          clear = "<leader>iC";
        };
        highlight = {
          italic = true;
        };
      };
    };

    which-key.settings.spec = [
      {
        __unkeyed-1 = "<leader>i";
        group = "REPL (Iron)";
        icon = "󱠥";
      }
    ];
  };
}
