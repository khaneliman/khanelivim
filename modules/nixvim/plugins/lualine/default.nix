{ config, lib, ... }:
let
  cond.__raw = ''
    (function()
      local cache = {}
      return function()
        local bufnr = vim.api.nvim_get_current_buf()
        if cache[bufnr] == nil then
          local buf_size = vim.api.nvim_buf_get_offset(bufnr, vim.api.nvim_buf_line_count(bufnr))
          cache[bufnr] = buf_size < 1024 * 1024 -- 1MB limit
          -- Clear cache on buffer unload
          vim.api.nvim_create_autocmd("BufUnload", {
            buffer = bufnr,
            callback = function() cache[bufnr] = nil end,
          })
        end
        return cache[bufnr]
      end
    end)()
  '';
  statusMetadataCond = name: ''
    function()
      local budget = math.floor(vim.fn.winwidth(0) * 0.25)
      local encoding = vim.bo.fenc ~= "" and vim.bo.fenc or vim.o.enc
      local priority = { "filetype", "fileformat", "encoding" }
      local widths = {
        filetype = vim.fn.strdisplaywidth(vim.bo.filetype ~= "" and vim.bo.filetype or "text") + 4,
        fileformat = vim.fn.strdisplaywidth(vim.bo.fileformat) + 4,
        encoding = vim.fn.strdisplaywidth(encoding) + 2,
      }
      local used = 0

      for _, item in ipairs(priority) do
        local width = widths[item] or 0
        if used + width > budget then
          return false
        end

        if item == "${name}" then
          return true
        end

        used = used + width
      end

      return false
    end
  '';
  tablineColors =
    {
      catppuccin = {
        activeBg = "#8aadf4";
        activeFg = "#1e2030";
        inactiveBg = "#363a4f";
        inactiveFg = "#cad3f5";
      };
      tokyonight = {
        activeBg = "#7aa2f7";
        activeFg = "#1a1b26";
        inactiveBg = "#3b4261";
        inactiveFg = "#c0caf5";
      };
      nord = {
        activeBg = "#88c0d0";
        activeFg = "#2e3440";
        inactiveBg = "#434c5e";
        inactiveFg = "#d8dee9";
      };
    }
    .${config.khanelivim.ui.theme};
