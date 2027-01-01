{ config, lib, ... }:
{
  # Keep the plugin-specific commands as aliases, without a second implementation.
  config.plugins.faster.luaConfig.post = ''
    for name, suffix in pairs({
      noice = "Noice", gitsigns = "Gitsigns", bufferline = "Bufferline",
      blink_indent = "BlinkIndent", mini_indentscope = "MiniIndentscope", snacks = "Snacks",
    }) do
      local feature = FasterConfig.features[name]
      if feature and feature.on then
        vim.api.nvim_create_user_command("FasterEnable" .. suffix, feature.enable, {})
        vim.api.nvim_create_user_command("FasterDisable" .. suffix, feature.disable, {})
      end
    end
  '';

  config.plugins.faster.settings.features = {
    lualine = {
      on = config.plugins.lualine.enable;
      # Faster's own flag misses status lines hidden independently or not yet loaded.
      is_active.__raw = ''
        function()
          return vim.o.laststatus ~= 0 and vim.go.statusline:find("lualine", 1, true) ~= nil
        end
      '';
    };
    mini_clue.on = config.plugins.mini-clue.enable;

    # Keep the saved type visible to save hooks while Faster has cleared it.
    filetype = {
      disable.__raw = ''
        function()
          if vim.bo.filetype ~= "" then
            vim.b.faster_filetype = vim.bo.filetype
            vim.bo.filetype = ""
          end
        end
      '';
      enable.__raw = ''
        function()
          local saved = vim.b.faster_filetype
          vim.b.faster_filetype = nil
          if saved and vim.bo.filetype == "" then vim.bo.filetype = saved end
        end
      '';
    };

    # The built-in vimopts disables undo, swap and the global undoreload option.
    vimopts = {
      is_active.__raw = ''function(buf) return vim.w["faster_display_" .. buf] == nil end'';
      disable.__raw = ''
        function()
          local key = "faster_display_" .. vim.api.nvim_get_current_buf()
          vim.w[key] = vim.w[key] or { foldmethod = vim.wo.foldmethod, list = vim.wo.list, spell = vim.wo.spell }
          vim.cmd("setlocal foldmethod=manual nolist nospell")
        end
      '';
      enable.__raw = ''
        function()
          local key = "faster_display_" .. vim.api.nvim_get_current_buf()
          for option, value in pairs(vim.w[key] or {}) do
            vim.wo[0][0][option] = value
          end
          vim.w[key] = nil
        end
      '';
    };

    lsp = {
      is_active.__raw = ''
        function(buf)
          return #vim.lsp.get_clients({ bufnr = buf, _uninitialized = true }) > 0
        end
      '';
      disable.__raw = ''
        function(paused)
          local detached = vim.b.faster_lsp_clients or {}
          for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0, _uninitialized = true })) do
            table.insert(detached, client.id)
            if paused then table.insert(paused, client.id) end
            vim.lsp.buf_detach_client(0, client.id)
          end
          vim.b.faster_lsp_clients = detached
        end
      '';
      enable.__raw = ''
        function(paused)
          local remaining = {}
          for _, id in ipairs(vim.b.faster_lsp_clients or {}) do
            if paused and not vim.tbl_contains(paused, id) then
              table.insert(remaining, id)
            elseif vim.lsp.get_client_by_id(id) then
              vim.lsp.buf_attach_client(0, id)
            end
          end
          vim.b.faster_lsp_clients = #remaining > 0 and remaining or nil
        end
      '';
    };

    matchparen = {
      is_active.__raw = "function() return vim.fn.exists(':NoMatchParen') == 2 and vim.g.loaded_matchparen == 1 end";
      enable.__raw = ''
        function()
          if vim.fn.exists(":DoMatchParen") == 0 then
            vim.g.loaded_matchparen = nil
            vim.cmd.runtime("plugin/matchparen.lua")
          end
          vim.cmd.DoMatchParen()
        end
      '';
    };

    noice = lib.mkIf config.plugins.noice.enable {
      on = true;
      is_active.__raw = "function() return package.loaded['noice.config'] and require('noice.config').is_running() end";
      enable.__raw = ''
        function()
          -- Noice schedules setup. Calling enable before its command exists skips initialization.
          if vim.fn.exists(":Noice") == 2 then
            require("noice").enable()
          ${lib.optionalString config.plugins.lz-n.enable ''
            else
              require("lz.n").trigger_load("noice.nvim")
          ''}
          end
        end
      '';
      disable.__raw = "function() require('noice').disable() end";
    };

    gitsigns = lib.mkIf config.plugins.gitsigns.enable {
      on = true;
      is_active.__raw = ''
        function()
          local git = require("gitsigns.config").config
          return git.signcolumn or git.current_line_blame
        end
      '';
      enable.__raw = ''
        function()
          local gs = require("gitsigns")
          local saved = vim.g.faster_gitsigns or { signs = true, blame = require("gitsigns.config").config.current_line_blame }
          gs.toggle_signs(saved.signs)
          gs.toggle_current_line_blame(saved.blame)
          vim.g.faster_gitsigns = nil
        end
      '';
      disable.__raw = ''
        function()
          local gs = require("gitsigns")
          local git = require("gitsigns.config").config
          if git.signcolumn or git.current_line_blame then
            vim.g.faster_gitsigns = { signs = git.signcolumn, blame = git.current_line_blame }
          end
          gs.toggle_signs(false)
          gs.toggle_current_line_blame(false)
        end
      '';
    };

    bufferline = lib.mkIf config.plugins.bufferline.enable {
      on = true;
      is_active.__raw = "function() return vim.o.showtabline ~= 0 end";
      enable.__raw = ''
        function()
          vim.o.showtabline = vim.g.faster_tabline or 2
          vim.g.faster_tabline = nil
        end
      '';
      disable.__raw = ''
        function()
          if vim.o.showtabline ~= 0 then
            vim.g.faster_tabline = vim.o.showtabline
          end
          vim.o.showtabline = 0
        end
      '';
    };

    blink_indent = lib.mkIf config.plugins.blink-indent.enable {
      on = true;
      is_active.__raw = "function(buf) return require('blink.indent').is_enabled({ bufnr = buf }) end";
      enable.__raw = ''
        function()
          -- An unset override follows the global indent guide toggle.
          local saved = vim.b.faster_blink_indent or { enabled = true }
          vim.b.indent_guide = saved.enabled
          vim.b.faster_blink_indent = nil
          require("blink.indent").draw_all(true)
        end
      '';
      disable.__raw = ''
        function()
          vim.b.faster_blink_indent = vim.b.faster_blink_indent or { enabled = vim.b.indent_guide }
          require("blink.indent").enable(false, { bufnr = 0 })
        end
      '';
    };

    mini_indentscope = lib.mkIf config.plugins.mini-indentscope.enable {
      on = true;
      is_active.__raw = "function(buf) return not (vim.g.miniindentscope_disable or vim.b[buf].miniindentscope_disable) end";
      enable.__raw = "function() vim.b.miniindentscope_disable = false end";
      disable.__raw = "function() vim.b.miniindentscope_disable = true end";
    };

    snacks = lib.mkIf config.plugins.snacks.enable {
      on = true;
      is_active.__raw = "function() return Snacks.scroll.enabled end";
      enable.__raw = "function() Snacks.scroll.enable() end";
      disable.__raw = "function() Snacks.scroll.disable() end";
    };
  };
}
