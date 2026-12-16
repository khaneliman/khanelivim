_: {
  imports = [
    ./update.nix
    ./grammar-sizes.nix
    ./check-duplicates.nix
    ./pack-dir.nix
    ./profile.nix
  ];

  perSystem = _: {
    _module.args.profileBuildCommandPython = /* Python */ ''
      def build_command_for_profile(profile):
          """Build command for a profile without requiring .#profile attrs"""
          command = ["nix", "build", "--no-link", "--print-out-paths"]
          if profile == "default":
              return command + [".#default"]
          return command + [
              "--file", "local.nix", "package", "--argstr", "profile", profile
          ]
    '';
  };
}
