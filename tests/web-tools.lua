-- luacheck: globals vim

local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
	.. "/khanelivim-tests/web-"
	.. vim.uv.hrtime()

local function check_execution(eq, write)
	local repo = root .. "/outside"
	local bin = "/node_modules/.bin/"
	local log = root .. "/calls"
	vim.env.WEB_LOG = log
	vim.env.WEB_SERVER = vim.fn.getcwd() .. "/tests/fixtures/lsp-server.py"
	local function stub(dir, name)
		local path = dir .. bin .. name
		vim.fn.mkdir(vim.fs.dirname(path), "p")
		vim.fn.writefile({
			"#!/bin/sh",
			[[printf '%s\n' "$0" "$PWD" "$*" > "$WEB_LOG"]],
			[[if [ "$1" = lsp-proxy ]; then exec python3 "$WEB_SERVER" 0; fi]],
			"cat",
		}, path)
		assert(vim.fn.setfperm(path, "rwxr-xr-x") == 1)
	end
	-- Exercise automatic Biome startup without starting unrelated servers.
	for _, config in ipairs(vim.lsp.get_configs({ enabled = true })) do
		if config.name ~= "biome" then
			vim.lsp.enable(config.name, false)
		end
	end
	local function edit(dir, filetype, text)
		vim.fn.delete(log)
		local file = dir .. "/src/real." .. (filetype == "javascript" and "js" or filetype)
		write(file, text or (filetype == "javascript" and 'const answer="yes"' or "{}"))
		vim.cmd("noautocmd edit! " .. vim.fn.fnameescape(file))
		if filetype == "javascript" then
			vim.bo.filetype = filetype
		else
			vim.cmd("noautocmd setlocal filetype=" .. filetype)
		end
		return file
	end
	local function server_root(name)
		local root_dir
		vim.lsp.config[name].root_dir(0, function(dir)
			root_dir = dir
		end)
		return root_dir
	end
	local function check_server(dir)
		local client
		assert(
			vim.wait(3000, function()
				client = vim.lsp.get_clients({ bufnr = 0, name = "biome" })[1]
				return client and client.initialized
			end),
			"Biome fixture did not attach"
		)
		eq(client.root_dir, dir, "Biome workspace")
		eq(vim.fn.readfile(log), { dir .. bin .. "biome", dir, "lsp-proxy" }, "Biome server command and cwd")
	end
	local conform
	if vim.fn.exists(":Conform") == 2 then
		require("lz.n").trigger_load("conform.nvim")
		conform = require("conform")
	end
	local function check_formatter(dir, name)
		vim.fn.delete(log)
		vim.cmd("silent write")
		local call = vim.fn.readfile(log)
		eq(call[1], dir .. bin .. name, name .. " executable")
		eq(call[2], dir, name .. " working directory")
		return call[3]
	end
	vim.fn.mkdir(repo .. "/.git", "p")
	write(repo .. "/biome.json", [[{"javascript":{"formatter":{"quoteStyle":"single"}}}]])
	write(repo .. "/package-lock.json", "{}")
	write(repo .. "/package.json", "{}")
	local outside = [[require("node:fs").appendFileSync(process.env.WEB_LOG, "outer project\n")]]
	write(repo .. "/prettier.config.cjs", outside .. "; module.exports = {bracketSpacing:false}")
	write(repo .. "/node_modules/prettier/index.js", outside .. "; throw Error('outer Prettier loaded')")
	write(repo .. "/eslint.config.js", "")
	write(repo .. "/.stylelintrc", "{}")
	local packaged = {}
	for _, name in ipairs({ "biome", "prettier", "prettierd", "stylelint" }) do
		packaged[name] = vim.fn.exepath(name)
		stub(repo, name)
	end

	edit(repo .. "/packages/child", "javascript")
	check_server(repo)
	eq(server_root("eslint"), repo, "inherited ESLint project")
	eq(server_root("stylelint_lsp"), repo, "inherited Stylelint project")
	if conform then
		assert(check_formatter(repo, "biome"):match("^format "))
		for _, ft in ipairs({ "lua", "json", "jsonc" }) do
			edit(repo, ft)
			local web = require("khanelivim.web_tools").describe(0)
			eq(web.detected.biome, repo .. "/biome.json", ft .. " sees project config")
			eq(web.preferred, nil, ft .. " does not use dynamic web formatting")
			local formatter = conform.list_formatters_to_run(0)[1]
			if ft == "lua" then
				eq(web.diagnostics_owner, nil, "Lua has no web diagnostics owner")
				eq(formatter.name, "stylua", "Lua formatter")
			else
				eq(formatter.name, "prettier", ft .. " formatter")
				assert(not check_formatter(repo, "prettier"):find("--config", 1, true))
			end
		end
	end

	-- A shell opened in the outer project can also put its tools on PATH.
	vim.env.PATH = repo .. bin .. ":" .. vim.env.PATH
	for _, kind in ipairs({ "worktree", "nested" }) do
		local child = repo .. "/" .. kind
		if kind == "worktree" then
			write(child .. "/.git", "gitdir: elsewhere")
		else
			vim.fn.mkdir(child .. "/.git", "p")
		end
		local file = edit(child, "javascript")
		for _, server in ipairs({ "biome", "eslint", "stylelint_lsp" }) do
			eq(server_root(server), nil, kind .. " blocks outer " .. server)
		end
		if conform then
			for name, executable in pairs(packaged) do
				local info = conform.get_formatter_info(name, 0)
				eq(vim.fn.exepath(info.command), executable, kind .. " packaged " .. name)
				eq(info.cwd, child, kind .. " isolated " .. name .. " cwd")
				assert(info.available)
			end
			vim.cmd("silent write")
			eq(vim.fn.filereadable(log), 0, kind .. " ignores outer executable")
			eq(vim.fn.readfile(file), { 'const answer = "yes";' }, kind .. " ignores outer config")
			eq(#vim.lsp.get_clients({ bufnr = 0, name = "biome" }), 0, "no outer Biome client")
			-- A local daemon is not enough: it still loads the outer library.
			stub(child, "prettierd")
			local json = edit(child, "json", '{"a":1}')
			vim.cmd("silent write")
			eq(vim.fn.filereadable(log), 0, kind .. " ignores outer Prettier module and config")
			eq(vim.fn.readfile(json), { '{ "a": 1 }' }, kind .. " uses packaged Prettier")
			for ft, name in pairs({ html = "prettier", css = "stylelint" }) do
				stub(child, name)
				edit(child, ft)
				local args = check_formatter(child, name)
				assert(args:find("--config", 1, true), args)
			end
		end
		write(child .. "/biome.jsonc", "{}")
		stub(child, "biome")
		edit(child, "javascript")
		check_server(child)
		if conform then
			assert(check_formatter(child, "biome"):match("^format "))
		end
	end
end

local function run()
	vim.fn.mkdir(root, "p")
	local count = 0
	local function eq(actual, expected, label)
		assert(vim.deep_equal(actual, expected), label .. ": " .. vim.inspect(actual))
		count = count + 1
	end
	local function write(path, text)
		vim.fn.mkdir(vim.fs.dirname(path), "p")
		vim.fn.writefile({ text }, path)
	end
	local m = require("khanelivim.web_tools")
	local function buffer(name)
		local b = vim.api.nvim_create_buf(true, false)
		if name then
			write(name, "const x = 1")
			vim.api.nvim_buf_set_name(b, name)
		end
		return b
	end
	vim.fn.mkdir(root .. "/.git", "p")
	local b = buffer(root .. "/sibling/index.js")
	local manifest = root .. "/sibling/package.json"
	local settings = '{"eslintConfig":{},"prettier":{}}'
	write(manifest, "{}")
	eq(m.detect(b), {}, "empty package")
	write(manifest, settings)
	eq(m.detect(b), { eslint = manifest, prettier = manifest }, "added package settings")
	write(manifest, "{}")
	eq(m.detect(b), {}, "removed package settings")
	write(manifest, settings)
	local nested = buffer(root .. "/sibling/src/deep/index.js")
	eq(m.detect(nested).eslint, root .. "/sibling/package.json", "ancestor config")
	write(root .. "/sibling/src/package.json", settings)
	eq(m.detect(nested).eslint, root .. "/sibling/src/package.json", "nearest ancestor package")
	write(root .. "/sibling/src/deep/.eslintrc.json", "{}")
	write(root .. "/sibling/src/deep/.prettierrc", "{}")
	eq(m.detect(nested).eslint, root .. "/sibling/src/deep/.eslintrc.json", "explicit eslint precedence")
	eq(m.detect(nested).prettier, root .. "/sibling/src/deep/.prettierrc", "explicit prettier precedence")
	eq(m.preferred_formatters(nested, "javascript").owner, "prettier", "prettier owner")
	write(root .. "/sibling/src/deep/biome.jsonc", "{}")
	eq(m.preferred_formatters(nested, "javascript").owner, "biome", "biome formatter precedence")
	eq(m.preferred_diagnostics_owner(nested), "biome", "biome diagnostics precedence")
	eq(m.describe(nested).detected, {
		biome = root .. "/sibling/src/deep/biome.jsonc",
		eslint = root .. "/sibling/src/deep/.eslintrc.json",
		prettier = root .. "/sibling/src/deep/.prettierrc",
	}, "inspection retains configs shadowed by Biome")
	vim.fn.delete(root .. "/sibling/src/deep/biome.jsonc")
	eq(m.preferred_diagnostics_owner(nested), "eslint", "removed Biome restores ESLint")
	eq(m.preferred_formatters(nested, "javascript").formatters[1], "prettier", "removed Biome restores Prettier")
	local malformed = buffer(root .. "/sibling/broken/index.js")
	write(root .. "/sibling/broken/package.json", "{broken")
	eq(m.detect(malformed).eslint, root .. "/sibling/package.json", "malformed JSON falls back to ancestor")
	write(root .. "/sibling/broken/package.json", settings)
	eq(m.detect(malformed).eslint, root .. "/sibling/broken/package.json", "repaired package")
	local repo = root .. "/repo"
	local child = repo .. "/packages/app"
	local app = buffer(child .. "/src/index.js")
	vim.fn.mkdir(repo .. "/.git", "p")
	write(repo .. "/biome.json", "{}")
	write(repo .. "/package.json", settings)
	write(child .. "/.prettierrc", "{}")
	eq(m.preferred_formatters(app, "javascript").owner, "biome", "monorepo Biome precedence")
	eq(m.detect(app).eslint, repo .. "/package.json", "inherit root package settings")
	write(child .. "/.git", "gitdir: elsewhere")
	eq(m.detect(app), { prettier = child .. "/.prettierrc" }, "git file isolates worktree")
	write(repo .. "/eslint.config.js", "")
	write(repo .. "/packages/package.json", settings)
	local sibling = buffer(repo .. "/packages/lib/index.js")
	eq(m.detect(sibling).eslint, repo .. "/eslint.config.js", "explicit config beats nearer package")
	eq(m.detect(sibling).prettier, repo .. "/packages/package.json", "nearest package for other tool")
	local subrepo = buffer(repo .. "/nested/src/index.js")
	vim.fn.mkdir(repo .. "/nested/.git", "p")
	eq(m.detect(subrepo), {}, "git directory isolates nested repo")
	local empty = buffer(root .. "/empty/index.js")
	eq(m.detect(empty), {}, "no configs")
	eq(m.preferred_diagnostics_owner(empty), nil, "no diagnostics owner without configs")
	eq(m.preferred_formatters(empty, "javascript").owner, "fallback", "JS fallback")
	eq(m.preferred_formatters(empty, "css").owner, "stylelint", "CSS fallback")
	local unnamed = buffer()
	eq(m.detect(unnamed), {}, "unnamed buffer")
	vim.api.nvim_set_current_buf(unnamed)
	eq(m.detect(0), {}, "current unnamed buffer")
	local invalid = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_delete(invalid, { force = true })
	local ok = pcall(m.detect, invalid)
	eq(ok, false, "deleted buffer rejected by Neovim API (not silently accepted)")
	check_execution(eq, write)
	io.stdout:write("PASS web: " .. count .. " assertions", "\n")
end
local ok, err = xpcall(run, debug.traceback)
for _, client in ipairs(vim.lsp.get_clients({ name = "biome" })) do
	client:stop(true)
end
vim.fn.delete(root, "rf")
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
else
	vim.cmd("qa!")
end
