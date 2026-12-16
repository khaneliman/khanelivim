-- luacheck: globals vim profiler_export

local function read_profile(path)
	return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
end

local function check_startup(path)
	-- Replay the package's wrapper arguments, replacing this test's -c command.
	local argv = vim.list_slice(vim.v.argv, 1, vim.fn.index(vim.v.argv, "-c"))
	vim.list_extend(argv, {
		"--cmd",
		"autocmd User SnacksProfilerStarted sleep 200m",
		"-c",
		[[autocmd User SnacksProfilerStopped lua profiler_export({format="json", file=vim.env.PROF_OUTPUT .. ".stop"})]],
	})
	local job = vim.fn.jobstart(argv, {
		pty = true,
		env = { PROF = "1", PROF_EVENT = "ui", PROF_OUTPUT = path, PROF_AUTO_QUIT = "1" },
	})
	assert(vim.fn.jobwait({ job }, 10000)[1] == 0, "startup profiling failed")
	local profile = read_profile(path)
	assert(profile.endpoint == "VimEnter (headless)", "headless UI timing mislabeled")
	assert(profile.startup_time_ms >= 200, "early initialization was not timed")
	assert(profile.startup_time_ms == read_profile(path .. ".stop").startup_time_ms, "export changed the interval")
end

local function run()
	local path = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning")) .. "/khanelivim-tests/profile.json"
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	local name = 'trace\t\r\n"\\' .. string.char(1) .. vim.fn.nr2char(0xe9)
	local plugin = 'plugin\t"\\'
	local tracer = require("snacks.profiler.tracer")
	local load, find = tracer.load, tracer.find
	tracer.load = function() end
	tracer.find = function()
		return { { name = name, plugin = plugin, time = 1234567, count = 2, def = { file = name, line = 3 } } }
	end
	local ok, data = pcall(profiler_export, { format = "json", file = path })
	tracer.load, tracer.find = load, find
	assert(ok, data)
	local decoded = read_profile(path)
	assert(vim.deep_equal(decoded, data), "exported data did not round-trip")
	assert(not decoded.startup_time_ms, "manual traces reported startup time")
	assert(decoded.traces[1].name == name, "control characters changed")
	assert(decoded.by_plugin[1].name == plugin, "plugin name changed")
	assert(decoded.traces[1].time_ms == 1.234567, "trace precision changed")
	check_startup(path .. ".startup")
	io.stdout:write("PASS profiler JSON round-trip and startup interval", "\n")
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
else
	vim.cmd("qa!")
end
