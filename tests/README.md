# Runtime regression checks

Run the same checks as Linux CI from the repository root. The runner needs Bash,
GNU `timeout`, Git, Python 3 and Nix with flakes enabled. It builds the selected
profile without creating a result link. To reuse a build, pass the matching
package path as the second argument.

```sh
tests/run.sh minimal
tests/run.sh basic
tests/run.sh standard
# Reuse the standard package built with nix build .#default
tests/run.sh standard ./result
```

Each run uses a temporary home and working directory under `XDG_CACHE_HOME` or
the ignored `.planning/` directory. Each check launches a fresh headless Neovim
with the built configuration, not a separate init file. The close-all and slow
formatter cases deliberately produce unsaved-buffer and timeout messages. A
failed assertion, a hung editor or a clean exit before the test prints its
`PASS` line fails the run. The mapping check also verifies that the package has
the expected profile's tools.

- Every profile exercises actual editing shortcuts, definition previews, save
  controls, saved bytes, diagnostics, symbol rename and GitHub integration
  controls. Recording stubs replace remote commands.
- `basic` and larger profiles also cover web server startup and literal Git
  paths, including files outside the working directory. Profiles with Conform
  check real saves in nested repositories and worktrees.
- `standard`, `full` and `debug` exercise RustOwl attachment, profiler JSON,
  packaged commands without host tools, Catch2 discovery and the first Iron send
  in a Python virtual environment.
- `standard` and `full` also check Faster shortcuts, shared language servers and
  large-file isolation. `debug` disables the optimizer.

The language server fixtures are local Python processes. To run one check
against a particular package, for example:

```sh
"$package/bin/nvim" --headless -i NONE -n -c 'luafile tests/web-tools.lua'
CHECK_SNACKS=1 "$package/bin/nvim" --headless -i NONE -n -c 'luafile tests/native-mappings.lua'
```

Use `CHECK_SNACKS=1` for the native mapping check in `standard`, `full` and
`debug`. To check a custom standard package built with
`khanelivim.integrations.accountBacked.enable = false`, run:

```sh
CHECK_SNACKS=1 CHECK_GITHUB=0 "$package/bin/nvim" --headless -i NONE -n -c 'luafile tests/github.lua'
```

CI also runs the packaged profiler in a private terminal to check the `lazy`
alias for deferred startup.

## Tooling checks

These tests use the Python standard library and the development shell's Nix
parser:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s flake/dev -p 'test_*.py'
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s docs/scripts -p 'test_*.py'
```
