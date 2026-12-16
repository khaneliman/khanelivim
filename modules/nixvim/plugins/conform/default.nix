{
  config,
  lib,
  pkgs,
  ...
}:
{
  plugins = {
    conform-nvim = {
      # conform-nvim documentation
      # See: https://github.com/stevearc/conform.nvim
      enable = lib.mkDefault true;

      autoInstall = {
        enable = lib.mkDefault true;
        overrides = {
          swift_format = lib.mkIf pkgs.stdenv.hostPlatform.isLinux null;
        };
      };

      lazyLoad.settings = {
        cmd = [
          "ConformInfo"
        ];
        event = [ "BufWritePre" ];
      };

      luaConfig.pre = ''
        local slow_format_filetypes = {}
        local web_tools = require("khanelivim.web_tools")
      '';
      luaConfig.post = ''
        local conform = require("conform")
        for _, ft in ipairs({
          "javascript", "javascriptreact", "typescript", "typescriptreact", "html", "css", "scss", "sass",
        }) do
          conform.formatters_by_ft[ft] = function(bufnr)
            return web_tools.preferred_formatters(bufnr, ft).formatters
          end
        end

        -- JSON keeps its own fallback order regardless of the web diagnostics owner.
        for _, ft in ipairs({ "json", "jsonc" }) do
          local defaults = conform.formatters_by_ft[ft]
          if type(defaults) == "table" and defaults[1] == "prettierd" then
            conform.formatters_by_ft[ft] = function(bufnr)
              return vim.tbl_extend("force", defaults, { web_tools.prettier(bufnr) })
            end
          end
        end
      '';

      settings = {
        default_format_opts = {
          lsp_format = "fallback";
        };

        format_on_save = /* Lua */ ''
          function(bufnr)
            if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
              return
            end

             -- Disable autoformat for slow filetypes
            if slow_format_filetypes[vim.bo[bufnr].filetype] then
              return
            end

             -- Disable autoformat for files in a certain path
            local bufname = vim.api.nvim_buf_get_name(bufnr)
            if bufname:match("/node_modules/") or bufname:match("/.direnv/") then
              return
            end

            local function on_format(err)
              if err and err:match("timeout$") then
                slow_format_filetypes[vim.bo[bufnr].filetype] = true
              end
            end

            return { timeout_ms = 500, lsp_format = "fallback" }, on_format
           end
        '';

        format_after_save = /* Lua */ ''
          function(bufnr)
            if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
              return
            end

            if not slow_format_filetypes[vim.bo[bufnr].filetype] then
              return
            end

            return { lsp_format = "fallback" }
          end
        '';

        # NOTE:
        # Conform will run multiple formatters sequentially
        # [ "1" "2" "3"]
        # Add stop_after_first to run only the first available formatter
        # { "__unkeyed-1" = "foo"; "__unkeyed-2" = "bar"; stop_after_first = true; }
        # Use the "*" filetype to run formatters on all filetypes.
        # Use the "_" filetype to run formatters on filetypes that don't
        # have other formatters configured.
        formatters_by_ft = {
          bash = [
            "shellcheck"
            "shellharden"
            "shfmt"
          ];
          bicep = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ "bicep" ];
          c = [ "clang_format" ];
          cmake = [ "cmake_format" ];
          cpp = [ "clang_format" ];
          cs = [ "csharpier" ];
          css = [ "stylelint" ];
          scss = [ "stylelint" ];
          sass = [ "stylelint" ];
          fish = [ "fish_indent" ];
          fsharp = [ "fantomas" ];
          gdscript = [ "gdformat" ];
          go = [ "golines" ];
          java = [ "google-java-format" ];
          javascript = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          javascriptreact = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          json = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            __unkeyed-3 = "jq";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          jsonc = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          html = [ "prettier" ];
          http = [ "kulala-fmt" ];
          kdl = [ "kdlfmt" ];
          lua = [ "stylua" ];
          markdown = [ "deno_fmt" ];
          nix = [ "nixfmt" ];
          python = [
            "ruff_organize_imports"
            "ruff_format"
          ];
          rest = [ "kulala-fmt" ];
          rust = [ "rustfmt" ];
          sh = [
            "shellcheck"
            "shellharden"
            "shfmt"
          ];
          sql = [ "sqlfluff" ];
          swift = [ "swift_format" ];
          terraform = [ "terraform_fmt" ];
          toml = [ "taplo" ];
          typescript = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          typescriptreact = {
            __unkeyed-1 = "prettierd";
            __unkeyed-2 = "biome";
            timeout_ms = 2000;
            stop_after_first = true;
          };
          xml = [
            "xmlformat"
            "xmllint"
          ];
          yaml = [ "yamlfmt" ];
          zig = [ "zigfmt" ];
          "_" = [
            "squeeze_blanks"
            "trim_whitespace"
            "trim_newlines"
          ];
        };

        formatters =
          let
            webFormatter =
              name: emptyConfig:
              let
                install = config.plugins.conform-nvim.autoInstall;
                package = install.overrides.${name} or pkgs.${name};
                command = if install.enable && package != null then lib.getExe' package name else name;
              in
              lib.nixvim.mkRaw ''web_tools.formatter("${command}", ${lib.nixvim.toLuaObject emptyConfig})'';
          in
          {
            biome = webFormatter "biome" (builtins.toFile "biome.json" "{}");
            csharpier = {
              command = lib.getExe pkgs.csharpier;
            };
            prettier = webFormatter "prettier" (builtins.toFile "prettier.json" "{}");
            prettierd = webFormatter "prettierd" null;
            stylelint = webFormatter "stylelint" (builtins.toFile "stylelint.json" ''{"rules":{}}'');
          };
      };
    };
  };

  keymaps = lib.optionals config.plugins.conform-nvim.enable [
    {
      action = ":Conform<CR>";
      mode = [
        "v"
        "x"
      ];
      key = "<leader>lf";
      options = {
        silent = true;
        desc = "Format selection";
      };
    }
    {
      action.__raw = ''
        function()
          vim.cmd('Conform');
        end
      '';
      mode = "n";
      key = "<leader>lf";
      options = {
        silent = true;
        desc = "Format buffer";
      };
    }
  ];

  userCommands = lib.mkIf config.plugins.conform-nvim.enable {
    Conform = {
      desc = "Formatting using conform.nvim";
      range = true;
      command.__raw = ''
        function(args)
          ${lib.optionalString config.plugins.lz-n.enable "require('lz.n').trigger_load('conform.nvim')"}
          local range = nil
          if args.count ~= -1 then
            local end_line = vim.api.nvim_buf_get_lines(0, args.line2 - 1, args.line2, true)[1]
            range = {
              start = { args.line1, 0 },
              ["end"] = { args.line2, end_line:len() },
            }
          end
          require("conform").format({ async = true, lsp_format = "fallback", range = range },
          function(err)
            if not err then
              local mode = vim.api.nvim_get_mode().mode
              if vim.startswith(string.lower(mode), "v") then
                vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", true)
              end
            end
          end)
        end
      '';
    };
    WebToolingInfo = {
      desc = "Show detected web tooling for the current workspace";
      command.__raw = ''
        function()
          local details = require("khanelivim.web_tools").describe(0)
          local preferred = details.preferred
          local lines = {
            "Filetype: " .. details.filetype,
            "Biome: " .. (details.detected.biome or "none"),
            "ESLint: " .. (details.detected.eslint or "none"),
            "Prettier: " .. (details.detected.prettier or "none"),
          }

          if preferred then
            table.insert(lines, "Formatter owner: " .. preferred.owner)
            table.insert(lines, "Formatters: " .. table.concat(vim.tbl_filter(function(item)
              return type(item) == "string"
            end, preferred.formatters), ", "))
          else
            table.insert(lines, "Formatter owner: none")
          end

          table.insert(lines, "Diagnostics owner: " .. (details.diagnostics_owner or "none"))

          vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "Web Tooling" })
        end
      '';
    };
  };
}