in
{
  plugins.lualine = {
    # lualine.nvim documentation
    # See: https://github.com/nvim-lualine/lualine.nvim
    enable = config.khanelivim.ui.statusline == "lualine";

    lazyLoad.settings = {
      event = [
        "BufReadPost"
        "BufNewFile"
      ];
      before.__raw = lib.mkIf config.plugins.lz-n.enable ''
        function()
          pcall(vim.cmd, "packadd copilot-lualine")
        end
      '';
    };

    settings = {
      options = {
        disabled_filetypes = {
          __unkeyed-1 = "startify";
          __unkeyed-2 = "neo-tree";
          __unkeyed-4 = "ministarter";
          __unkeyed-5 = "Avante";
          __unkeyed-6 = "AvanteInput";
          __unkeyed-7 = "trouble";
          __unkeyed-8 = "dapui_scopes";
          __unkeyed-9 = "dapui_breakpoints";
          __unkeyed-10 = "dapui_stacks";
          __unkeyed-11 = "dapui_watches";
          __unkeyed-12 = "dapui_console";
          __unkeyed-13 = "dashboard";
          __unkeyed-14 = "snacks_dashboard";
          __unkeyed-15 = "AvanteSelectedFiles";
          winbar = [
            "aerial"
            "dap-repl"
            "dap-view"
            "dap-view-term"
            "neotest-summary"
            "opencode_terminal"
            "sidekick_terminal"
            "snacks_terminal"
          ];
        };

        globalstatus = true;
        inherit (config.khanelivim.ui) theme;
      };

      # +-------------------------------------------------+
      # | A | B | C                             X | Y | Z |
      # +-------------------------------------------------+
      sections = {
        lualine_a = [
          "mode"
          {
            __unkeyed-1.__raw = ''
              function()
                return "[${config.khanelivim.profile}]"
              end
            '';
            color = {
              fg = "#11111b";
              bg = "#a6e3a1";
              gui = "bold";
            };
          }
        ];
        lualine_b = [ "branch" ];
        lualine_c = [
          "filename"
          (
            if config.plugins.gitsigns.enable then
              {
                __unkeyed-1 = "diff";
                source.__raw = ''
                  function()
                    local gitsigns = vim.b.gitsigns_status_dict
                    if not gitsigns then
                      return nil
                    end

                    return {
                      added = gitsigns.added,
                      modified = gitsigns.changed,
                      removed = gitsigns.removed,
                    }
                  end
                '';
              }
            else
              "diff"
          )
        ];

        lualine_x = [
          (lib.mkIf config.plugins.snacks.enable { __raw = "Snacks.profiler.status()"; })
          {
            __unkeyed-1 = "diagnostics";
            diagnostics_color = {
              error = {
                fg = "#ed8796";
              };
              warn = {
                fg = "#eed49f";
              };
              info = {
                fg = "#8aadf4";
              };
              hint = {
                fg = "#a6da95";
              };
            };
            colored = true;
          }
          {
            __unkeyed-1.__raw = ''
              function()
                local lint = package.loaded["lint"]
                if not lint then
                  return ""
                end
                local running = lint.get_running()
                if #running == 0 then
                  return ""
                end
                return "󱉶 " .. table.concat(running, ", ")
              end
            '';
            cond.__raw = ''
              function()
                return vim.bo.buftype == ""
              end
            '';
          }

          (lib.mkIf config.plugins.sidekick.enable {
            __unkeyed-1.__raw = ''
              function()
                  return " "
              end
            '';
            color.__raw = ''
              function()
                  local status_mod = package.loaded["sidekick.status"]
                  if not status_mod then return nil end
                  local status = status_mod.get()
                  if status then
                      return status.kind == "Error" and "DiagnosticError" or status.busy and "DiagnosticWarn" or "Special"
                  end
              end
            '';
            cond.__raw = ''
              function()
                  local status = package.loaded["sidekick.status"]
                  return status and status.get() ~= nil
              end
            '';
          })
          (lib.mkIf config.plugins.easy-dotnet.enable {
            __raw = ''
              function()
                local ft = vim.bo.filetype
                if ft == "cs" or ft == "fsharp" or ft == "xml" then
                  local ok, jobs = pcall(require, "easy-dotnet.ui-modules.jobs")
                  if ok then
                    return jobs.lualine()
                  end
                end
                return ""
              end
            '';
          })
          # Show active language server
          (lib.mkIf config.plugins.copilot-lua.enable "copilot")
          {
            __unkeyed-1.__raw = ''
              function()
                  local clients = vim.lsp.get_clients({ bufnr = 0 })
                  return clients[1] and clients[1].name or ""
              end
            '';
            icon = "";
            color.fg = "#ffffff";
          }
          {
            __unkeyed-1 = "encoding";
            cond.__raw = statusMetadataCond "encoding";
          }
          {
            __unkeyed-1 = "fileformat";
            cond.__raw = statusMetadataCond "fileformat";
          }
          {
            __unkeyed-1 = "filetype";
            cond.__raw = statusMetadataCond "filetype";
          }
        ];

        lualine_y = [
          (lib.mkIf config.plugins.aerial.enable {
            __unkeyed-1 = "aerial";
            colored = true;

            depth = 3; # Limit depth for better performance
            dense = true; # Better for performance
            dense_sep = ".";

            cond.__raw = ''
              function()
                local aerial_avail, aerial = pcall(require, "aerial")
                return aerial_avail and aerial.has_symbols()
              end
            '';
          })
        ];

        lualine_z = [
          {
            __unkeyed-1 = "location";
            inherit cond;
          }
        ];
      };

      tabline = lib.mkIf (!config.plugins.bufferline.enable) {
        lualine_a = [
          {
            __unkeyed-1 = "buffers";
            mode = 2;
            max_length.__raw = "vim.o.columns * 2 / 3";
            use_mode_colors = true;
            show_filename_only = false;
            hide_filename_extension = false;
            filetype_names = {
              TelescopePrompt = "Telescope";
              snacks_picker_input = "Picker";
              oil = "Oil";
              checkhealth = "Health";
            };
            buffers_color = {
              active = {
                bg = tablineColors.activeBg;
                fg = tablineColors.activeFg;
                gui = "bold";
              };
              inactive = {
                bg = tablineColors.inactiveBg;
                fg = tablineColors.inactiveFg;
              };
            };
            separators = {
              left = "";
              right = "";
            };
            symbols = {
              modified = " ●";
              alternate_file = "";
              directory = "";
            };
          }
        ];
        lualine_z = [ ];
      };

      winbar = {
        lualine_c = [
          (lib.mkIf config.plugins.navic.enable {
            __unkeyed-1 = "navic";
            inherit cond;
            color_correction = "static";
            navic_opts = {
              highlight = true;
              depth_limit = 5;
              depth_limit_indicator = "...";
            };
          })
        ];

        lualine_x = [
          {
            __unkeyed-1 = "filename";
            cond.__raw = ''
              function()
                if vim.fn.winwidth(0) >= 120 then
                  return true
                end

                local ok, navic = pcall(require, "nvim-navic")
                return not ok or not navic.is_available()
              end
            '';
            newfile_status = true;
            path = 3;
            # Shorten path names to fit navic component
            shorting_target = 150;
            symbols = {
              modified = "";
              readonly = "";
              newfile = "";
            };
          }
        ];
      };
    };
  };
}
