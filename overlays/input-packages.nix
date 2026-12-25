_: _final: prev: {
  # Remove once nixpkgs-unstable includes https://github.com/NixOS/nixpkgs/pull/607284.
  # The wheel ships cmakelang-0.6.13.dist-info, so pythonMetadataCheckPhase rejects pname "cmake-format".
  cmake-format = prev.cmake-format.overrideAttrs {
    pname = "cmakelang";
  };

  # Remove once nixpkgs-unstable includes https://github.com/NixOS/nixpkgs/pull/606829.
  # nixd 2.9.4 fails against LLVM 23's ParseCommandLineOptions signature.
  nixd = prev.nixd.override {
    llvmPackages = prev.llvmPackages_21;
  };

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
  # };

  vimPlugins = prev.vimPlugins.extend (
    _self: super: {

      # Skip the redundant busted suite on the vimPlugin wrapper:
      # luajit2.1-rustaceanvim already runs it under nixpkgs' stable
      # neovim-unwrapped, and lsp_spec.lua's 10s rust-analyzer timeout flakes
      # under load while neovimRequireCheckHook still checks nightly neovim.
      rustaceanvim = super.rustaceanvim.overrideAttrs {
        dontBustedCheck = true;
      };

      # nvim-java loads nvim-dap lazily via pcall(require, "dap") on demand.
      nvim-java = super.nvim-java.overrideAttrs {
        dependencies = [
          super.nui-nvim
        ];
      };
    }
  );
}
