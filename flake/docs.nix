{ inputs, lib, ... }:
{
  perSystem =
    {
      config,
      pkgs,
      system,
      ...
    }:
    let
      standard = config.nixvimConfigurations.khanelivim;

      repoRoot = toString ../.;
      declarationRef = inputs.self.rev or "main";

      khanelivimOptions = pkgs.nixosOptionsDoc {
        options = lib.filterAttrs (name: _: name == "khanelivim") standard.options;
        warningsAreErrors = false;
        # Declarations are store paths on the machine that evaluated the docs,
        # which are dead links once the site is published. Link GitHub instead.
        transformOptions =
          opt:
          opt
          // {
            declarations = map (
              declaration:
              let
                relativePath = lib.removePrefix "${repoRoot}/" (toString declaration);
              in
              if lib.hasPrefix "${repoRoot}/" (toString declaration) then
                {
                  name = relativePath;
                  url = "https://github.com/khaneliman/khanelivim/blob/${declarationRef}/${relativePath}";
                }
              else
                declaration
            ) opt.declarations;
          };
      };

      profileDescriptions = {
        minimal = "Rescue and smoke-test profile with native UI/LSP and the smallest plugin surface.";
        basic = "Comfortable remote editor with native core, treesitter, picker, statusline, key hints, file, and git basics.";
        standard = "Conservative daily workstation profile with current workflow-rich defaults preserved.";
        full = "Lab profile with every optional and overlapping workflow enabled.";
        debug = "Incident profile with full behavior, performance optimizations disabled, and debug logging enabled.";
      };

      profileConfigs = lib.genAttrs (builtins.attrNames profileDescriptions) (
        profile:
        if profile == "standard" then
          standard
        else
          inputs.self.lib.mkNixvimConfig { inherit pkgs system profile; }
      );

      profileMatrix = lib.mapAttrs (
        profile: evaluated:
        let
          cfg = evaluated.config.khanelivim;
        in
        {
          description = profileDescriptions.${profile};
          treesitterWhitelist = cfg.performance.treesitter.whitelistMode;
          inherit (cfg.performance) optimizeEnable;
          inherit (cfg.performance) optimizer;

          aiPlugins = cfg.ai.plugins;
          dashboard = cfg.dashboard.tool;
          docsViewers = cfg.documentation.viewers;

          debugAdapters = cfg.debugging.adapters;
          debugUi = cfg.debugging.ui;
          inherit (cfg.git) diffViewer;
          gitIntegrations = cfg.git.integrations;

          picker = cfg.picker.tool;
          inherit (cfg.editor) fileManager;
          inherit (cfg.editor) httpClient;
          inherit (cfg.editor) motion;
          inherit (cfg.editor) rename;
          inherit (cfg.editor) search;
          inherit (cfg.editor) textObjects;

          inherit (cfg.text) comments;
          inherit (cfg.text) markdownRendering;
          inherit (cfg.text) patterns;
          inherit (cfg.text) splitJoin;
          inherit (cfg.text) whitespace;

          inherit (cfg.ui) animations;
          inherit (cfg.ui) bufferline;
          inherit (cfg.ui) commandline;
          inherit (cfg.ui) indentGuides;
          inherit (cfg.ui) keybindingHelp;
          inherit (cfg.ui) notifications;
          inherit (cfg.ui) renamePopup;
          inherit (cfg.ui) signatureHelp;
          inherit (cfg.ui) statusColumn;
          inherit (cfg.ui) statusline;
          inherit (cfg.ui) terminal;

          inherit (cfg.utilities) clipboard;
          inherit (cfg.utilities) screenshots;
          inherit (cfg.utilities) sessions;
        }
      ) profileConfigs;

      profileMatrixJson = pkgs.writeText "khanelivim-profile-matrix.json" (
        builtins.toJSON {
          inherit profileDescriptions profileMatrix;
        }
      );

      opener = if pkgs.stdenv.hostPlatform.isDarwin then "open" else "xdg-open";

      docs = pkgs.writeShellScriptBin "khanelivim-docs" ''
        path="${config.packages.docs-html}/index.html"
        if ! ${opener} "$path"; then
          echo "Failed to open docs with ${opener}. Docs are at:"
          echo "$path"
        fi
      '';

      docs-html = pkgs.stdenvNoCC.mkDerivation {
        name = "docs-html";
        src = ../docs;
        nativeBuildInputs = [
          pkgs.mdbook
          pkgs.python3
        ];

        buildPhase = ''
          runHook preBuild

          cp ${profileMatrixJson} profile-matrix.json
          cp ${khanelivimOptions.optionsCommonMark} options.md
          mkdir -p "$TMPDIR/keymaps-home" "$TMPDIR/keymaps-state" "$TMPDIR/keymaps-data" "$TMPDIR/keymaps-cache"
          HOME="$TMPDIR/keymaps-home" \
          XDG_STATE_HOME="$TMPDIR/keymaps-state" \
          XDG_DATA_HOME="$TMPDIR/keymaps-data" \
          XDG_CACHE_HOME="$TMPDIR/keymaps-cache" \
          KEYMAPS_OUTPUT="$TMPDIR/keymaps.json" \
          KEYMAPS_SAMPLE_DIR="$TMPDIR/keymap-samples" \
          ${config.packages.default}/bin/nvim --headless "+lua dofile('scripts/dump-keymaps.lua')" +qall
          # Neovim keymap enumeration and JSON object order vary between runs.
          python3 - "$TMPDIR/keymaps.json" <<'PY'
          import json
          import pathlib
          import sys

          path = pathlib.Path(sys.argv[1])
          payload = json.loads(path.read_text(encoding="utf-8"))
          payload["maps"].sort(key=lambda entry: json.dumps(entry, sort_keys=True))
          path.write_text(json.dumps(payload, sort_keys=True) + "\n", encoding="utf-8")
          PY
          python3 scripts/split-options.py options.md options "<!-- OPTIONS:START -->" "<!-- OPTIONS:END -->"
          python3 scripts/render-profile-matrix.py profile-matrix.json profiles.md
          python3 scripts/render-keymaps.py "$TMPDIR/keymaps.json" keymaps SUMMARY.md "<!-- KEYMAPS:START -->" "<!-- KEYMAPS:END -->"

          mdbook build --dest-dir "$out" .

          mkdir -p "$out/raw"
          cp "$TMPDIR/keymaps.json" "$out/raw/keymaps.json"
          cp options.md "$out/raw/options.md"
          cp profile-matrix.json "$out/raw/profile-matrix.json"
          cp profiles.md "$out/raw/profiles.md"

          if grep -rl 'file:///nix/store/' "$out"; then
            echo "The files above link into the Nix store, which breaks on the published site." >&2
            exit 1
          fi

          runHook postBuild
        '';

        dontInstall = true;
      };
    in
    {
      packages = {
        inherit docs docs-html;
        # A single target lets CI share the evaluated profiles with the docs matrix.
        ci = pkgs.linkFarm "khanelivim-ci" (
          {
            inherit (config.packages) docs docs-html;
            standard = config.packages.default;
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
            minimal = profileConfigs.minimal.config.build.package;
            basic = profileConfigs.basic.config.build.package;
          }
        );
      };

      apps.docs = {
        type = "app";
        program = lib.getExe config.packages.docs;
        meta.description = "Open the generated khanelivim docs in a browser";
      };

      apps.docs-html = config.apps.docs;
    };
}
