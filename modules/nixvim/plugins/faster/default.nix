{
  config,
  lib,
  ...
}:
let
  fileRule = name: {
    stop.__raw = ''function() require("khanelivim.faster").stop_rule("${name}") end'';
    features_disabled = [ "file_limits" ];
  };
in
{
  imports = [
    ./features.nix
    ./keymaps.nix
  ];

  extraFiles."lua/khanelivim/faster.lua" = lib.mkIf config.plugins.faster.enable {
    source = ../../lua/khanelivim/faster.lua;
  };

  plugins = {
    faster = {
      # faster.nvim documentation
      # See: https://github.com/pteroctopus/faster.nvim
      enable = lib.elem "faster" config.khanelivim.performance.optimizer;

      lazyLoad.settings = {
        event = [
          "DeferredUIEnter"
        ];
      };

      settings = {
        # Both rules own the same buffer-local restrictions, not the global UI.
        features.file_limits = {
          on = true;
          disable.__raw = ''require("khanelivim.faster").limit_buffer'';
        };

        behaviours = {
          bigfile = fileRule "bigfile" // {
            on = true;
            filesize = 2;
            pattern = "*";
            extra_patterns = [
              # More aggressive for log files
              {
                filesize = 1;
                pattern = "*.log";
              }
              # Even more aggressive for large data files
              {
                filesize = 0.5;
                pattern = "*.{csv,json,xml}";
              }
              # Markdown files can get large with embedded content
              {
                filesize = 1.5;
                pattern = "*.md";
              }
            ];
          };

          longline = fileRule "longline";
          # Fastmacro already suppresses redraw and autocmds. Its cleanup
          # unconditionally enables any listed UI, including a hidden status line.
          fastmacro.features_disabled.__empty = null;
        };
      };
    };
  };
}
