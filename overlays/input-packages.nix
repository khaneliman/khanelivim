_: final: prev:
{
  # Remove once nixpkgs-unstable includes https://github.com/NixOS/nixpkgs/pull/607284.
  # The wheel ships cmakelang-0.6.13.dist-info, so pythonMetadataCheckPhase rejects pname "cmake-format".
  cmake-format = prev.cmake-format.overrideAttrs {
    pname = "cmakelang";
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
      rustaceanvim = super.rustaceanvim.overrideAttrs (
        old:
        let
          swapVscodeLldbAdapter = map (
            p:
            if (p.pname or "") == "vscode-lldb-adapter" then
              final.vscode-extensions.vadimcn.vscode-lldb.adapter
            else
              p
          );
        in
        {
          dontBustedCheck = true;
        }
        // prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
          # Remove with the lldb fix below once nixpkgs#567008 reaches nixpkgs-unstable.
          # neovim-nightly-overlay builds neovim-unwrapped.lua.pkgs against un-overlaid
          # nixpkgs, which still pulls broken lldb 23 via rustaceanvim's check inputs.
          luaAttr = old.luaAttr.overrideAttrs (luaOld: {
            nativeCheckInputs = swapVscodeLldbAdapter (luaOld.nativeCheckInputs or [ ]);
          });
          nativeCheckInputs = swapVscodeLldbAdapter (old.nativeCheckInputs or [ ]);
        }
      );

      # nvim-java loads nvim-dap lazily via pcall(require, "dap") on demand.
      nvim-java = super.nvim-java.overrideAttrs {
        dependencies = [
          super.nui-nvim
        ];
      };
    }
  );
}
// prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
  # Remove once nixpkgs-unstable includes https://github.com/NixOS/nixpkgs/pull/567008.
  # LLDB 23 ad-hoc signs the driver on Darwin via `xcrun codesign`, which is
  # unavailable in the sandbox; provide sigtool's `codesign` directly.
  lldb = prev.lldb.overrideAttrs (prevAttrs: {
    nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ [
      prev.darwin.sigtool
    ];
    cmakeFlags = (prevAttrs.cmakeFlags or [ ]) ++ [
      (prev.lib.cmakeFeature "CMAKE_CODESIGN" "codesign")
    ];
  });

  # Remove once nixpkgs-unstable fixes zig_0_16 under Clang 23 on Darwin.
  # Clang 23 treats -Wincompatible-pointer-types as an error in zig2.c bootstrap code.
  zig_0_16 = prev.zig_0_16.overrideAttrs (prevAttrs: {
    env = (prevAttrs.env or { }) // {
      NIX_CFLAGS_COMPILE = toString [
        (prevAttrs.env.NIX_CFLAGS_COMPILE or "")
        "-Wno-error=incompatible-pointer-types"
      ];
    };
  });
}
