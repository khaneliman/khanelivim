{
  config,
  lib,
  ...
}:
{
  plugins = {
    snacks = {
      settings = {
        bufdelete.enabled = config.khanelivim.ui.bufferDelete == "snacks";
      };
    };
  };

  keymaps = lib.mkIf (config.khanelivim.ui.bufferDelete == "snacks") [
    {
      mode = "n";
      key = "<leader>bd";
      action = "<cmd>lua Snacks.bufdelete.delete()<cr>";
      options = {
        desc = "Close buffer";
      };
    }
    {
      mode = "n";
      key = "<leader>bc";
      action = "<cmd>lua Snacks.bufdelete.other()<cr>";
      options = {
        desc = "Close all buffers but current";
      };
    }
    {
      mode = "n";
      key = "<leader>bC";
      action = "<cmd>lua Snacks.bufdelete.all()<cr>";
      options = {
        desc = "Close all buffers";
      };
    }
  ];
}
