-- luacheck: globals vim

local function run()
	require("lz.n").trigger_load("nvim-lint")
	require("lz.n").trigger_load("conform.nvim")
	local lint = require("lint")
	local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
		.. "/khanelivim-tests/cmake-"
		.. vim.uv.hrtime()
	vim.fn.mkdir(root, "p")
	local path = root .. "/CMakeLists.txt"
	vim.fn.writefile(
		{ "cmake_minimum_required(VERSION 3.10)", "project(sample)", "set(thing 1)", "function(test)", "endfunction()" },
		path
	)
	vim.cmd("noautocmd edit " .. vim.fn.fnameescape(path))
	vim.cmd("noautocmd setlocal filetype=cmake")
	lint.try_lint()
	local ns = lint.get_namespace("cmake_lint")
	assert(
		vim.wait(3000, function()
			return #vim.diagnostic.get(0, { namespace = ns }) > 0
		end),
		"no CMake diagnostics from the packaged linter"
	)
	vim.cmd.bwipeout()
	if vim.fn.has("linux") == 1 then
		assert(not lint.linters_by_ft.swift, "Swift lint is not packaged on Linux")
		assert(vim.fn.executable("swift-format") == 0, "unexpected Swift formatter on Linux")
		local swift = root .. "/Message.swift"
		local lines = { 'let message = """', "first", "", "", "second", '"""' }
		vim.cmd.edit(vim.fn.fnameescape(swift))
		vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
		vim.cmd("silent write")
		assert(vim.deep_equal(vim.fn.readfile(swift), lines), "Swift multiline string changed on save")
		vim.cmd.bwipeout()
	end
	vim.fn.delete(root, "rf")
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
end
io.stdout:write("PASS packaged tools\n")
vim.cmd("qa!")
