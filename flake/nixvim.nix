{
  inputs,
  lib,
  self,
  ...
}:
let
  projectLib = inputs.nixpkgs.lib.extend (
    _: _: {
      getFile = relativePath: ../. + "/${relativePath}";
    }
  );
  inputPatches = import ./input-patches.nix { inherit inputs lib; };

  mkNixvimConfig =
    {
      system,
      pkgs ? null,
      profile ? "standard",
    }:
    let
      sharedNixpkgs = import inputs.nixpkgs {
        inherit system;
        overlays = lib.attrValues self.overlays;
        config = {
          allowAliases = false;
          allowUnfree = true;
        };
      };
      nixvimPkgs = if pkgs == null then sharedNixpkgs else pkgs;
      nixvimSource = inputPatches.mkPatchedSource {
        pkgs = nixvimPkgs;
        inputName = "nixvim";
      };
      extendedLib = projectLib.extend (
        import "${nixvimSource}/lib/overlay.internal.nix" { flake = inputs.nixvim; }
      );
      hasNixvimPackages = lib.hasAttr system inputs.nixvim.packages;
    in
    extendedLib.nixvim.evalNixvim {
      inherit system;

      extraSpecialArgs = {
        inherit inputs system self;
      };

      modules = [
        self.nixvimModules.default
        {
          enableMan = lib.mkDefault hasNixvimPackages;
          nixpkgs.pkgs = lib.mkDefault nixvimPkgs;
          nixpkgs.config = lib.mkForce { };
          khanelivim.profile = lib.mkDefault profile;

          # Nixvim's package maps still reference the removed luaPackages alias.
          plugins.lint.autoInstall.overrides.luacheck = lib.mkDefault nixvimPkgs.lua55Packages.luacheck;
          lsp.servers.teal_ls.package = lib.mkDefault nixvimPkgs.lua55Packages.teal-language-server;
        }
      ]
      # FIXME: nixpkgs' optimized `pandoc` lost Lua support on aarch64-darwin
      # after the staging-next 2026-06-27 merge:
      # https://github.com/NixOS/nixpkgs/commit/1e94a0307f544377e2f2332daa7fca2833a1adc3
      # Keep this scoped to Nixvim's man docs and remove it once `pkgs.pandoc`
      # reports `+lua` on Darwin again.
      ++ lib.optional (nixvimPkgs.stdenv.hostPlatform.isDarwin && hasNixvimPackages) {
        flake = lib.mkForce (
          inputs.nixvim
          // {
            packages = inputs.nixvim.packages // {
              ${system} = inputs.nixvim.packages.${system} // {
                man-docs = inputs.nixvim.packages.${system}.man-docs.override {
                  pandoc = nixvimPkgs.haskellPackages.pandoc-cli;
                };
              };
            };
          }
        );
      };
    };
in
{
  imports = [
    inputs.nixvim.flakeModules.default
  ];

  nixvim = {
    packages.enable = false;
    checks.enable = false;
  };

  flake = {
    # Bind repository paths here, not against a consuming flake's getFile.
    nixvimModules.default = import (projectLib.getFile "modules/nixvim") {
      lib = projectLib;
    };
    lib = {
      inherit (projectLib) getFile;
      inherit mkNixvimConfig;
      mkNixvimPackage = args: (mkNixvimConfig args).config.build.package;
      mkNixvimTest = args: (mkNixvimConfig args).config.build.test;
    };
  };

  perSystem =
    { pkgs, system, ... }:
    let
      defaultConfig = mkNixvimConfig { inherit pkgs system; };
    in
    {
      nixvimConfigurations = {
        # Recommended default profile
        khanelivim = defaultConfig;
      };

      checks.khanelivim = defaultConfig.config.build.test;
    };
}
