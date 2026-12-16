# Customizing Khanelivim

Khanelivim is meant to be customized in layers, from the highest-level option
surface down to raw plugin or Lua overrides when needed.

## Preferred Order

Use the narrowest layer that solves the problem cleanly:

1. `khanelivim.*` options
2. `plugins.*` overrides
3. `extraConfigLua`

This keeps customizations easier to reason about and less likely to break when
internal plugin wiring changes.

## 1. Use `khanelivim.*` First

The curated `khanelivim.*` options are the intended public surface for choosing
major workflows, UI components, and language tooling.

Examples:

```nix
{
  khanelivim.editor.fileManager = "yazi";
  khanelivim.ui.keybindingHelp = "which-key";
  khanelivim.lsp.java = "nvim-java";
}
```

Use the generated `Options Reference` when looking for the supported knobs.

Cross-cutting policy toggles also live here. For example, you can disable all
account-backed integrations, or only selected categories:

```nix
{
  khanelivim.integrations.accountBacked = {
    enable = true;
    ai.enable = false;
    timeTracking.enable = false;
  };
}
```

The example disables account-backed AI and time tracking but leaves Git
integrations unchanged. Set
`khanelivim.integrations.accountBacked.enable = false;` to also remove Guh
(`guh`), Octo (`octo`) and Snacks GitHub (`snacks-gh`) from
`khanelivim.git.integrations`, even when explicitly selected. This also disables
GitHub and GitLab completion requests, the `gh://` handler and the GitHub panels
on the Snacks dashboard. Local commit completion, Git tools and the URL opener
(`snacks-gitbrowse`) remain available. When enabled, dashboard notifications use
the packaged GitHub CLI without extensions.

In `standard` and `full`, Faster limits work in large files and files with long
lines without changing the rest of the editor. `Space uxa` pauses active
features until you press it again or leave the buffer or window. It leaves the
filetype alone so restoring it cannot restart a language server you disabled.
Use `Space uxl` to detach and reattach clients in one buffer, or `Space uxv` to
toggle its filetype. While Faster has cleared the filetype, saves skip automatic
formatting rather than falling back to generic whitespace cleanup. `Space uxy`
changes display options, not undo history or swap files. Set
`khanelivim.performance.optimizer = null;` or use an empty list to disable both
large-file plugins.

## 2. Override `plugins.*` When The Public Surface Is Too Coarse

Drop to plugin-specific settings when the feature already exists in the plugin,
but Khanelivim does not expose a dedicated `khanelivim.*` option for it.

Examples:

```nix
{
  plugins.lualine.settings.options.theme = "gruvbox";
  plugins.blink-cmp.settings.completion.documentation.auto_show_delay_ms = 100;
}
```

This is still a Nix-level override, so it is usually safer than patching things
with raw Lua.

## 3. Use `extraConfigLua` For Truly Local Behavior

Use `extraConfigLua` when you need editor behavior that is:

- specific to your own setup
- too small to justify a dedicated option
- not cleanly expressed through existing module settings

Example:

```nix
{
  extraConfigLua = ''
    vim.opt.relativenumber = false
  '';
}
```

Prefer small, targeted Lua additions over large private rewrites of the config.

## Extend Instead Of Forking

The normal customization model is to evaluate a base config, then extend it with
your own module overrides.

```nix
let
  customConfig = (khanelivim.lib.mkNixvimConfig {
    system = pkgs.system;
    profile = "minimal";
  }).extendModules {
    modules = [
      {
        khanelivim.editor.fileManager = "yazi";
        khanelivim.ui.keybindingHelp = "which-key";
        extraConfigLua = ''
          vim.opt.relativenumber = false
        '';
      }
    ];
  };
in
  customConfig.config.build.package
```

This lets you keep the upstream module graph and only replace the parts you
actually care about.

## What To Avoid

- Editing `modules/nixvim/plugins/*` just to customize your own local install
- Copying large chunks of generated or internal config into `extraConfigLua`
- Treating internal module layout as a stable public API

If the change is broadly useful, it should usually become a new `khanelivim.*`
option rather than a permanent private patch.
