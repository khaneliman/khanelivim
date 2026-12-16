{ config, lib, ... }:
{
  autoCmd = [
    # Remove trailing whitespace on save
    (lib.mkIf
      (
        !config.plugins.conform-nvim.enable
        || !lib.elem "trim_whitespace" config.plugins.conform-nvim.settings.formatters_by_ft."_"
      )
      {
        event = "BufWritePre";
        callback.__raw = ''
          function(args)
            if not require("khanelivim.autoformat").skip_reason(args.buf) then
              vim.cmd([[keepjumps keeppatterns %s/\s\+$//e]])
            end
          end
        '';
      }
    )

    # Handle performance on large files
    (lib.mkIf
      (
        (!config.plugins.faster.enable)
        && (
          (!config.plugins.snacks.enable)
          || (config.plugins.snacks.enable && (!config.plugins.snacks.settings.bigfile.enabled))
        )
      )
      {
        event = "BufEnter";
        pattern = [ "*" ];
        callback.__raw = ''
          function()
            local buf_size_limit = 1024 * 1024 -- 1MB size limit
            if vim.api.nvim_buf_get_offset(0, vim.api.nvim_buf_line_count(0)) > buf_size_limit then
              ${lib.optionalString config.plugins.mini-indentscope.enable "vim.b.miniindentscope_disable = true"}
              ${lib.optionalString config.plugins.blink-indent.enable "vim.b.indent_guide = false"}
              ${lib.optionalString (
                config.plugins.snacks.enable && config.plugins.snacks.settings.indent.enabled
              ) "vim.b.snacks_indent = false"}

              -- Disable line numbers and relative line numbers
              vim.cmd("setlocal nonumber norelativenumber")

              -- Disable syntax highlighting
              -- vim.cmd("syntax off")

              -- Disable matchparen
              vim.cmd("let g:loaded_matchparen = 1")

              -- Disable cursor line and column
              vim.cmd("setlocal nocursorline nocursorcolumn")

              -- Disable folding
              vim.cmd("setlocal nofoldenable")

              -- Disable sign column
              vim.cmd("setlocal signcolumn=no")

              -- Disable swap file and undo file
              vim.cmd("setlocal noswapfile noundofile")

              -- Disable mini animate
              vim.b.minianimate_disable = true
            end
          end
        '';
      }
    )

    # Enable spellcheck for some filetypes
    {
      event = "FileType";
      pattern = [
        "tex"
        "latex"
        "markdown"
      ];
      command = "setlocal spell spelllang=en_us";
    }

    # Start markdown buffers with diagnostics disabled; user toggle can re-enable
    {
      event = "FileType";
      pattern = "markdown";
      callback.__raw = ''
        function(args)
          vim.diagnostic.enable(false, { bufnr = args.buf })
        end
      '';
    }

    # Auto-reload files changed externally
    {
      event = [
        "FocusGained"
        "TermClose"
        "TermLeave"
        "BufEnter"
      ];
      pattern = "*";
      callback.__raw = ''
        function()
          if vim.fn.mode() ~= "c" and vim.fn.getcmdwintype() == "" then
            vim.cmd("checktime")
          end
        end
      '';
    }
    # Fallback polling when Neovim's built-in libuv autoread watcher is absent
    {
      event = [
        "CursorHold"
        "CursorHoldI"
      ];
      pattern = "*";
      callback.__raw = ''
        function()
          if not package.loaded["nvim.autoread"] and vim.fn.mode() ~= "c" and vim.fn.getcmdwintype() == "" then
            vim.cmd("checktime")
          end
        end
      '';
    }
  ];
}
