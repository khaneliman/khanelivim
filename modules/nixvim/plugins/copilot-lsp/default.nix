{
  config,
  ...
}:
{
  plugins.copilot-lsp = {
    # copilot-lsp.nvim documentation
    # See: https://github.com/copilotlsp-nvim/copilot-lsp
    enable = builtins.elem "copilot-lsp" config.khanelivim.ai.plugins;

    # When copilot-lua is enabled, Nixvim's copilot-lua module adds copilot-lsp
    # unconditionally to start/. Avoid duplicating it into opt/ too.
    lazyLoad = {
      enable = !config.plugins.copilot-lua.enable;
      settings = {
        event = [ "InsertEnter" ];
      };
    };

    settings = {
      nes = {
        move_count_threshold = 3;
      };
    };
  };
}
