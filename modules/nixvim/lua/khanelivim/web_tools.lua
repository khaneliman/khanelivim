-- luacheck: globals vim

local M = {}

local biome_config_files = {
	"biome.json",
	"biome.jsonc",
	".biome.json",
	".biome.jsonc",
}

local eslint_config_files = {
	".eslintrc",
	".eslintrc.js",
	".eslintrc.cjs",
	".eslintrc.yaml",
	".eslintrc.yml",
	".eslintrc.json",
	"eslint.config.js",
	"eslint.config.mjs",
	"eslint.config.cjs",
	"eslint.config.ts",
	"eslint.config.mts",
	"eslint.config.cts",
}

local prettier_config_files = {
	".prettierrc",
	".prettierrc.json",
	".prettierrc.yml",
	".prettierrc.yaml",
	".prettierrc.json5",
	".prettierrc.js",
	".prettierrc.cjs",
	".prettierrc.mjs",
	".prettierrc.ts",
	".prettierrc.cts",
	".prettierrc.mts",
	".prettierrc.toml",
	"prettier.config.js",
	"prettier.config.cjs",
	"prettier.config.mjs",
	"prettier.config.ts",
	"prettier.config.cts",
	"prettier.config.mts",
}

local stylelint_config_files = {
	"stylelint.config.js",
	"stylelint.config.ts",
	"stylelint.config.cjs",
	"stylelint.config.mjs",
}
for _, suffix in ipairs({ "", ".json", ".yaml", ".yml", ".js", ".ts", ".cjs", ".mjs" }) do
	table.insert(stylelint_config_files, ".stylelintrc" .. suffix)
	table.insert(stylelint_config_files, ".config/stylelintrc" .. suffix)
end

local config_files = {
	biome = biome_config_files,
	eslint = eslint_config_files,
	prettier = prettier_config_files,
	stylelint = stylelint_config_files,
}
local package_keys = { eslint = "eslintConfig", prettier = "prettier", stylelint = "stylelint" }
local lockfiles = { "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock", "deno.lock" }

local js_like = {
	javascript = true,
	javascriptreact = true,
	typescript = true,
	typescriptreact = true,
}

local html_like = {
	html = true,
}

local css_like = {
	css = true,
	scss = true,
	sass = true,
}

local function project_dirs(dir)
	local dirs = {}
	while dir do
		table.insert(dirs, dir)
		if vim.uv.fs_stat(vim.fs.joinpath(dir, ".git")) then
			return dirs, dir
		end
		local parent = vim.fs.dirname(dir)
		if parent == dir then
			break
		end
		dir = parent
	end
	return dirs
end

local function buffer_project(bufnr)
	local path = vim.api.nvim_buf_get_name(bufnr)
	return project_dirs(path ~= "" and vim.fs.dirname(path) or nil)
end

