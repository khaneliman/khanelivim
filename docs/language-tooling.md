# Language Tooling Workflows

Khanelivim splits editing workflows into two namespaces:

- `<leader>l` for generic LSP and diagnostics actions
- `<leader>z` for language-specific tooling in the current buffer

## Generic LSP Workflow

Common actions live under `<leader>l`:

- `<leader>lT` shows `:ToolingInfo` for the current buffer
- `<leader>lI` runs `:checkhealth vim.lsp`
- `<leader>lX` runs `:lsp restart`
- `<leader>l[` / `<leader>l]` jump between diagnostics
- `<leader>lH` opens the diagnostic float
- `<leader>la`, `<leader>lr`, `<leader>ld`, `<leader>li`, `<leader>lt` cover the
  usual code-action, rename, definition, implementation, and type-definition
  flow
- `<leader>lq`, `<leader>le`, `<leader>lE`, `<leader>lW`, and `<leader>lQ`
  surface diagnostics in loclists, quickfix, or workspace requests

On server attachment, `<leader>lr` follows the active `grn` symbol rename
mapping. It does not rename the file (`<leader>lR` where available).

Neovim's built-in motions are still available too, such as `gd`, `grr`, `gri`,
`K`, and `gx`.

## Formatting on save

Use `:ToolingInfo` to see which formatter or language server would run on the
next save, when it would run, and why a configured tool is unavailable.

- `:FormatDisable`, `:FormatEnable` and `:FormatToggle` act globally. Add `!` to
  change only the current buffer. Either disable flag prevents automatic
  formatting. Manual formatting with `<leader>lf` remains available.
- Khanelivim skips automatic formatting in `node_modules` and `.direnv`. The
  same exclusions and disable flags also apply to Neorg's pre-save indentation.
- Conform runs before writing. After a 500 ms timeout, it retries after the
  write and uses that timing for the filetype for the rest of the session.
- In `minimal` and `basic`, Khanelivim trims trailing whitespace and asks
  attached language servers to format before writing. Each server gets 500 ms. A
  late reply cannot change a buffer after the write.

## Language Namespaces

Language-specific actions live under `<leader>z` and are buffer-local.

Examples:

- TypeScript: organize imports, fix all, add missing imports, source definition,
  tsserver logs
- Rust: runnables, debuggables, crate graph, cargo, rust-analyzer logs, macro
  expansion, RustOwl visualization with `<leader>zw`
- Python: virtual environment selection, cached env activation, venv logs,
  nearest/file/last test, DAP-backed test debugging
- .NET: build, run, debug, test runner, watch, diagnostics, outdated packages

This keeps the `<leader>l` group stable across languages while still making
language-specific power features easy to reach.

## Catch2 tests

Neotest recognizes `.cc`, `.cpp` and `.cxx` files under `test/` and `tests/`,
excluding `main` entry points. The adapter also keeps its filename-based
discovery outside those directories. For CMake projects, configure and build the
test target first. The adapter reads the CMake File API codemodel from the build
directory chosen by Neovim Tasks.

## Interactive interpreters

With Iron enabled, `<leader>il` sends the current line and `<leader>iv` sends a
Visual selection. Either can start the interpreter. Use `<leader>ir` to open it
without sending code. Python uses the first `python3` on `PATH` when the
interpreter starts, falling back to the packaged Python.

## Workspace Tool Ownership

Web tooling looks for configuration and local executables up to the nearest Git
root, including worktrees. Changes to a saved `package.json` are picked up on
the next lookup. In Git projects, formatting uses the Prettier CLI rather than
`prettierd`: even a project-local daemon can load a parent project's Prettier
library with configuration lookup disabled.

- Formatting for JS/TS, HTML and CSS:
  - `biome.json` / `biome.jsonc` -> Biome
  - Prettier config / `package.json#prettier` -> Prettier
  - otherwise -> Biome then Prettier for JS/TS, Prettier for HTML, Stylelint for
    CSS
- JSON and JSONC try Prettier first, even when Biome owns diagnostics.
- Diagnostics owner:
  - Biome config -> Biome
  - ESLint config / `package.json#eslintConfig` -> ESLint
  - otherwise -> no explicit JS/TS diagnostics owner

Use `:WebToolingInfo` to inspect the current workspace's detected formatter and
diagnostics owners.

## Inspectors and Toggles

Use these when troubleshooting editor behavior:

- `:ToolingInfo` or `<leader>lT` for current buffer roots, clients, diagnostic
  state, and formatter details
- `:WebToolingInfo` for web-specific tool ownership
- `<leader>ueI` to toggle diagnostics while typing
- `<leader>uev` to toggle diagnostic virtual lines
- `<leader>ueC` to toggle code lens
- `<leader>uec` to toggle document colors
- `<leader>ueS` to toggle semantic tokens
