{ lib, config, ... }:
{
  plugins.mini-git.enable = lib.mkDefault true;

  # Disable mini.git globally at startup to prevent errors with plugin buffers.
  globals.minigit_disable = lib.mkIf config.plugins.mini-git.enable true;

  # Enable mini.git only for file-based buffers.
  autoCmd = lib.mkIf config.plugins.mini-git.enable [
    {
      event = "BufAdd";
      pattern = "*";
      callback.__raw = ''
        function(args)
          local buf = args.buf
          if vim.bo[buf].buftype == "" then
            vim.b[buf].minigit_disable = false
          end
        end
      '';
    }
  ];

  keymaps = lib.mkIf config.plugins.mini-git.enable [
    {
      mode = "n";
      key = "<leader>gbd";
      action = "<CMD>lua MiniGit.show_diff_source()<CR>";
      options = {
        desc = "Show Diff Source";
      };
    }
    {
      mode = "";
      key = "<leader>gbr";
      action = "<CMD>lua MiniGit.show_range_history()<CR>";
      options = {
        desc = "Range History";
      };
    }
    {
      mode = "n";
      key = "<leader>gbc";
      action = "<CMD>lua MiniGit.show_at_cursor()<CR>";
      options = {
        desc = "Show at Cursor";
      };
    }
  ];
}
