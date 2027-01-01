{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.plugins.treesitter;
  grammars =
    let
      inherit (config.khanelivim.performance.treesitter) whitelistMode includedGrammars excludedGrammars;
      listed = lib.genAttrs (if whitelistMode then includedGrammars else excludedGrammars) (_: true);
    in
    lib.filter (g: builtins.hasAttr g.pname listed == whitelistMode) cfg.package.allGrammars;

  injectionQueryDir = ./queries/nix/injections;
  injectionQueryFiles =
    path:
    builtins.attrNames (
      lib.filterAttrs (name: type: type == "regular" && lib.hasSuffix ".scm" name) (builtins.readDir path)
    );
  injectionQuery =
    path:
    lib.concatStringsSep "\n\n" (
      map (name: builtins.readFile (path + "/${name}")) (injectionQueryFiles path)
    );
in
{

  # Nix injections
  extraFiles = lib.mkIf cfg.enable {
    "queries/nix/injections.scm".text = injectionQuery injectionQueryDir;
  };

  plugins = {
    treesitter = {
      # nvim-treesitter documentation
      # See: https://github.com/nvim-treesitter/nvim-treesitter
      enable = lib.mkDefault true;

      folding.enable = true;
      highlight.enable = true;
      indent.enable = true;

      grammarPackages = grammars;
      # Override Nixvim's decorator only for the stock selection. Custom
      # grammars may supply their own queries, and mkForce must still win.
      packageDecorator = lib.mkIf (
        cfg.enable
        && cfg.nixGrammars
        && config.performance.combinePlugins.enable
        && cfg.package == pkgs.vimPlugins.nvim-treesitter
        && cfg.grammarPackages == grammars
      ) (lib.mkOverride 90 (import ./bundle-grammars.nix { inherit lib pkgs grammars; }));
      nixvimInjections = lib.mkForce false;
    };
  };

  keymaps = lib.mkIf cfg.enable [
    {
      mode = [
        "n"
        "x"
      ];
      key = "<A-o>";
      action.__raw = ''
        function()
          if vim.treesitter.get_parser(nil, nil, { error = false }) then
            vim.treesitter.select("parent", vim.v.count1)
          else
            vim.lsp.buf.selection_range(vim.v.count1)
          end
        end
      '';
      options.desc = "Expand syntax selection";
    }
    {
      mode = "x";
      key = "<A-i>";
      action.__raw = ''
        function()
          if vim.treesitter.get_parser(nil, nil, { error = false }) then
            vim.treesitter.select("child", vim.v.count1)
          else
            vim.lsp.buf.selection_range(-vim.v.count1)
          end
        end
      '';
      options.desc = "Shrink syntax selection";
    }
  ];
}
