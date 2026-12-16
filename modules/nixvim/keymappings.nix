{
  config,
  lib,
  nvimAtLeast,
  ...
}:
let
  hasSnacksPicker =
    config.plugins.snacks.enable && lib.hasAttr "picker" config.plugins.snacks.settings;
in
{
  globals = {
    mapleader = " ";
    maplocalleader = " ";
  };

  keymaps =
    let
      linewisePaste = key: put: desc: {
        action.__raw = ''
          function()
            if vim.fn.getregtype() == "V" then
              return "${key}"
            end
            -- g@0 makes :iput repeatable without moving to another line for a count.
            function _G.khanelivim_linewise_paste()
              local command = vim.fn.line(".") .. "${put} " .. vim.v.register
              for _ = 1, vim.v.count1 do
                vim.cmd(command)
              end
            end
            vim.go.operatorfunc = "v:lua.khanelivim_linewise_paste"
            return "g@0"
          end
        '';
        options = {
          inherit desc;
          expr = true;
        };
      };
      normal =
        lib.mapAttrsToList
          (
            key:
            { action, ... }@attrs:
            {
              mode = "n";
              inherit action key;
              options = attrs.options or { };
            }
          )
          (
            {
              "<Space>" = {
                action = "<NOP>";
              };

              # Esc to clear search results
              "<esc>" = {
                action = "<cmd>noh<CR>";
              };

              # Backspace delete in normal
              "<BS>" = {
                action = "<BS>x";
              };

              # fix Y behaviour
              "Y" = {
                action = "y$";
              };

              # back and fourth between the two most recent files
              "<C-c>" = {
                action = "<cmd>b#<CR>";
              };

              # navigate to left/right window
              "<leader>[" = {
                action = "<C-w>h";
                options = {
                  desc = "Left window";
                };
              };
              "<leader>]" = {
                action = "<C-w>l";
                options = {
                  desc = "Right window";
                };
              };
              "<leader>." = {
                action = "<C-w>j";
                options = {
                  desc = "Down window";
                };
              };
              "<leader>," = {
                action = "<C-w>k";
                options = {
                  desc = "Up window";
                };
              };

              # navigate quickfix list
              "]q" = {
                action = "<cmd>cnext<CR>";
                options = {
                  desc = "Next quickfix item";
                };
              };
              "[q" = {
                action = "<cmd>cprev<CR>";
                options = {
                  desc = "Previous quickfix item";
                };
              };

              "<Leader>w" = {
                action = "<Cmd>w<CR>"; # Action to perform (save the file in this case)
                options = {
                  desc = "Save";
                };
              };

              "j" = {
                action = "v:count == 0 ? 'gj' : 'j'";
                options = {
                  desc = "Move cursor down";
                  expr = true;
                };
              };
              "k" = {
                action = "v:count == 0 ? 'gk' : 'k'";
                options = {
                  desc = "Move cursor up";
                  expr = true;
                };
              };
              "<C-s>" = {
                action = "<Cmd>w<CR>";
                options = {
                  desc = "Save";
                };
              };
              "<Leader>q" = {
                action = "<Cmd>confirm q<CR>";
                options = {
                  desc = "Quit";
                };
              };
              "<leader>bn" = {
                action = "<Cmd>enew<CR>";
                options = {
                  desc = "New buffer";
                };
              };
              "<leader>W" = {
                action = "<Cmd>w!<CR>";
                options = {
                  desc = "Force write";
                };
              };
              "<leader>Q" = {
                action = "<Cmd>q!<CR>";
                options = {
                  desc = "Force quit";
                };
              };

              "<leader>/" = {
                action = "gcc";
                options = {
                  desc = "Toggle comment line";
                  remap = true;
                };
              };

              "|" = {
                action = "<Cmd>vsplit<CR>";
                options = {
                  desc = "Vertical split";
                };
              };
              "-" = {
                action = "<Cmd>split<CR>";
                options = {
                  desc = "Horizontal split";
                };
              };

              "<leader>b]" = {
                action = "<cmd>bnext<CR>";
                options = {
                  desc = "Next buffer";
                };
              };
              "<leader>b[" = {
                action = "<cmd>bprevious<CR>";
                options = {
                  desc = "Previous buffer";
                };
              };
              "H" = {
                action = "<cmd>bprevious<CR>";
                options = {
                  desc = "Previous buffer";
                };
              };
              "L" = {
                action = "<cmd>bnext<CR>";
                options = {
                  desc = "Next buffer";
                };
              };
              "<S-TAB>" = {
                action = "<cmd>bprevious<CR>";
                options = {
                  desc = "Previous buffer";
                };
              };
              "<C-Up>" = {
                action = "<cmd>resize -2<CR>";
              };
              "<C-Down>" = {
                action = "<cmd>resize +2<CR>";
              };
              "<C-Left>" = {
                action = "<cmd>vertical resize +2<CR>";
              };
              "<C-Right>" = {
                action = "<cmd>vertical resize -2<CR>";
              };
            }
            // lib.optionalAttrs (!config.plugins.sidekick.enable) {
              "<TAB>" = {
                action = "<cmd>bnext<CR>";
                options = {
                  desc = "Next buffer (default)";
                };
              };
            }
            // lib.optionalAttrs (!(hasSnacksPicker && config.khanelivim.lsp.navigation == "picker")) {
              "gy" = {
                action = ''"+y'';
                options = {
                  desc = "Copy to system clipboard";
                };
              };
            }
            // lib.optionalAttrs (!config.plugins.yanky.enable) {
              "gp" = {
                action = ''"+p'';
                options = {
                  desc = "Paste from system clipboard";
                };
              };
            }
            // lib.optionalAttrs (nvimAtLeast "0.12" && !config.plugins.yanky.enable) {
              "[p" = linewisePaste "[p" "iput!" "Paste Above";
              "]p" = linewisePaste "]p" "iput" "Paste Below";
            }
            // (lib.optionalAttrs
              (
                !(
                  config.plugins.snacks.enable
                  && lib.hasAttr "toggle" config.plugins.snacks.settings
                  && config.plugins.snacks.settings.toggle.enabled
                )
              )
              {
                "<leader>udd" = {
                  action.__raw = ''
                    function ()
                      local is_enabled = not vim.diagnostic.is_enabled({ bufnr = 0 })
                      vim.diagnostic.enable(is_enabled, { bufnr = 0 })
                      vim.notify(string.format("Buffer Diagnostics %s", bool2str(is_enabled)), vim.log.levels.INFO)
                    end'';
                  options = {
                    desc = "Buffer Diagnostics toggle";
                  };
                };

                "<leader>udD" = {
                  action.__raw = ''
                    function ()
                      local is_enabled = not vim.diagnostic.is_enabled()
                      vim.diagnostic.enable(is_enabled)
                      vim.notify(string.format("Global Diagnostics %s", bool2str(is_enabled)), vim.log.levels.INFO)
                    end'';
                  options = {
                    desc = "Global Diagnostics toggle";
                  };
                };

                "<leader>ues" = {
                  action.__raw = ''
                    function ()
                      vim.wo.spell = not vim.wo.spell
                      vim.g.spell_enabled = vim.wo.spell
                      vim.notify(string.format("Spell %s", bool2str(vim.g.spell_enabled)), vim.log.levels.INFO)
                    end'';
                  options = {
                    desc = "Spell toggle";
                  };
                };

                "<leader>uew" = {
                  action.__raw = ''
                    function ()
                      vim.wo.wrap = not vim.wo.wrap
                      vim.notify(string.format("Wrap %s", bool2str(vim.wo.wrap)), vim.log.levels.INFO)
                    end'';
                  options = {
                    desc = "Word Wrap toggle";
                  };
                };

                "<leader>uet" = {
                  action = "<cmd>TabsToggle<CR>";
                  options = {
                    desc = "Toggle tabs/spaces";
                  };
                };
              }
            )
            // {
              "<leader>ueo" = {
                action.__raw = ''
                  function ()
                    -- Neovim restores window-local options separately for every buffer.
                    local saved = "khanelivim_foldcolumn_" .. vim.api.nvim_get_current_buf()
                    if vim.wo.foldcolumn == "0" then
                      vim.opt_local.foldcolumn = vim.w[saved] or "1"
                      vim.w[saved] = nil
                    else
                      vim.w[saved] = vim.wo.foldcolumn
                      vim.opt_local.foldcolumn = "0"
                    end
                    vim.notify(string.format("Fold Column %s", bool2str(vim.wo.foldcolumn ~= "0")), vim.log.levels.INFO)
                  end'';
                options.desc = "Toggle Fold Column";
              };

              "<leader>ueW" = {
                action.__raw = ''
                  function ()
                    if not vim.wo.list then
                      vim.cmd('setlocal listchars=eol:¬,tab:>→,trail:~,extends:>,precedes:<,space:·')
                    end
                    vim.cmd("setlocal list!")
                    vim.notify(string.format("Showing white space characters %s", bool2str(vim.wo.list)), vim.log.levels.INFO)
                  end'';
                options.desc = "Toggle Whitespace Characters";
              };

              # Autoformat toggles (no snacks equivalent, always available)
              "<leader>uef" = {
                action.__raw = ''
                  function ()
                    vim.cmd('FormatToggle!')
                    vim.notify(string.format("Buffer Autoformatting %s", bool2str(not vim.b[0].disable_autoformat)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Buffer Autoformatting toggle";
                };
              };

              "<leader>ueF" = {
                action.__raw = ''
                  function ()
                    vim.cmd('FormatToggle')
                    vim.notify(string.format("Global Autoformatting %s", bool2str(not vim.g.disable_autoformat)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Global Autoformatting toggle";
                };
              };

              "<leader>uec" = {
                action.__raw = ''
                  function ()
                    local is_enabled = not vim.lsp.document_color.is_enabled({ bufnr = 0 })
                    vim.lsp.document_color.enable(is_enabled, { bufnr = 0 })
                    vim.notify(string.format("Document Colors %s", bool2str(is_enabled)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Document Colors toggle";
                };
              };

              "<leader>ueC" = {
                action.__raw = ''
                  function ()
                    local is_enabled = not vim.lsp.codelens.is_enabled({ bufnr = 0 })
                    vim.lsp.codelens.enable(is_enabled, { bufnr = 0 })
                    vim.notify(string.format("Code Lens %s", bool2str(is_enabled)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Code Lens toggle";
                };
              };

              "<leader>uev" = {
                action.__raw = ''
                  function ()
                    local current = vim.diagnostic.config().virtual_lines
                    local is_enabled = current == false or current == nil
                    vim.diagnostic.config({
                      virtual_lines = is_enabled and { current_line = true } or false,
                    })
                    vim.notify(string.format("Diagnostic Virtual Lines %s", bool2str(is_enabled)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Diagnostic Virtual Lines toggle";
                };
              };

              "<leader>ueI" = {
                action.__raw = ''
                  function ()
                    local is_enabled = not (vim.diagnostic.config().update_in_insert == true)
                    vim.diagnostic.config({ update_in_insert = is_enabled })
                    vim.notify(string.format("Diagnostics In Insert %s", bool2str(is_enabled)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Diagnostics In Insert toggle";
                };
              };

              "<leader>ueS" = {
                action.__raw = ''
                  function ()
                    local is_enabled = not vim.lsp.semantic_tokens.is_enabled({ bufnr = 0 })
                    vim.lsp.semantic_tokens.enable(is_enabled, { bufnr = 0 })
                    vim.notify(string.format("Semantic Tokens %s", bool2str(is_enabled)), vim.log.levels.INFO)
                  end'';
                options = {
                  desc = "Semantic Tokens toggle";
                };
              };

              # Base diff keybinds - always available
              "<leader>gdd" = {
                action = "<cmd>diffthis<CR>";
                options = {
                  desc = "Add file to diff";
                };
              };
              "<leader>gdc" = {
                action = "<cmd>diffoff<CR>";
                options = {
                  desc = "Close diff mode";
                };
              };
              "<leader>gdC" = {
                action = "<cmd>diffoff!<CR>";
                options = {
                  desc = "Close diff mode (all windows)";
                };
              };
            }
            // (lib.optionalAttrs (config.khanelivim.git.diffViewer == null) {
              "<leader>gD" = {
                action.__raw = ''
                  function()
                    if vim.wo.diff then
                      vim.cmd('diffoff')
                    else
                      vim.cmd('diffthis')
                    end
                  end
                '';
                options = {
                  desc = "Toggle Diff (Primary)";
                };
              };
            })
            // (lib.optionalAttrs
              (!(config.plugins.snacks.enable && (config.plugins.snacks.settings.bufdelete.enabled or false)))
              {
                "<leader>bC" = {
                  action = "<cmd>%bd<CR>";
                  options = {
                    desc = "Close all buffers";
                  };
                };
              }
            )
          );
      visual =
        lib.mapAttrsToList
          (
            key:
            { action, ... }@attrs:
            {
              mode = "v";
              inherit action key;
              options = attrs.options or { };
            }
          )
          (
            {
              # Better indenting
              "<S-Tab>" = {
                action = "<gv";
                options = {
                  desc = "Unindent line";
                };
              };
              "<" = {
                action = "<gv";
                options = {
                  desc = "Unindent line";
                };
              };
              "<Tab>" = {
                action = ">gv";
                options = {
                  desc = "Indent line";
                };
              };
              "j" = {
                action = "v:count == 0 ? 'gj' : 'j'";
                options = {
                  desc = "Move cursor down";
                  expr = true;
                };
              };
              "k" = {
                action = "v:count == 0 ? 'gk' : 'k'";
                options = {
                  desc = "Move cursor up";
                  expr = true;
                };
              };
              ">" = {
                action = ">gv";
                options = {
                  desc = "Indent line";
                };
              };

              # Move selected line/block in visual mode
              "K" = {
                action = ":move '<-2<CR>gv=gv";
              };
              "J" = {
                action = ":move '>+1<CR>gv=gv";
              };

              "<leader>/" = {
                action = "gc";
                options = {
                  desc = "Toggle comment selection";
                  remap = true;
                };
              };
              "gy" = {
                action = ''"+y'';
                options = {
                  desc = "Copy to system clipboard";
                };
              };
              "<C-s>" = {
                action = "<Esc><Cmd>w<CR>";
                options = {
                  desc = "Save";
                };
              };
            }
            // lib.optionalAttrs (!config.plugins.yanky.enable) {
              "gp" = {
                action = ''"+P'';
                options = {
                  desc = "Paste from system clipboard";
                };
              };
            }
          );
      insert =
        lib.mapAttrsToList
          (
            key:
            { action, ... }@attrs:
            {
              mode = "i";
              inherit action key;
              options = attrs.options or { };
            }
          )
          {
            # Move selected line/block in insert mode
            "<C-k>" = {
              action = "<C-o>gk";
            };
            "<C-h>" = {
              action = "<Left>";
            };
            "<C-l>" = {
              action = "<Right>";
            };
            "<C-j>" = {
              action = "<C-o>gj";
            };
            "<C-s>" = {
              action = "<Esc><Cmd>w<CR>";
              options = {
                desc = "Save";
              };
            };
          };
    in
    lib.nixvim.keymaps.mkKeymaps { options.silent = true; } (normal ++ visual ++ insert);
}
