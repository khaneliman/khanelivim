{
  config,
  lib,
  pkgs,
  ...
}:
let
  webServerCommand =
    server: name: arg:
    let
      package = config.lsp.servers.${server}.package;
      command = if package == null then name else lib.getExe' package name;
    in
    lib.nixvim.mkRaw ''require("khanelivim.web_tools").server_cmd("${command}", "${arg}")'';
in
{
  imports = [
    # keep-sorted start
    ./lsp/ccls.nix
    ./lsp/clangd.nix
    ./lsp/harper-ls.nix
    ./lsp/helm-ls.nix
    ./lsp/lspconfig.nix
    ./lsp/nil-ls.nix
    ./lsp/nixd.nix
    ./lsp/rust-analyzer.nix
    ./lsp/typos-lsp.nix
    # keep-sorted end
  ];

  lsp = {
    completion = {
      enable = config.khanelivim.completion.tool == "native";
      settings.autotrigger = true;
    };
    inlayHints.enable = true;
    inlineCompletion = {
      enable = true;
      activate =
        !config.plugins.blink-cmp.enable
        && !config.plugins.copilot-lua.enable
        && !config.plugins.minuet.enable
        && !config.plugins.sidekick.enable;
    };
    linkedEditingRange.enable = true;
    onTypeFormatting = {
      enable = true;
      activate = !config.plugins.conform-nvim.enable;
    };

    servers = {
      "*" = {
        config = {
          capabilities = {
            textDocument = {
              semanticTokens = {
                multilineTokenSupport = true;
              };
            };
          };
        };
      };
      angularls = {
        enable = true;
        config = {
          # Upstream root detection is fine once we stop forcing `.git` on
          # every server, but Angular LS should still require a real workspace.
          workspace_required = true;
          # Upstream includes `typescriptreact`, which lets angularls attach in
          # React workspaces. Keep the Angular-relevant filetypes only.
          filetypes = [
            "typescript"
            "html"
            "htmlangular"
          ];
        };
      };
      bashls.enable = true;
      biome = {
        enable = true;
        config = {
          cmd = webServerCommand "biome" "biome" "lsp-proxy";
          root_dir.__raw = ''require("khanelivim.web_tools").server_root("biome")'';
          filetypes = [
            "javascript"
            "javascriptreact"
            "typescript"
            "typescriptreact"
            "json"
            "jsonc"
            "css"
            "html"
          ];
        };
      };
      cmake.enable = true;
      copilot.enable =
        builtins.elem "copilot-lsp" config.khanelivim.ai.plugins && !config.plugins.copilot-lua.enable;
      cssls.enable = true;
      dockerls.enable = lib.elem "dockerls" config.khanelivim.lsp.docker;
      docker_language_server.enable = lib.elem "docker-language-server" config.khanelivim.lsp.docker;
      eslint = {
        enable = true;
        config = {
          cmd = webServerCommand "eslint" "vscode-eslint-language-server" "--stdio";
          root_dir.__raw = ''require("khanelivim.web_tools").server_root("eslint")'';
          settings = {
            # Keep formatting with conform/prettier/biome and let ESLint focus on
            # diagnostics and fix/code-action workflows.
            format = false;
            # Upstream can resolve a workspace-local ESLint install on its own,
            # but Nix-managed projects need an explicit global fallback.
            nodePath = "${pkgs.eslint}/lib/node_modules";
          };
        };
      };
      emmylua_ls.enable = config.khanelivim.lsp.lua == "emmylua-ls";
      lua_ls.enable = config.khanelivim.lsp.lua == "lua-ls";
      fish_lsp.enable = true;
      fsautocomplete.enable = true;
      fsharp_language_server = {
        enable = false;
        # TODO: package FSharpLanguageServer
        # cmd = [ "${pkgs.fsharp-language-server}/FSharpLanguageServer.dll" ];
      };
      gdscript = {
        enable = true;
        package = pkgs.gdtoolkit_4;
      };
      gopls = {
        enable = true;
        config.settings.gopls = {
          gofumpt = true;
          staticcheck = true;
          analyses = {
            nilness = true;
            unusedparams = true;
            unusedwrite = true;
            useany = true;
          };
          hints = {
            assignVariableTypes = true;
            compositeLiteralFields = true;
            compositeLiteralTypes = true;
            constantValues = true;
            functionTypeParameters = true;
            parameterNames = true;
            rangeVariableTypes = true;
          };
        };
      };
      html.enable = true;
      hyprls.enable = true;
      java_language_server.enable = config.khanelivim.lsp.java == "java-language-server";
      jsonls.enable = true;
      marksman.enable = true;
      nushell.enable = true;
      pyright.enable = config.khanelivim.lsp.python.typeChecker == "pyright";
      pylsp.enable = config.khanelivim.lsp.python.typeChecker == "pylsp";
      basedpyright.enable = config.khanelivim.lsp.python.typeChecker == "basedpyright";
      ty = {
        enable = config.khanelivim.lsp.python.typeChecker == "ty";
        package = pkgs.ty;
      };
      qmlls.enable = true;
      ruff.enable = lib.elem "ruff" config.khanelivim.lsp.python.linters;
      roslyn_ls.enable = config.khanelivim.lsp.csharp == "roslyn_ls";
      sqls.enable = true;
      stylelint_lsp = {
        enable = true;
        config = {
          cmd = [
            (lib.getExe pkgs.stylelint-lsp)
            "--stdio"
          ];
          root_dir.__raw = ''require("khanelivim.web_tools").server_root("stylelint")'';
          workspace_required = true;
        };
      };
      tailwindcss = {
        enable = true;
        config.filetypes = [
          "css"
          "scss"
          "sass"
          "html"
          "javascriptreact"
          "typescriptreact"
          "vue"
          "svelte"
        ];
      };
      taplo.enable = true;
      teal_ls.enable = true;
      ts_ls.enable = config.khanelivim.lsp.typescript == "ts_ls";
      tsc = {
        enable = config.khanelivim.lsp.typescript == "tsc";
        package = pkgs.typescript;
      };
      vtsls = {
        enable = config.khanelivim.lsp.typescript == "vtsls";
        package = pkgs.vtsls;
        config.settings = {
          vtsls.autoUseWorkspaceTsdk = true;
          typescript = {
            preferences.includePackageJsonAutoImports = "on";
            suggest.completeFunctionCalls = true;
          };
        };
      };
      yamlls.enable = true;
    };
  };

  autoCmd = [
    {
      event = [
        "BufWinEnter"
        "LspAttach"
      ];
      callback.__raw = ''
        function(args)
          local bufnr = args.buf
          if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end
          if vim.bo[bufnr].filetype == "bigfile" then return end

          local win = vim.fn.bufwinid(bufnr)
          if win == -1 then return end

          local has_lsp_folding = vim.iter(vim.lsp.get_clients({ bufnr = bufnr })):any(function(client)
            return client:supports_method("textDocument/foldingRange")
          end)

          vim.api.nvim_win_call(win, function()
            if has_lsp_folding then
              vim.wo.foldmethod = "expr"
              vim.wo.foldexpr = "v:lua.vim.lsp.foldexpr()"
              if vim.lsp.foldtext then
                vim.wo.foldtext = "v:lua.vim.lsp.foldtext()"
              end
            end
          end)
        end
      '';
    }
    {
      event = "LspAttach";
      callback.__raw = ''
        function(args)
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if not client then return end
          local web_tools = require("khanelivim.web_tools")
          local filetype = vim.bo[args.buf].filetype

          if web_tools.is_web_or_json(filetype) then
            local diagnostics_owner = web_tools.preferred_diagnostics_owner(args.buf)

            if client.name == "eslint" and diagnostics_owner == "biome" then
              vim.lsp.buf_detach_client(args.buf, client.id)
              return
            end

            if client.name == "biome" and diagnostics_owner == "eslint" then
              vim.lsp.buf_detach_client(args.buf, client.id)
              return
            end

            ${lib.optionalString config.plugins.conform-nvim.enable ''
              local web_formatting_clients = {
                angularls = true,
                biome = true,
                cssls = true,
                eslint = true,
                html = true,
                ts_ls = true,
                tsc = true,
                vtsls = true,
              }

              if web_tools.is_web_filetype(filetype) and web_formatting_clients[client.name] then
                client.server_capabilities.documentFormattingProvider = false
                client.server_capabilities.documentRangeFormattingProvider = false
              end
            ''}
          end

          local python_type_checkers = {
            pyright = true,
            basedpyright = true,
            pylsp = true,
            ty = true,
          }

          if client.name == "ruff" then
            local has_python_type_checker = vim.iter(vim.lsp.get_clients({ bufnr = args.buf })):any(function(other)
              return other.id ~= client.id and python_type_checkers[other.name]
            end)

            if has_python_type_checker then
              client.server_capabilities.hoverProvider = false
            end
            return
          end

          if python_type_checkers[client.name] then
            for _, other in ipairs(vim.lsp.get_clients({ bufnr = args.buf })) do
              if other.name == "ruff" then
                other.server_capabilities.hoverProvider = false
              end
            end
          end
        end
      '';
    }
    {
      event = [
        "BufEnter"
        "CursorHold"
        "InsertLeave"
        "LspAttach"
      ];
      callback.__raw = ''
        function(args)
          local bufnr = args.buf
          if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end

          local jdtls_client = vim.iter(vim.lsp.get_clients({ bufnr = bufnr })):find(function(client)
            return client.name == "jdtls"
          end)

          if
            jdtls_client
            and _G.khanelivim_jdtls
            and _G.khanelivim_jdtls.is_large_gradle_workspace(jdtls_client.config.root_dir)
          then
            vim.lsp.codelens.enable(false, { bufnr = bufnr })
            return
          end

          local supports_codelens = vim.iter(vim.lsp.get_clients({ bufnr = bufnr })):any(function(client)
            return client:supports_method("textDocument/codeLens")
          end)

          if not supports_codelens then return end
          if args.event == "LspAttach" then
            vim.lsp.codelens.enable(true, { bufnr = bufnr })
          end

          if not vim.lsp.codelens.is_enabled({ bufnr = bufnr }) then return end

          vim.lsp.codelens.enable(true, { bufnr = bufnr })
        end
      '';
    }
  ];

  keymaps = [
    {
      key = "<leader>lT";
      mode = "n";
      action = "<cmd>ToolingInfo<CR>";
      options = {
        silent = true;
        desc = "Tooling info";
      };
    }
    {
      key = "<leader>lH";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.diagnostic.open_float";
      options = {
        silent = true;
        desc = "Diagnostic open_float";
      };
    }
    {
      key = "<leader>l[";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          vim.diagnostic.jump({
            count = -1,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Previous diagnostic";
      };
    }
    {
      key = "<leader>l]";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          vim.diagnostic.jump({
            count = 1,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Next diagnostic";
      };
    }
    {
      key = "<leader>lE";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local format = function(diagnostic)
            local source = diagnostic.source and string.format(" [%s]", diagnostic.source) or ""
            local code = diagnostic.code and string.format(" (%s)", diagnostic.code) or ""
            local message = diagnostic.message:gsub("%s+", " ")
            return string.format("%s%s%s", message, source, code)
          end

          vim.diagnostic.setqflist({
            open = true,
            severity = { min = vim.diagnostic.severity.WARN },
            title = "Workspace Diagnostics",
            format = format,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Workspace diagnostics list";
      };
    }
    {
      key = "<leader>lW";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local format = function(diagnostic)
            local source = diagnostic.source and string.format(" [%s]", diagnostic.source) or ""
            local code = diagnostic.code and string.format(" (%s)", diagnostic.code) or ""
            local message = diagnostic.message:gsub("%s+", " ")
            return string.format("%s%s%s", message, source, code)
          end

          vim.diagnostic.setqflist({
            open = true,
            severity = { min = vim.diagnostic.severity.ERROR, max = vim.diagnostic.severity.ERROR },
            title = "Workspace Errors",
            format = format,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Workspace errors list";
      };
    }
    {
      key = "<leader>lq";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local format = function(diagnostic)
            local source = diagnostic.source and string.format(" [%s]", diagnostic.source) or ""
            local code = diagnostic.code and string.format(" (%s)", diagnostic.code) or ""
            local message = diagnostic.message:gsub("%s+", " ")
            return string.format("%s%s%s", message, source, code)
          end

          vim.diagnostic.setloclist({
            open = true,
            severity = { min = vim.diagnostic.severity.WARN },
            title = "Buffer Diagnostics",
            format = format,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Buffer diagnostics list";
      };
    }
    {
      key = "<leader>le";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local format = function(diagnostic)
            local source = diagnostic.source and string.format(" [%s]", diagnostic.source) or ""
            local code = diagnostic.code and string.format(" (%s)", diagnostic.code) or ""
            local message = diagnostic.message:gsub("%s+", " ")
            return string.format("%s%s%s", message, source, code)
          end

          vim.diagnostic.setloclist({
            open = true,
            severity = { min = vim.diagnostic.severity.ERROR, max = vim.diagnostic.severity.ERROR },
            title = "Buffer Errors",
            format = format,
          })
        end
      '';
      options = {
        silent = true;
        desc = "Buffer errors list";
      };
    }
  ];

  keymapsOnEvents.LspAttach = [
    {
      key = "<leader>lr";
      mode = "n";
      action = "grn";
      options = {
        remap = true;
        desc = "Rename Symbol";
      };
    }
    (lib.mkIf (!config.plugins.conform-nvim.enable) {
      action.__raw = "vim.lsp.buf.format";
      mode = "v";
      key = "<leader>lf";
      options = {
        silent = true;
        buffer = false;
        desc = "Format selection";
      };
    })
    {
      key = "<leader>lI";
      mode = "n";
      action = "<cmd>checkhealth vim.lsp<CR>";
      options = {
        silent = true;
        desc = "LSP info";
      };
    }
    {
      key = "<leader>lQ";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local supports_workspace_diagnostics = vim.iter(vim.lsp.get_clients({ bufnr = 0 })):any(function(client)
            return client:supports_method("workspace/diagnostic")
          end)

          if not supports_workspace_diagnostics then
            vim.notify("No attached LSP supports workspace diagnostics", vim.log.levels.INFO)
            return
          end

          vim.lsp.buf.workspace_diagnostics()
        end
      '';
      options = {
        silent = true;
        desc = "Workspace diagnostics";
      };
    }
    {
      key = "<leader>lX";
      mode = "n";
      action = "<cmd>lsp restart<CR>";
      options = {
        silent = true;
        desc = "Restart LSP";
      };
    }
    {
      key = "<leader>lx";
      mode = "n";
      action = lib.nixvim.mkRaw ''
        function()
          local supports_codelens = vim.iter(vim.lsp.get_clients({ bufnr = 0 })):any(function(client)
            return client:supports_method("textDocument/codeLens")
          end)

          if not supports_codelens then
            vim.notify("No attached LSP supports code lens", vim.log.levels.INFO)
            return
          end

          vim.lsp.codelens.run()
        end
      '';
      options = {
        silent = true;
        desc = "Run code lens";
      };
    }
  ]
  ++ lib.optionals (!config.plugins.glance.enable) [
    {
      action = "<CMD>PeekDefinition textDocument/definition<CR>";
      mode = "n";
      key = "<leader>lp";
      options = {
        desc = "Preview definition";
      };
    }
    {
      action = "<CMD>PeekDefinition textDocument/typeDefinition<CR>";
      mode = "n";
      key = "<leader>lP";
      options = {
        desc = "Preview type definition";
      };
    }
  ]
  ++ lib.optionals (!config.plugins.conform-nvim.enable) [
    # Format keymap (if conform-nvim is not enabled)
    {
      key = "<leader>lf";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.format";
      options = {
        silent = true;
        desc = "Lsp buf format";
      };
    }
  ]
  ++
    lib.optionals
      (
        !config.plugins.fzf-lua.enable
        || (config.plugins.snacks.enable && lib.hasAttr "picker" config.plugins.snacks.settings)
      )
      [
        # Code action keymap (if fzf-lua is not enabled)
        {
          key = "gra";
          mode = "n";
          action = lib.nixvim.mkRaw "vim.lsp.buf.code_action";
          options = {
            silent = true;
            desc = "Code Action";
          };
        }
        {
          key = "<leader>la";
          mode = "n";
          action = lib.nixvim.mkRaw "vim.lsp.buf.code_action";
          options = {
            silent = true;
            desc = "Lsp buf code_action";
          };
        }
      ]
  ++ lib.optionals (config.khanelivim.lsp.navigation == "native") [
    {
      key = "gd";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.definition";
      options = {
        silent = true;
        desc = "Goto definition";
      };
    }
    {
      key = "gD";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.declaration";
      options = {
        silent = true;
        desc = "Goto declaration";
      };
    }
    {
      key = "grr";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.references";
      options = {
        silent = true;
        nowait = true;
        desc = "Goto references";
      };
    }
    {
      key = "gri";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.implementation";
      options = {
        silent = true;
        desc = "Goto implementation";
      };
    }
    {
      key = "gy";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.type_definition";
      options = {
        silent = true;
        desc = "Goto type definition";
      };
    }
    {
      key = "<leader>ld";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.definition";
      options = {
        silent = true;
        desc = "Lsp buf definition";
      };
    }
    {
      key = "<leader>lD";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.references";
      options = {
        silent = true;
        desc = "Lsp buf references";
      };
    }
    {
      key = "<leader>li";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.implementation";
      options = {
        silent = true;
        desc = "Lsp buf implementation";
      };
    }
    {
      key = "<leader>lt";
      mode = "n";
      action = lib.nixvim.mkRaw "vim.lsp.buf.type_definition";
      options = {
        silent = true;
        desc = "Lsp buf type definition";
      };
    }
  ];

  plugins = {
    lsp-format = {
      enable = !config.plugins.conform-nvim.enable && config.plugins.lspconfig.enable;
      luaConfig.post = ''
        require("khanelivim.autoformat").setup_lsp_format()
      '';
    };
    lsp-signature.enable =
      config.plugins.lspconfig.enable && config.khanelivim.ui.signatureHelp == "lsp-signature";

    which-key.settings.spec = [
      {
        __unkeyed-1 = "gx";
        desc = "Open Document Link";
      }
      {
        __unkeyed-1 = "<leader>l";
        group = "LSP";
        icon = " ";
        mode = [
          "n"
          "v"
        ];
      }
      {
        __unkeyed-1 = "<leader>l[";
        desc = "Prev";
      }
      {
        __unkeyed-1 = "<leader>l]";
        desc = "Next";
      }
      {
        __unkeyed-1 = "<leader>la";
        desc = "Code Action";
      }
      {
        __unkeyed-1 = "<leader>ld";
        desc = "Definition";
      }
      {
        __unkeyed-1 = "<leader>lE";
        desc = "Workspace Diagnostics List";
      }
      {
        __unkeyed-1 = "<leader>lD";
        desc = "References";
      }
      {
        __unkeyed-1 = "<leader>le";
        desc = "Buffer Errors List";
      }
      {
        __unkeyed-1 = "<leader>lf";
        desc = "Format";
      }
      {
        __unkeyed-1 = "<leader>lh";
        desc = "Lsp Hover";
      }
      {
        __unkeyed-1 = "<leader>lI";
        desc = "LSP Info";
      }
      {
        __unkeyed-1 = "<leader>lH";
        desc = "Diagnostic Hover";
      }
      {
        __unkeyed-1 = "<leader>li";
        desc = "Implementation";
      }
      {
        __unkeyed-1 = "<leader>ls";
        group = "LSP Search";
      }
      {
        __unkeyed-1 = "<leader>lq";
        desc = "Buffer Diagnostics List";
      }
      {
        __unkeyed-1 = "<leader>lQ";
        desc = "Workspace Diagnostics";
      }
      {
        __unkeyed-1 = "<leader>lW";
        desc = "Workspace Errors List";
      }
      {
        __unkeyed-1 = "<leader>lt";
        desc = "Type Definition";
      }
      {
        __unkeyed-1 = "<leader>lT";
        desc = "Tooling Info";
      }
      {
        __unkeyed-1 = "<leader>lX";
        desc = "Restart LSP";
      }
      {
        __unkeyed-1 = "<leader>lx";
        desc = "Run Code Lens";
      }
    ];
  };

  userCommands = {
    ToolingInfo = {
      desc = "Show current buffer tooling details";
      command.__raw = ''
        function()
          ${lib.optionalString (
            config.plugins.lz-n.enable && config.plugins.conform-nvim.enable
          ) "pcall(function() require('lz.n').trigger_load('conform.nvim') end)"}
          require("khanelivim.tooling_info").notify(0)
        end
      '';
    };
  };
}
