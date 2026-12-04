{
  config,
  ...
}:
{
  plugins = {
    rzls = {
      # rzls.nvim documentation
      # See: https://github.com/tris203/rzls.nvim
      enable = config.khanelivim.lsp.csharp == "roslyn";
      packageDecorator =
        pkg:
        pkg.overrideAttrs (old: {
          dependencies = builtins.filter (d: (d.pname or "") != "roslyn.nvim") (old.dependencies or [ ]);
          doCheck = false;
        });
      enableRazorFiletypeAssociation = true;

      lazyLoad.settings.ft = [
        "cs"
        "razor"
      ];
    };
  };
}
