{
  config,
  lib,
  pkgs,
  ...
}:
{
  # TODO: Consider upstreaming this module to nixvim
  options.plugins.jjsigns = {
    enable = lib.mkEnableOption "jjsigns" // {
      default = builtins.elem "jjsigns" config.khanelivim.jj.integrations;
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.vimUtils.buildVimPlugin {
        pname = "jjsigns.nvim";
        version = "2025-08-27";
        src = pkgs.fetchFromGitHub {
          owner = "evanphx";
          repo = "jjsigns.nvim";
          rev = "f5f5cefef0945cc00ba914584275f9cef8c2e792";
          hash = "sha256-nZu61pIkd85nISneMBy82ZZPB7Wj85Uy2LsOoWo99CE=";
        };
        patches = [
          ./skip-out-of-range-signs.patch
        ];
      };
      description = "jjsigns.nvim package to use.";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {
        enabled = true;
        attach.auto = true;
        signcolumn = true;
        numhl = false;
        linehl = false;
        base = "@-";
        update_debounce = 100;
      };
      description = ''
        Configuration for jjsigns.

        See <https://github.com/evanphx/jjsigns.nvim>
      '';
    };
  };

  config =
    let
      luaConfig = ''
        require('jjsigns').setup(${lib.generators.toLua { } config.plugins.jjsigns.settings})
      '';
      ensureLoaded = ''
        if not vim.g.khanelivim_jjsigns_loaded then
          vim.g.khanelivim_jjsigns_loaded = true
          ${lib.optionalString config.plugins.lz-n.enable ''
            require("lz.n").trigger_load("jjsigns.nvim")
          ''}
          ${lib.optionalString (!config.plugins.lz-n.enable) luaConfig}
        end
      '';
      loadIfJjRepo = ''
        if vim.g.khanelivim_jjsigns_loaded then
          return
        end

        if vim.bo[args.buf].buftype ~= "" then
          return
        end

        local path = vim.api.nvim_buf_get_name(args.buf)
        if path == "" then
          return
        end

        local dir = vim.fn.fnamemodify(path, ":p:h")
        if vim.fn.finddir(".jj", dir .. ";") == "" then
          return
        end

        -- Prefer gitsigns in colocated .jj + .git repositories (including Git worktrees).
        if vim.fn.finddir(".git", dir .. ";") ~= "" or vim.fn.findfile(".git", dir .. ";") ~= "" then
          return
        end

        ${ensureLoaded}
      '';
    in
    lib.mkIf config.plugins.jjsigns.enable {
      dependencies.jujutsu.enable = lib.mkDefault true;

      extraPlugins = [
        {
          plugin = config.plugins.jjsigns.package;
          optional = config.plugins.lz-n.enable;
        }
      ];

      plugins = {
        lz-n = lib.mkIf config.plugins.lz-n.enable {
          plugins = [
            {
              __unkeyed-1 = "jjsigns.nvim";
              cmd = [ "JjSigns" ];
              after = ''
                function()
                  ${luaConfig}
                end
              '';
            }
          ];
        };
      };

      autoCmd = [
        {
          event = [
            "BufReadPost"
            "BufNewFile"
          ];
          callback.__raw = ''
            function(args)
              ${loadIfJjRepo}
            end
          '';
        }
      ];

      keymaps = [
        {
          mode = "n";
          key = "<leader>ugj";
          action.__raw = ''
            function()
              local active
              if not vim.g.khanelivim_jjsigns_loaded then
                ${ensureLoaded}
                active = require("jjsigns.config").config.enabled
              else
                require("jjsigns").toggle()
                active = require("jjsigns.config").config.enabled
              end
              if package.loaded["gitsigns"] then
                require("gitsigns").toggle_signs(not active)
              end
              vim.notify("JjSigns " .. (active and "enabled" or "disabled"), vim.log.levels.INFO)
            end
          '';
          options = {
            desc = "Toggle JjSigns";
          };
        }
        {
          mode = "n";
          key = "<leader>ugS";
          action.__raw = ''
            function()
              ${ensureLoaded}
              vim.cmd("JjSigns toggle_signs")
            end
          '';
          options = {
            desc = "Toggle JjSigns Column";
          };
        }
        {
          mode = "n";
          key = "<leader>ugN";
          action.__raw = ''
            function()
              ${ensureLoaded}
              vim.cmd("JjSigns toggle_numhl")
            end
          '';
          options = {
            desc = "Toggle JjSigns Number Highlight";
          };
        }
        {
          mode = "n";
          key = "<leader>ugL";
          action.__raw = ''
            function()
              ${ensureLoaded}
              vim.cmd("JjSigns toggle_linehl")
            end
          '';
          options = {
            desc = "Toggle JjSigns Line Highlight";
          };
        }
      ];
    };
}
