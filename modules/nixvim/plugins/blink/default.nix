{
  config,
  lib,
  ...
}:
{
  imports = [
    ./community-plugins.nix
    ./packages.nix
    ./sources.nix
  ];

  plugins.blink-cmp = {
    # blink-cmp documentation
    # See: https://cmp.saghen.dev/
    enable = config.khanelivim.completion.tool == "blink";

    # Blink resolves the missing Git root but still launches both Git commands.
    packageDecorator =
      pkg:
      pkg.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace lua/blink/cmp/fuzzy/download/git.lua \
            --replace-fail 'if not repo_dir then resolve() end' 'if not repo_dir then return resolve() end'
        '';
      });

    lazyLoad.settings = {
      event = [
        "InsertEnter"
        "CmdlineEnter"
      ];
      before.__raw = ''
        function()
          for _, plugin in ipairs({
            "blink-cmp-conventional-commits",
            "blink-cmp-npm.nvim",
            "blink-cmp-yanky",
            "blink-nerdfont.nvim",
          }) do
            pcall(vim.cmd.packadd, plugin)
          end
        end
      '';
    };

    settings = {
      cmdline = {
        completion = {
          list.selection = {
            preselect = false;
          };
          menu.auto_show = true;
        };
        keymap = {
          preset = "enter";
          "<CR>" = [
            "accept_and_enter"
            "fallback"
          ];
        };
      };

      completion = {
        keyword = {
          range = "full";
        };

        trigger = {
          # Prefetching sends a request on every insert, which wastes local
          # model time when minuet is a source.
          prefetch_on_insert = !config.plugins.minuet.enable;
          show_on_backspace = true;
          # Disabled: Prefer manual completion control with <C-.>
          # Uncomment to auto-show after typing these characters:
          # show_on_x_blocked_trigger_characters = [
          #   " "
          #   ";"
          # ];
        };

        ghost_text.enabled = true;

        accept.auto_brackets = {
          override_brackets_for_filetypes = {
            lua = [
              "{"
              "}"
            ];
            nix = [
              "{"
              "}"
            ];
          };
        };

        documentation = {
          auto_show = true;
          auto_show_delay_ms = 200;
          window.border = "rounded";
        };

        list.selection = {
          auto_insert = false;
          preselect = false;
        };

        menu = {
          border = "rounded";
          direction_priority.__raw = ''
            function()
              local ctx = require('blink.cmp').get_context()
              local item = require('blink.cmp').get_selected_item()
              if ctx == nil or item == nil then return { 's', 'n' } end

              local item_text = item.textEdit ~= nil and item.textEdit.newText or item.insertText or item.label
              local is_multi_line = item_text:find('\n') ~= nil

              -- after showing the menu upwards, we want to maintain that direction
              -- until we re-open the menu, so store the context id in a global variable
              if is_multi_line or vim.g.blink_cmp_upwards_ctx_id == ctx.id then
                vim.g.blink_cmp_upwards_ctx_id = ctx.id
                return { 'n', 's' }
              end
              return { 's', 'n' }
            end
          '';
          draw = {
            snippet_indicator = "◦";
            treesitter = [ "lsp" ];
            columns.__raw = ''
              function()
                if vim.g.blink_show_item_idx == nil then vim.g.blink_show_item_idx = true end

                if vim.g.blink_show_item_idx then
                  return {
                    { "item_idx" },
                    { "label" },
                    { "kind_icon", "kind", gap = 1 },
                    { "source_name", gap = 1 }
                  }
                else
                  return {
                    { "label" },
                    { "kind_icon", "kind", gap = 1 },
                    { "source_name", gap = 1 }
                  }
                end
              end
            '';
            components = {
              item_idx = {
                text.__raw = ''
                  function(ctx)
                    return ctx.idx == 10 and '0' or ctx.idx >= 10 and ' ' or tostring(ctx.idx)
                  end
                '';
                highlight = "BlinkCmpItemIdx";
              };
              kind_icon = {
                ellipsis = false;
                text.__raw =
                  if config.plugins.mini-icons.enable then
                    ''
                      function(ctx)
                        local kind_icon, _, _ = require('mini.icons').get('lsp', ctx.kind)
                        -- Check for both nil and the default fallback icon
                        if not kind_icon or kind_icon == '󰞋' then
                          -- Use our configured kind_icons
                          return require('blink.cmp.config').appearance.kind_icons[ctx.kind] or ""
                        end
                        return kind_icon
                      end,
                      -- Optionally, you may also use the highlights from mini.icons
                      highlight = function(ctx)
                        local _, hl, _ = require('mini.icons').get('lsp', ctx.kind)
                        return hl
                      end
                    ''
                  else
                    ''
                      function(ctx)
                        return require('blink.cmp.config').appearance.kind_icons[ctx.kind] or ""
                      end
                    '';
              };
            };
          };
        };
      };

      fuzzy = {
        implementation = "rust";
        sorts = [
          "exact"
          "score"
          "sort_text"
        ];
        prebuilt_binaries = {
          download = false;
        };
      };

      appearance = {
        # use_nvim_cmp_as_default = true;
        kind_icons = {
          Copilot = "";

          Text = "";
          Field = "";
          Variable = "";

          Class = "";
          Interface = "";

          TypeParameter = "";
        };
      };

      keymap = {
        preset = "enter";
        "<C-.>" = [
          "show"
          "show_documentation"
          "hide_documentation"
        ];
        "<A-1>" = [ { __raw = "function(cmp) cmp.accept({ index = 1 }) end"; } ];
        "<A-2>" = [ { __raw = "function(cmp) cmp.accept({ index = 2 }) end"; } ];
        "<A-3>" = [ { __raw = "function(cmp) cmp.accept({ index = 3 }) end"; } ];
        "<A-4>" = [ { __raw = "function(cmp) cmp.accept({ index = 4 }) end"; } ];
        "<A-5>" = [ { __raw = "function(cmp) cmp.accept({ index = 5 }) end"; } ];
        "<A-6>" = [ { __raw = "function(cmp) cmp.accept({ index = 6 }) end"; } ];
        "<A-7>" = [ { __raw = "function(cmp) cmp.accept({ index = 7 }) end"; } ];
        "<A-8>" = [ { __raw = "function(cmp) cmp.accept({ index = 8 }) end"; } ];
        "<A-9>" = [ { __raw = "function(cmp) cmp.accept({ index = 9 }) end"; } ];
        "<A-0>" = [ { __raw = "function(cmp) cmp.accept({ index = 10 }) end"; } ];
        "<C-y>" =
          lib.optionals config.plugins.sidekick.enable [
            {
              __raw = ''
                function()
                  return require("sidekick").nes_jump_or_apply()
                end
              '';
            }
          ]
          ++ lib.optionals config.plugins.copilot-lsp.enable [
            {
              __raw = ''
                function(cmp)
                  if vim.b[vim.api.nvim_get_current_buf()].nes_state then
                    cmp.hide()
                    return (
                      require("copilot-lsp.nes").apply_pending_nes()
                      and require("copilot-lsp.nes").walk_cursor_end_edit()
                    )
                  end
                end
              '';
            }
          ]
          ++ [
            "select_and_accept"
            "fallback"
          ];

        # NOTE: If you prefer Tab/S-Tab selection
        # But, find myself accidentally interrupting tabbing for movement
        # "<A-Tab>" = [
        #   "snippet_forward"
        #   "fallback"
        # ];
        # "<A-S-Tab>" = [
        #   "snippet_backward"
        #   "fallback"
        # ];
        # "<Tab>" = [
        #   "select_next"
        #   "fallback"
        # ];
        # "<S-Tab>" = [
        #   "select_prev"
        #   "fallback"
        # ];
      };

      signature = {
        enabled = config.khanelivim.ui.signatureHelp == "blink";
        window.border = "rounded";
      };

      snippets.preset =
        if config.khanelivim.editor.snippet == "mini-snippets" then
          "mini_snippets"
        else if config.khanelivim.editor.snippet == "luasnip" then
          "luasnip"
        else
          "default";
    };
  };

  keymaps = lib.mkIf config.plugins.blink-cmp.enable [
    {
      mode = "n";
      key = "<leader>uca";
      action.__raw = ''
        function()
          -- vim.b.completion is nil by default (enabled), false = disabled
          if vim.b.completion == false then
            vim.b.completion = true
            vim.notify("Completion On", vim.log.levels.INFO)
          else
            vim.b.completion = false
            vim.notify("Completion Off", vim.log.levels.INFO)
          end
        end
      '';
      options.desc = "Toggle Completions (Buffer)";
    }
    {
      mode = "n";
      key = "<leader>uci";
      action.__raw = ''
        function()
          vim.g.blink_show_item_idx = not vim.g.blink_show_item_idx
          vim.notify(string.format("Completion Item Index %s", bool2str(vim.g.blink_show_item_idx)), vim.log.levels.INFO)
        end
      '';
      options.desc = "Completion Item Index toggle";
    }
    {
      mode = "n";
      key = "<leader>ucp";
      action.__raw = ''
        function()
          vim.g.blink_path_from_cwd = not vim.g.blink_path_from_cwd
          vim.notify(string.format("Path Completion from CWD %s", bool2str(vim.g.blink_path_from_cwd)), vim.log.levels.INFO)
        end
      '';
      options.desc = "Path Completion from CWD toggle";
    }
    {
      mode = "n";
      key = "<leader>ucb";
      action.__raw = ''
        function()
          vim.g.blink_buffer_all_buffers = not vim.g.blink_buffer_all_buffers
          vim.notify(string.format("Buffer Completion from All Buffers %s", bool2str(vim.g.blink_buffer_all_buffers)), vim.log.levels.INFO)
        end
      '';
      options.desc = "Buffer Completion from All Buffers toggle";
    }
  ];
}
