{
  config,
  lib,
  pkgs,
  ...
}:
let
  triggerLoad = lib.optionalString config.plugins.lz-n.enable ''require("lz.n").trigger_load("sidekick.nvim")'';
  mkCliMap =
    {
      key,
      provider,
      binary,
      desc,
      mode ? [
        "n"
        "x"
      ],
    }:
    {
      inherit mode key;
      action.__raw = ''
        function()
          if vim.fn.executable("${binary}") ~= 1 then
            vim.notify("${binary} CLI not found in PATH", vim.log.levels.WARN)
            return
          end
          ${triggerLoad}
          require("sidekick.cli").toggle({ name = "${provider}", focus = true })
        end
      '';
      options = {
        inherit desc;
      };
    };
in
{
  config = {
    plugins = {
      sidekick = {
        # sidekick.nvim documentation
        # See: https://github.com/folke/sidekick.nvim
        enable = builtins.elem "sidekick" config.khanelivim.ai.plugins;

        package = pkgs.vimPlugins.sidekick-nvim.overrideAttrs (oldAttrs: {
          patches = (oldAttrs.patches or [ ]) ++ [
            (pkgs.fetchpatch {
              url = "https://github.com/folke/sidekick.nvim/pull/322.patch";
              hash = "sha256-0B8ScG2+I0kHajjplbtSzY0yve6u7EJIn05FXvxmfTY=";
            })
          ];
        });

        lazyLoad.settings = {
          event = [
            "InsertEnter"
            "LspAttach"
          ];
          cmd = [ "Sidekick" ];
          lazy = true;
        };

        settings = {
          cli.tools = {
            claude_yolo = {
              # --permission-mode bypassPermissions alone still honors any
              # explicit `permissions.ask` rules from the user's global Claude
              # settings.json (e.g. git push, sudo, curl) - only an explicit
              # --settings override with an empty ask array clears it. `deny`
              # rules still merge across every settings layer regardless.
              cmd = [
                "claude"
                "--permission-mode"
                "bypassPermissions"
                "--settings"
                ''{"permissions":{"ask":[],"defaultMode":"bypassPermissions"}}''
              ];
              is_proc = "\\<claude\\>";
              url = "https://github.com/anthropics/claude-code";
              resume = [ "--resume" ];
              continue = [ "--continue" ];
              format.__raw = ''
                function(text)
                  local Text = require("sidekick.text")

                  Text.transform(text, function(str)
                    return str:find("[^%w/_%.%-]") and ('"' .. str .. '"') or str
                  end, "SidekickLocFile")

                  local ret = Text.to_string(text)
                  ret = ret:gsub("@([^@]-) :L(%d+)%-L(%d+)", "@%1#L%2-%3")

                  return ret
                end
              '';
            };

            codex_yolo = {
              cmd = [
                "codex"
                "--dangerously-bypass-approvals-and-sandbox"
                "--dangerously-bypass-hook-trust"
              ];
              is_proc = "\\<codex\\>";
              url = "https://github.com/openai/codex";
              resume = [ "resume" ];
              continue = [
                "resume"
                "--last"
              ];
            };

            copilot_yolo = {
              cmd = [
                "copilot"
                "--mode"
                "autopilot"
                "--yolo"
              ];
              is_proc.__raw = ''
                function(_, proc)
                  local re = vim.regex("\\<copilot\\>")
                  return re:match_str(proc.cmd) and not proc.cmd:find("language%-server") or false
                end
              '';
              url = "https://github.com/github/copilot-cli";
              resume = [ "--resume" ];
              continue = [ "--continue" ];
            };

            antigravity_yolo = {
              cmd = [
                "agy"
                "--dangerously-skip-permissions"
              ];
              is_proc = "\\<agy\\>";
              url = "https://antigravity.google/docs/cli-overview";
              resume = [ "--continue" ];
              continue = [ "--continue" ];
              format.__raw = ''
                function(text)
                  local Text = require("sidekick.text")

                  Text.transform(text, function(str)
                    return str:find("[^%w/_%.%-]") and ('"' .. str .. '"') or str
                  end, "SidekickLocFile")

                  return Text.to_string(text)
                end
              '';
            };

            gemini_yolo = {
              cmd = [
                "gemini"
                "--yolo"
              ];
              is_proc = "\\<gemini\\>";
              url = "https://github.com/google-gemini/gemini-cli";
              resume = [ "--resume" ];
              continue = [
                "--resume"
                "latest"
              ];
              format.__raw = ''
                function(text)
                  local Text = require("sidekick.text")

                  Text.transform(text, function(str)
                    return str:gsub("([^%w/_%.%-])", "\\%1")
                  end, "SidekickLocFile")

                  return Text.to_string(text)
                end
              '';
            };

            opencode_yolo = {
              cmd = [
                "opencode"
                "--mini"
                "--auto"
              ];
              env = {
                OPENCODE_THEME = "system";
              };
              keys = {
                prompt = [
                  "<a-p>"
                  "prompt"
                ];
              };
              is_proc = "\\<opencode\\>";
              url = "https://github.com/sst/opencode";
              continue = [ "--continue" ];
              native_scroll = true;
            };

            pi_yolo = {
              cmd = [ "pi" ];
              is_proc = "\\<pi\\>";
              url = "https://github.com/badlogic/pi-mono";
              resume = [ "--resume" ];
              continue = [ "--continue" ];
              native_scroll = false;
            };
          };
        };
      };

      which-key.settings.spec = lib.optionals config.plugins.sidekick.enable [
        {
          __unkeyed-1 = "<leader>as";
          group = "Sidekick";
          icon = "󰚩";
          mode = [
            "n"
            "v"
          ];
        }
        {
          __unkeyed-1 = "<leader>asy";
          group = "Sidekick YOLO";
          icon = "󰐃";
          mode = [
            "n"
            "v"
          ];
        }
      ];
    };

    keymaps =
      (lib.optionals (!config.plugins.blink-cmp.enable && config.plugins.sidekick.enable) [
        {
          mode = "n";
          key = "<Tab>";
          action.__raw = ''
            function()
              -- if there is a next edit, jump to it, otherwise apply it if any
              if package.loaded["sidekick"] and require("sidekick").nes_jump_or_apply() then
                return
              end
              ${lib.optionalString config.plugins.copilot-lsp.enable ''
                if vim.b[vim.api.nvim_get_current_buf()].nes_state then
                  require("copilot-lsp.nes").apply_pending_nes()
                  require("copilot-lsp.nes").walk_cursor_end_edit()
                  return
                end
              ''}
              vim.cmd.bnext()
            end
          '';
          options = {
            desc = "Goto/Apply Next Edit Suggestion or Next Buffer";
          };
        }
        {
          mode = "i";
          key = "<Tab>";
          action.__raw = ''
            function()
              -- if there is a next edit, jump to it, otherwise apply it if any
              if not require("sidekick").nes_jump_or_apply() then
                return "<Tab>" -- fallback to normal tab
              end
            end
          '';
          options = {
            expr = true;
            desc = "Goto/Apply Next Edit Suggestion";
          };
        }
      ])
      ++ (lib.optionals (config.plugins.blink-cmp.enable && config.plugins.sidekick.enable) [
        {
          mode = "n";
          key = "<Tab>";
          action.__raw = ''
            function()
              -- Try sidekick NES first
              if package.loaded["sidekick"] and require("sidekick").nes_jump_or_apply() then
                return
              end
              -- Try copilot-lsp NES if available
              ${lib.optionalString config.plugins.copilot-lsp.enable ''
                if vim.b[vim.api.nvim_get_current_buf()].nes_state then
                  require("copilot-lsp.nes").apply_pending_nes()
                  require("copilot-lsp.nes").walk_cursor_end_edit()
                  return
                end
              ''}
              vim.cmd.bnext()
            end
          '';
          options = {
            desc = "Goto/Apply Next Edit Suggestion or Next Buffer";
          };
        }
      ])
      ++ lib.optionals config.plugins.sidekick.enable [
        {
          mode = "n";
          key = "<leader>ast";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").toggle({ focus = true })
            end
          '';
          options.desc = "Sidekick Toggle";
        }
        {
          mode = [
            "n"
            "v"
          ];
          key = "<leader>asP";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").prompt()
            end
          '';
          options.desc = "Ask Prompt";
        }
        {
          mode = [
            "n"
            "x"
          ];
          key = "<leader>ass";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").send({ msg = "{this}" })
            end
          '';
          options.desc = "Send This";
        }
        {
          mode = "n";
          key = "<leader>asf";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").send({ msg = "{file}" })
            end
          '';
          options.desc = "Send File";
        }
        {
          mode = "n";
          key = "<leader>asd";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").send({ prompt = "diagnostics" })
            end
          '';
          options.desc = "Send Buffer Diagnostics";
        }
        {
          mode = "n";
          key = "<leader>asD";
          action.__raw = ''
            function()
              ${triggerLoad}
              require("sidekick.cli").send({ prompt = "diagnostics_all" })
            end
          '';
          options.desc = "Send Workspace Diagnostics";
        }
        (mkCliMap {
          key = "<leader>asc";
          provider = "claude";
          binary = "claude";
          desc = "Claude Toggle";
        })
        (mkCliMap {
          key = "<leader>asC";
          provider = "copilot";
          binary = "copilot";
          desc = "Copilot Toggle";
        })
        (mkCliMap {
          key = "<leader>asa";
          provider = "antigravity";
          binary = "agy";
          desc = "Antigravity Toggle";
        })
        (mkCliMap {
          key = "<leader>asg";
          provider = "gemini";
          binary = "gemini";
          desc = "Gemini Toggle";
        })
        (mkCliMap {
          key = "<leader>aso";
          provider = "opencode";
          binary = "opencode";
          desc = "Opencode Toggle";
        })
        (mkCliMap {
          key = "<leader>asx";
          provider = "codex";
          binary = "codex";
          desc = "Codex Toggle";
        })
        (mkCliMap {
          key = "<leader>asp";
          provider = "pi";
          binary = "pi";
          desc = "PI Coding Agent Toggle";
        })
        (mkCliMap {
          key = "<leader>asyc";
          provider = "claude_yolo";
          binary = "claude";
          desc = "Claude YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asyC";
          provider = "copilot_yolo";
          binary = "copilot";
          desc = "Copilot YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asya";
          provider = "antigravity_yolo";
          binary = "agy";
          desc = "Antigravity YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asyg";
          provider = "gemini_yolo";
          binary = "gemini";
          desc = "Gemini YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asyo";
          provider = "opencode_yolo";
          binary = "opencode";
          desc = "Opencode YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asyx";
          provider = "codex_yolo";
          binary = "codex";
          desc = "Codex YOLO Toggle";
        })
        (mkCliMap {
          key = "<leader>asyp";
          provider = "pi_yolo";
          binary = "pi";
          desc = "PI Coding Agent YOLO Toggle";
        })
      ];
  };
}
