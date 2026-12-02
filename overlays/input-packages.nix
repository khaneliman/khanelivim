_: _final: prev: {
  # Dormant until a package needs updates ahead of nixpkgs-unstable. Take
  # `{ flake }:` again and bind these in a `let` to pull from nixpkgs-master:
  # nixpkgs-master-packages = import flake.inputs.nixpkgs-master {
  #   inherit (prev.stdenv) system;
  #   config = {
  #     allowUnfree = true;
  #     allowAliases = false;
  #   };
  # };
  # my-packages = flake.packages.${prev.stdenv.system};
  # masterLuaPackages = nixpkgs-master-packages.luaPackages;
  # masterVimPlugins = nixpkgs-master-packages.vimPlugins;

  vscode-extensions = prev.vscode-extensions // {
    vscjava = prev.vscode-extensions.vscjava // {
      vscode-java-test = prev.vscode-extensions.vscjava.vscode-java-test.overrideAttrs {
        version = "0.46.0";

        src = prev.fetchurl {
          name = "vscode-java-test-0.46.0.vsix";
          url = "https://vscjava.gallery.vsassets.io/_apis/public/gallery/publisher/vscjava/extension/vscode-java-test/0.46.0/assetbyname/Microsoft.VisualStudio.Services.VSIXPackage";
          hash = "sha256-Nxc1yAA78t1r5QZtGHCTGW2NSld9e8Nxwifbn69UKvM=";
        };
      };
    };
  };

  # Dormant until a Lua package needs a targeted override.
  # luaPackages = prev.luaPackages // {
  #   #
  #   # Specific package overlays need to go in here to not get ignored
  #   # Pull faster updates from nixpkgs-master with:
  #   # inherit (masterLuaPackages) some-package;
  #   #
  # };

  vimPlugins = prev.vimPlugins.extend (
    _self: super: {
      #
      # Specific package overlays need to go in here to not get ignored
      # Pull faster updates from nixpkgs-master with:
      # inherit (masterVimPlugins) some-plugin;
      #

      # Skip the redundant busted suite on the vimPlugin wrapper:
      # luajit2.1-rustaceanvim already runs it under nixpkgs' stable
      # neovim-unwrapped, and lsp_spec.lua's 10s rust-analyzer timeout flakes
      # under load while neovimRequireCheckHook still checks nightly neovim.
      rustaceanvim = super.rustaceanvim.overrideAttrs {
        dontBustedCheck = true;
      };

      # inherit (masterVimPlugins) ts-comments-nvim;
      nvim-java = super.nvim-java.overrideAttrs {
        dependencies = [
          super.nui-nvim
          super.nvim-dap
        ];
      };
    }
  );
}
