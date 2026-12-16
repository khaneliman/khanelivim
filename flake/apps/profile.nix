{ self, ... }:
{
  perSystem =
    {
      pkgs,
      lib,
      ...
    }:
    {
      apps.profile =
        let
          profilerScript = builtins.readFile (self.lib.getFile "flake/apps/scripts/profile_nvim.py");
          profiler = pkgs.writers.writePython3Bin "profile-nvim" {
            flakeIgnore = [ "E501" ];
            libraries = [ pkgs.python3Packages.rich ];
          } profilerScript;
        in
        {
          type = "app";
          program = lib.getExe' profiler "profile-nvim";
          meta.description = "Profile khanelivim startup performance";
        };
    };
}
