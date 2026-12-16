{ lib, ... }:
let
  inherit (builtins) readDir;
  by-name = ./plugins;
in
{
  # Plugin by-name directory imports
  imports =
    (lib.mapAttrsToList (name: _: by-name + "/${name}") (
      lib.filterAttrs (_: type: type == "directory") (readDir by-name)
    ))
    ++ [
      # keep-sorted start
      (lib.getFile "modules/khanelivim")
      (lib.modules.importApply ./lua.nix lib)
      ./autocommands.nix
      ./dependencies.nix
      ./diagnostics.nix
      ./ft.nix
      ./keymappings.nix
      ./lsp.nix
      ./nightly.nix
      ./options.nix
      ./performance.nix
      ./snippets
      ./usercommands.nix
      # keep-sorted end
    ];
}
