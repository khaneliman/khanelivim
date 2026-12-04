{
  userCommands = {
    LspLog = {
      command.__raw = ''
        function()
          vim.cmd(string.format("tabnew %s", vim.lsp.log.get_filename()))
        end
      '';
      desc = "Opens the Nvim LSP client log.";
    };

    FormatDisable = {
      bang = true;
      command.__raw = ''
        function(args)
           if args.bang then
            -- FormatDisable! will disable formatting just for this buffer
            vim.b.disable_autoformat = true
          else
            vim.g.disable_autoformat = true
          end
        end
      '';
      desc = "Disable automatic formatting on save";
    };

    FormatEnable = {
      bang = true;
      command.__raw = ''
        function(args)
           if args.bang then
            -- FormatEnable! will enable formatting just for this buffer
            vim.b.disable_autoformat = false
          else
            vim.g.disable_autoformat = false
          end
        end
      '';
      desc = "Enable automatic formatting on save";
    };

    FormatToggle = {
      bang = true;
      command.__raw = ''
        function(args)
          if args.bang then
            -- Toggle formatting for current buffer
            vim.b.disable_autoformat = not vim.b.disable_autoformat
          else
            -- Toggle formatting globally
            vim.g.disable_autoformat = not vim.g.disable_autoformat
          end
        end
      '';
      desc = "Toggle automatic formatting on save";
    };

    TabsEnable = {
      command.__raw = ''
        function()
          vim.bo.expandtab = false
          vim.notify("Tabs enabled (noexpandtab)", vim.log.levels.INFO)
        end
      '';
      desc = "Enable tabs instead of spaces";
    };

    SpacesEnable = {
      command.__raw = ''
        function()
          vim.bo.expandtab = true
          vim.notify("Spaces enabled (expandtab)", vim.log.levels.INFO)
        end
      '';
      desc = "Enable spaces instead of tabs";
    };

    TabsToggle = {
      command.__raw = ''
        function()
          vim.bo.expandtab = not vim.bo.expandtab
          local mode = vim.bo.expandtab and "spaces" or "tabs"
          vim.notify("Switched to " .. mode, vim.log.levels.INFO)
        end
      '';
      desc = "Toggle between tabs and spaces";
    };

    RemoveTrailingNewline = {
      command = ''keepjumps keeppatterns silent! %s/\($\n\s*\)\+\%$//e'';
    };

    # Takes an argument that determines what method to use for buf_request
    PeekDefinition = {
      nargs = 1;
      command.__raw = ''
        function(opts)
          local function preview_location_callback(_, result)
            if result == nil or vim.tbl_isempty(result) then
              vim.notify('No location found to preview')
              return nil
            end
            local location = result.uri and result or result[1]
            if not location then
              vim.notify('Cant peek location')
              return nil
            end
            local buf, _ = vim.lsp.util.preview_location(location)
            if buf then
              local cur_buf = vim.api.nvim_get_current_buf()
              vim.bo[buf].filetype = vim.bo[cur_buf].filetype
            end
          end

          local params = function(client)
            return vim.lsp.util.make_position_params(0, client.offset_encoding)
          end
          return vim.lsp.buf_request(0, opts.fargs[1], params, preview_location_callback)
        end
      '';
    };
  };
}