local function read_json(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end

	local ok, decoded = pcall(vim.json.decode, f:read("*a"))
	f:close()
	return ok and type(decoded) == "table" and decoded or nil
end

local function find_file(dirs, names)
	for _, dir in ipairs(dirs) do
		local prefix = dir:sub(-1) == "/" and dir or dir .. "/"
		for _, name in ipairs(names) do
			local path = prefix .. name
			local stat = vim.uv.fs_stat(path)
			if stat and stat.type == "file" then
				return path
			end
		end
	end
end

local function find_config(dirs, tool)
	-- Explicit configs anywhere in the repo outrank even a closer package.json.
	local config = find_file(dirs, config_files[tool])
	local key = package_keys[tool]
	if config or not key then
		return config
	end
	for _, dir in ipairs(dirs) do
		local manifest = vim.fs.joinpath(dir, "package.json")
		local decoded = read_json(manifest)
		if decoded and decoded[key] ~= nil then
			return manifest
		end
	end
end

local function detect(dirs, fallback)
	local detected = { biome = find_config(dirs, "biome") }
	-- Only tooling inspection needs every config. Biome wins both decisions.
	if not fallback then
		detected.eslint = find_config(dirs, "eslint")
		detected.prettier = find_config(dirs, "prettier")
	elseif not detected.biome then
		detected[fallback] = find_config(dirs, fallback)
	end
	return detected
end

function M.detect(bufnr)
	local dirs = buffer_project(bufnr)
	return detect(dirs)
end

local function command(dirs, fallback)
	local name = vim.fs.basename(fallback)
	for _, dir in ipairs(dirs) do
		local path = vim.fs.joinpath(dir, "node_modules/.bin", name)
		if vim.fn.executable(path) == 1 then
			return path
		end
	end
	return fallback
end

local function prettier(git)
	-- Even a local Prettierd resolves libraries and config above the input
	-- file before it checks --no-config. The CLI respects an explicit config.
	return git and "prettier" or "prettierd"
end

function M.prettier(bufnr)
	local _, git = buffer_project(bufnr)
	return prettier(git)
end

function M.server_root(tool)
	return function(bufnr, on_dir)
		local dirs, git = buffer_project(bufnr)
		local config = find_config(dirs, tool)
		if not config or (tool ~= "biome" and find_file(dirs, { "deno.json", "deno.jsonc", "deno.lock" })) then
			return
		end
		-- Share a server across packages only when the lockfile belongs to this repo.
		local lock = find_file(dirs, lockfiles)
		on_dir(lock and vim.fs.dirname(lock) or (tool ~= "biome" and git) or vim.fs.dirname(config))
	end
end

function M.server_cmd(fallback, arg)
	return function(dispatchers, config)
		local root = config.root_dir
		local executable = command(project_dirs(root), fallback)
		return vim.lsp.rpc.start({ executable, arg }, dispatchers, {
			cwd = root,
			env = config.cmd_env,
			detached = config.detached,
		})
	end
end

function M.formatter(fallback, empty_config)
	local name = vim.fs.basename(fallback)
	return function(bufnr)
		local dirs, git = buffer_project(bufnr)
		local config = find_config(dirs, name == "prettierd" and "prettier" or name)
		local marker = (name == "stylelint" and find_file(dirs, { "package.json" })) or config
		local opts = {
			command = command(dirs, fallback),
			cwd = function(_, ctx)
				return marker and vim.fs.dirname(marker) or git or ctx.dirname
			end,
		}
		-- The tools also search above cwd on their own. Fence off that search
		-- when the buffer has no configuration inside the repository.
		if not config and name == "biome" then
			-- Conform omits its indent flags whenever cwd is set.
			opts.append_args = function(_, ctx)
				return {
					"--config-path",
					empty_config,
					"--indent-style",
					vim.bo[ctx.buf].expandtab and "space" or "tab",
					"--indent-width",
					ctx.shiftwidth,
				}
			end
		elseif name == "prettier" then
			opts.append_args = { "--ignore-path", ".prettierignore" }
			if not config and git then
				-- An explicit config keeps the project's .editorconfig in effect.
				vim.list_extend(opts.append_args, { "--config", empty_config })
			end
		elseif not config and git then
			opts.append_args = name == "prettierd" and { "--no-config" } or { "--config", empty_config }
		end
		return opts
	end
end

local function preferred_formatters(git, detected, filetype)
	if detected.biome then
		return {
			formatters = { "biome", stop_after_first = true },
			owner = "biome",
			config = detected.biome,
		}
	end

	if detected.prettier then
		return {
			formatters = { prettier(git), stop_after_first = true },
			owner = "prettier",
			config = detected.prettier,
		}
	end

	if js_like[filetype] then
		return {
			formatters = { "biome", prettier(git), stop_after_first = true },
			owner = "fallback",
			config = nil,
		}
	end

	if html_like[filetype] then
		return {
			formatters = { prettier(git) },
			owner = "fallback",
		}
	end

	if css_like[filetype] then
		return {
			formatters = { "stylelint" },
			owner = "stylelint",
			config = nil,
		}
	end

	return nil
end

function M.is_web_filetype(filetype)
	return js_like[filetype] or html_like[filetype] or css_like[filetype] or false
end

function M.is_web_or_json(filetype)
	return M.is_web_filetype(filetype) or filetype == "json" or filetype == "jsonc"
end

function M.preferred_formatters(bufnr, filetype)
	if not M.is_web_filetype(filetype) then
		return nil
	end
	local dirs, git = buffer_project(bufnr)
	return preferred_formatters(git, detect(dirs, "prettier"), filetype)
end

local function diagnostics_owner(detected)
	if detected.biome then
		return "biome"
	end

	if detected.eslint then
		return "eslint"
	end

	return nil
end

function M.preferred_diagnostics_owner(bufnr)
	local dirs = buffer_project(bufnr)
	return diagnostics_owner(detect(dirs, "eslint"))
end

function M.describe(bufnr)
	bufnr = bufnr == 0 and vim.api.nvim_get_current_buf() or bufnr
	local filetype = vim.bo[bufnr].filetype
	local dirs, git = buffer_project(bufnr)
	local detected = detect(dirs)

	return {
		diagnostics_owner = M.is_web_or_json(filetype) and diagnostics_owner(detected) or nil,
		filetype = filetype,
		detected = detected,
		preferred = M.is_web_filetype(filetype) and preferred_formatters(git, detected, filetype) or nil,
	}
end

return M
