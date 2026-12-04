_: {
  perSystem =
    {
      pkgs,
      lib,
      profileBuildCommandPython,
      ...
    }:
    {
      apps.check-duplicates = {
        type = "app";
        program = lib.getExe (
          pkgs.writers.writePython3Bin "check-duplicates" { } /* Python */ ''
            import os
            import re
            import shlex
            import subprocess
            import sys
            from pathlib import Path


            def run_command(cmd):
                """Run command and return output"""
                args = shlex.split(cmd) if isinstance(cmd, str) else cmd
                try:
                    result = subprocess.run(
                        args, capture_output=True, text=True, check=True
                    )
                    return result.stdout.strip()
                except subprocess.CalledProcessError as e:
                    print(f"Error running command: {cmd}")
                    print(f"Error: {e.stderr}")
                    sys.exit(1)


            ${profileBuildCommandPython}

            def main():
                # Check for --path flag
                path_only = "--path" in sys.argv
                if path_only:
                    sys.argv.remove("--path")

                profile = sys.argv[1] if len(sys.argv) > 1 else "default"

                if not path_only:
                    print(f"Building nixvim package for profile: {profile}...")

                try:
                    nixvim_path = run_command(build_command_for_profile(profile))
                except SystemExit:
                    if not path_only:
                        print("Build failed.")
                    raise

                if not path_only:
                    print("Extracting pack directory from nvim wrapper...")
                nvim_wrapper = Path(nixvim_path) / "bin" / "nvim"

                if not nvim_wrapper.exists():
                    if not path_only:
                        print(f"Error: nvim wrapper not found at {nvim_wrapper}")
                    sys.exit(1)

                with open(nvim_wrapper, "r") as f:
                    content = f.read()

                match = re.search(r'packpath\^=([^"]*)', content)
                if not match:
                    if not path_only:
                        print("ERROR: Could not find packpath in nvim wrapper")
                    sys.exit(1)

                pack_store_path = match.group(1)
                pack_dir = Path(pack_store_path) / "pack" / "myNeovimPackages"

                if path_only:
                    print(pack_dir)
                    return

                print(f"Pack directory: {pack_dir}")

                start_dir = pack_dir / "start"
                opt_dir = pack_dir / "opt"

                if not start_dir.exists() or not opt_dir.exists():
                    print("Start/Opt directory missing. No duplicates possible.")
                    return

                start_plugins = set(os.listdir(start_dir))
                opt_plugins = set(os.listdir(opt_dir))

                duplicates = start_plugins.intersection(opt_plugins)

                def store_drv_name(path_str):
                    return re.sub(r"^/nix/store/[0-9a-z]+-", "", str(path_str))

                opt_by_store_name = {
                    store_drv_name(os.path.realpath(opt_dir / name)): name
                    for name in opt_plugins
                }

                pack_sources = set()
                combined_pack = start_dir / "vimplugin-plugin-pack"
                if combined_pack.exists():
                    for root, dirs, files in os.walk(combined_pack, followlinks=False):
                        for entry in dirs + files:
                            full = Path(root) / entry
                            if full.is_symlink():
                                target = os.readlink(full)
                                target_match = re.match(r"(/nix/store/[^/]+)", target)
                                if target_match:
                                    pack_sources.add(store_drv_name(target_match.group(1)))

                combined_leaks = sorted(
                    {
                        opt_by_store_name[src_name]
                        for src_name in pack_sources
                        if src_name in opt_by_store_name
                    }
                )

                print("\n" + "=" * 50)
                if duplicates or combined_leaks:
                    if duplicates:
                        print(
                            f"Found {len(duplicates)} duplicate plugins "
                            f"(in both start/ and opt/):"
                        )
                        print("-" * 50)
                        for plugin in sorted(duplicates):
                            print(f"- {plugin}")
                    if combined_leaks:
                        print(
                            f"Found {len(combined_leaks)} plugins leaked into "
                            f"vimplugin-plugin-pack and opt/:"
                        )
                        print("-" * 50)
                        for plugin in combined_leaks:
                            print(f"- {plugin}")
                    print("-" * 50)
                    print("These plugins are likely configured to be lazy-loaded")
                    print("but are being pulled into 'start' by dependencies.")
                    print(f"Location for manual inspection:\n{pack_dir}")
                    print("=" * 50 + "\n")
                    sys.exit(1)
                else:
                    print("No duplicate plugins found!")
                print("-" * 50)
                print(f"Location for manual inspection:\n{pack_dir}")
                print("=" * 50 + "\n")


            if __name__ == "__main__":
                main()
          ''
        );
        meta.description = "Identify plugins that exist in both start and opt directories";
      };
    };
}
