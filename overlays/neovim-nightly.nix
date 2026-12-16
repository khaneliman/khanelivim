{ flake }:
_final: prev:
let
  nightly = flake.inputs.neovim-nightly-overlay.packages.${prev.stdenv.hostPlatform.system}.default;
  cmake = builtins.readFile "${nightly.src}/CMakeLists.txt";
  component = name: builtins.head (builtins.match ".*set\\(NVIM_VERSION_${name} ([0-9]+)\\).*" cmake);
in
{
  # The nightly derivation uses the Git revision as its package version.
  neovim-unwrapped = nightly // {
    nvimVersion = "${component "MAJOR"}.${component "MINOR"}";
  };
}
