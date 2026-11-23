_: final: prev: {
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

      # rustaceanvim's busted suite runs under nlua → our nightly neovim, and
      # breaks on nightly API changes (219316f: "Invalid 'buf'", E95). Skip it.
      rustaceanvim = final.neovimUtils.buildNeovimPlugin {
        luaAttr = final.neovim-unwrapped.lua.pkgs.rustaceanvim.overrideAttrs { doCheck = false; };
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
