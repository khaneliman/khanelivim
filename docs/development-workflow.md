# Development Workflow

This page is for working on the Khanelivim repo itself, not for consuming the
built package.

## Development Shell

Enter the dev shell before doing repo work:

```bash
nix develop
```

That gives you the formatting, linting, and helper tools used by the repo.

## Core Commands

```bash
# Update flake inputs
nix flake update

# Validate the flake
nix flake check

# Format and lint Nix code
nix fmt
deadnix -e
statix fix .

# Build the default package
nix build

# Run the default package
nix run
```

## Adding A Plugin

Use the plugin generator from the dev shell:

```bash
new-plugin <plugin-name> <template-type>
```

Template choices:

- `nixvim` for standard plugins that map cleanly to upstream Nixvim options
- `custom` for plugins that need custom Lua or more complex setup
- `custom-lazy` for plugins that should be lazy-loaded and need custom setup

Generated plugins default to on in `standard`, `full` and `debug`, and off in
`minimal` and `basic`. Decide which profiles need the plugin before enabling it
more widely. Set `plugins.<plugin-name>.enable = true;` to opt in, or `false` to
opt out.

After generating the module:

1. configure the plugin in its module
2. prefer `khanelivim.*` option wiring when exposing user-facing behavior
3. add the new module to Git so Nix includes it in the build
4. test the result in an enabled profile and a lean profile

## Editing Existing Behavior

When changing the repo itself:

- keep edits modular
- prefer semantic `khanelivim.*` options over one-off plugin hacks
- use `lib.getFile` with a repository-root path for shared files instead of
  walking up from a plugin directory; register shared Lua in
  `modules/nixvim/lua.nix`
- use the generated init as the runtime source of truth when debugging behavior

If you are debugging Neovim runtime behavior, inspect `nixvim-print-init` output
rather than assuming a local ad-hoc config matches the built package. Check
empty collections in particular. Nixvim omits `[ ]` in plugin settings, which
can leave a plugin's defaults active. For example, Faster needs
`fastmacro.features_disabled.__empty = null;` to emit an explicit Lua `{}`.

## Docs

The docs are generated from the evaluated flake outputs:

```bash
nix build .#docs-html
nix run .#docs
```

Use the generated docs for:

- `khanelivim.*` options
- evaluated profile differences
- usage workflows and customization guidance

## Performance

When adding or changing plugins, measure startup impact:

```bash
nix run .#profile -- -i --iterations 1
nix run .#profile -- -i --baseline --event deferred
nix run .#profile -- -i --compare --event deferred
```

With `-i`, timing starts at the early configuration hook, before Snacks starts
tracing. It stops after the `UIEnter` handlers (default) or, with
`--event deferred`, after `DeferredUIEnter` loads deferred plugins. This
excludes process launch and report generation. In JSON, `event` is the requested
event and `endpoint` names the actual stop point. `lazy` is an alias for
`deferred` and shares its baseline.

Without `-i`, Neovim runs headless. The default measures through `VimEnter` and
uses a separate baseline. Deferred traces fall back to a three-second timer, not
UI startup, so deferred baselines and comparisons require `-i`.

Baselines are separate for each preset or explicit `--package` reference. Use
the same reference to compare rebuilds. Recreate older baselines that lack an
`endpoint` before comparing.

The `minimal` profile has no profiler exporter. Use `--profile basic` or a
larger profile, or override the preset with `--package` pointing to a build with
the exporter. After a 20-second timeout, the runner gives Neovim two seconds to
exit before forcing it to stop and restoring the terminal. Check for startup
errors and confirm that `:ProfilerExportJson` exists in that build.

The current target is to keep deferred startup under roughly `800ms`, and new
plugins that add meaningful startup cost should usually be lazy-loaded.

## Contribution Notes

For repository conventions, read:

- `CONTRIBUTING.md` for style, workflow, and commit guidance
- `AGENTS.md` for repo-specific development rules used during automated edits
