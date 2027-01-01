-- luacheck: globals vim

local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
	.. "/khanelivim-tests/developer-"
	.. vim.uv.hrtime()

local function get_adapter(name)
	local adapter = vim.iter(require("neotest.config").adapters):find(function(candidate)
		return candidate.name == name
	end)
	return assert(adapter, "missing " .. name)
end

local function check_discovery()
	vim.fn.mkdir(root, "p")
	vim.fn.writefile({ '{"devDependencies":{"jest":"1","vitest":"1"}}' }, root .. "/package.json")
	local files = require("neotest.lib").files
	local read, match = files.read, vim.filetype.match
	local readme, lookups = root .. "/README.md", 0
	vim.filetype.match = function(opts)
		if opts.filename == readme then
			lookups = lookups + 1
		end
		return match(opts)
	end
	for _, name in ipairs({ "neotest-jest", "neotest-vitest" }) do
		local adapter = get_adapter(name)
		local read_manifest = false
		files.read = function(path)
			read_manifest = true
			return table.concat(vim.fn.readfile(path), "\n")
		end
		assert(not adapter.is_test_file(readme), name)
		assert(not read_manifest, name .. " read package.json for Markdown")
		assert(adapter.is_test_file(root .. "/widget.test.ts"), name)
	end
	files.read = read
	assert(lookups == 1, "adapters repeated filetype detection")
	vim.schedule(function()
		get_adapter("neotest-jest").is_test_file(readme)
	end)
	assert(
		vim.wait(1000, function()
			return lookups == 2
		end),
		"filetype detection was cached across events"
	)
	vim.filetype.match = match
end

local function check_catch2()
	local adapter = get_adapter("neotest-catch2")
	local project = root .. "/tests/app"
	vim.fn.mkdir(project .. "/test/unit", "p")
	vim.fn.writefile({ "add_subdirectory(test/unit)" }, project .. "/CMakeLists.txt")
	vim.fn.writefile({ "add_executable(widget Widget.cpp)" }, project .. "/test/unit/CMakeLists.txt")

	local function check(relative, expected)
		local path = project .. "/" .. relative
		vim.fn.mkdir(vim.fs.dirname(path), "p")
		vim.fn.writefile({}, path)
		assert(adapter.is_test_file(path) == expected, relative)
	end

	for _, dir in ipairs({ "test/", "tests/" }) do
		for _, ext in ipairs({ ".cc", ".cpp", ".cxx" }) do
			check(dir .. "Widget" .. ext, true)
			check(dir .. "main" .. ext, false)
		end
	end
	check("src/Widget.cc", false)
	check("src/Widget.cpp", false)
	check("test/unit/Widget.cpp", true)
	check("test/unit/main.cpp", false)
	check("tests/unit/main.cpp", false)
	vim.fn.writefile({}, project .. "/tests/CMakeLists.txt")
	check("tests/unit/Widget.cpp", true)
	check("test/test_widget.cxx", true)
	check("tests/Widget.hpp", false)
	check("src/Widget_test.cpp", true)
	vim.fn.mkdir(project .. "/test/vendor/.git", "p")
	check("test/vendor/Widget.cpp", false)

	-- Exercise the adapter against relative CMake File API paths without requiring a compiler in CI.
	local source = project .. "/test/unit/Widget.cpp"
	local args = {
		tree = require("neotest.lib").files.parse_dir_from_files(project, { source }):get_key(source),
		strategy = "dap",
	}
	local function check_build(build)
		local reply = build .. "/.cmake/api/v1/reply/"
		vim.fn.mkdir(reply, "p")
		vim.fn.writefile(
			{ '{"configurations":[{"targets":[{"jsonFile":"widget.json"}]}]}' },
			reply .. "codemodel-v2.json"
		)
		vim.fn.writefile({
			vim.json.encode({
				name = "widget",
				type = "EXECUTABLE",
				artifacts = { { path = "test/unit/widget" } },
				sources = { { path = "test/unit/Widget.cpp" } },
			}),
		}, reply .. "widget.json")
		for _, cwd in ipairs({ project, project .. "/src" }) do
			vim._with({ cwd = cwd, noautocmd = true }, function()
				local spec = adapter.build_spec(args)[1]
				assert(
					spec and spec.strategy.program == build .. "/test/unit/widget",
					"wrong Catch2 target from " .. cwd
				)
				assert(spec.strategy.cwd == build, "wrong Catch2 build directory")
				assert(vim.uv.cwd() == cwd, "Catch2 changed the working directory")
			end)
		end
	end
	check_build(project .. "/build/default/debug")
	vim.fn.writefile(
		{ '{"cmake":{"build_dir":"{cwd}/out/{build_kit}/{build_type}","build_kit":"Clang","build_type":"Release"}}' },
		project .. "/neovim.json"
	)
	check_build(project .. "/out/clang/release")

	local cwd = vim.uv.cwd()
	vim.fn.writefile({ "{" }, project .. "/neovim.json")
	assert(not pcall(adapter.build_spec, args), "ignored broken project Tasks configuration")
	assert(vim.uv.cwd() == cwd, "Tasks error changed the working directory")
end

local function check_iron()
	assert(not package.loaded["iron.core"], "Iron loaded before first send")
	local venv = root .. "/venv"
	local output = vim.fn.system({ "python3", "-m", "venv", "--without-pip", venv })
	assert(vim.v.shell_error == 0, output)
	vim.env.VIRTUAL_ENV = venv
	vim.env.PATH = venv .. "/bin:" .. vim.env.PATH
	vim.cmd("noautocmd setlocal filetype=python")
	vim.api.nvim_buf_set_lines(0, 0, -1, false, {
		"import os, sys; print(321 * 7, sys.prefix == os.environ['VIRTUAL_ENV'])",
	})
	vim.api.nvim_feedkeys(vim.g.mapleader .. "il", "mx", false)
	assert(
		vim.wait(5000, function()
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if
					vim.bo[buf].buftype == "terminal"
					and vim.tbl_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "2247 True")
				then
					return true
				end
			end
		end),
		"first Iron send did not evaluate the line in the selected Python environment"
	)
end

local ok, err = xpcall(function()
	require("lz.n").trigger_load("neotest")
	check_discovery()
	check_catch2()
	check_iron()
end, debug.traceback)
vim.fn.delete(root, "rf")
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
end
io.stdout:write("PASS developer tools\n")
vim.cmd("qa!")
