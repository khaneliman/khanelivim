let
  # A plain path flake also snapshots private files and disappearing test homes.
  source =
    if builtins.pathExists ./.git then
      fetchGit ./.
    else
      builtins.path {
        path = ./.;
        name = "source";
        filter =
          path: _:
          !(builtins.elem (baseNameOf path) [
            ".ccls-cache"
            ".claude"
            ".direnv"
            ".git"
            ".jj"
            ".okf"
            ".planning"
            ".pre-commit-config.yaml"
            "profiles"
            "result"
          ]);
      };
  # getFlake requires a context-free reference to the filtered source.
  flake = builtins.getFlake (builtins.unsafeDiscardStringContext (toString source));
in
{
  inherit flake;
  package =
    { profile }:
    flake.lib.mkNixvimPackage {
      inherit profile;
      system = builtins.currentSystem;
    };
}
