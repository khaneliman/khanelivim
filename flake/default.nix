{
  inputs,
  lib,
  self,
  ...
}:
{
  imports = [
    ./apps
    ./docs.nix
    ./nixvim.nix
    ./overlays.nix
    ./pkgs-by-name.nix
    inputs.flake-parts.flakeModules.partitions
  ];

  partitions = {
    dev = {
      module = ./dev;
      extraInputsFlake = ./dev;
    };
  };

  # Specify which outputs are defined by which partitions
  partitionedAttrs = {
    checks = "dev";
    devShells = "dev";
    formatter = "dev";
  };

  perSystem =
    {
      config,
      system,
      ...
    }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = lib.attrValues self.overlays ++ [
          inputs.rustowl-flake.overlays.default
          inputs.neotest-nix.overlays.default
          # Share nixpkgs here without picking up different packages of the
          # same name (notably neotest-nix) from a caller's package set.
          (_: prev: {
            khanelivimPlugins = {
              inherit (prev) rustowl rustowl-nvim;
              neotest-nix = if inputs.neotest-nix.packages ? ${system} then prev.vimPlugins.neotest-nix else null;
            };
          })
        ];
        config = {
          allowAliases = false;
          allowUnfree = true;
        };
      };

      packages.default = config.nixvimConfigurations.khanelivim.config.build.package;
    };
}
