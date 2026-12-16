-- luacheck: globals vim FasterConfig Snacks

local api = vim.api
local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
	.. "/khanelivim-tests/faster-"
	.. vim.uv.hrtime()

local function toggle(key)
	local keys = " ux" .. key
	assert(vim.fn.maparg(keys, "n") ~= "", "missing " .. keys)
	vim.v.errmsg = ""
	api.nvim_feedkeys(keys, "xt", false)
	assert(vim.v.errmsg == "", keys .. ": " .. vim.v.errmsg)
end

local function edit(name, width, count)
	local path = root .. "/" .. name
	vim.fn.writefile(vim.fn["repeat"]({ string.rep("x", width) }, count), path)
	vim.cmd.edit(path)
	return api.nvim_get_current_buf()
end

local function check_clients(other)
	vim.lsp.enable("lua_ls", false)
	local cmd = { "python3", vim.fn.getcwd() .. "/tests/fixtures/lsp-server.py", "0" }
	vim.lsp.config("faster_fixture", {
		cmd = cmd,
		filetypes = { "lua" },
		root_dir = root,
	})
	vim.lsp.enable("faster_fixture")
	local buf = edit("source.lua", 1, 1)
	local client
	assert(
		vim.wait(3000, function()
			client = vim.lsp.get_clients({ bufnr = buf, name = "faster_fixture" })[1]
			return client ~= nil
		end),
		"fixture server did not attach"
	)
	assert(vim.lsp.buf_attach_client(other, client.id))
	local ts = FasterConfig.features.treesitter
	assert(ts.is_active(buf))
	for _, attached in ipairs({ false, true }) do
		toggle("l")
		toggle("t")
		if not attached then
			toggle("b")
			toggle("b")
			toggle("a")
			toggle("a")
			assert(client:request_sync("fixture/barrier", {}, 3000))
		end
		assert(ts.is_active(buf) == attached)
		assert(vim.lsp.buf_is_attached(buf, client.id) == attached)
		assert(vim.lsp.buf_is_attached(other, client.id))
	end

	toggle("a")
	assert(not vim.lsp.buf_is_attached(buf, client.id))
	local second = assert(vim.lsp.start({ name = "faster_second", cmd = cmd, root_dir = root }))
	assert(
		vim.wait(3000, function()
			return #vim.lsp.get_clients({ bufnr = buf, id = second }) == 1
		end),
		"second fixture server did not attach"
	)
	assert(not vim.lsp.buf_is_attached(buf, client.id))
	toggle("a")
	assert(vim.lsp.buf_is_attached(buf, client.id), "a new client prevented reattaching the paused one")
	assert(vim.lsp.buf_is_attached(buf, second) and vim.lsp.buf_is_attached(other, client.id))
	assert(not vim.lsp.buf_is_attached(other, second) and vim.b.faster_lsp_clients == nil)

	vim.lsp.buf_detach_client(buf, second)
	toggle("l")
	assert(vim.lsp.buf_attach_client(buf, second))
	toggle("a")
	toggle("a")
	assert(not vim.lsp.buf_is_attached(buf, client.id), "pause restored a manually detached client")
	assert(vim.lsp.buf_is_attached(buf, second))
	vim.cmd.Faster("enable", "lsp")
	assert(vim.lsp.buf_is_attached(buf, client.id), "pause discarded the manual client snapshot")
	vim.lsp.get_client_by_id(second):stop(true)
	vim.lsp.enable("faster_fixture", false)
end

local function check_overlap(small)
	local rules = FasterConfig.behaviours
	for _, order in ipairs({ { "longline", "bigfile" }, { "bigfile", "longline" } }) do
		local buf = edit(order[1] .. "-first.txt", 1024, 3072)
		assert(
			vim.wait(1000, function()
				return rules.bigfile.is_active(buf) and rules.longline.is_active(buf)
			end),
			"expected both file limits"
		)
		vim.cmd.Faster("disable", order[1])
		assert(
			rules[order[2]].is_active(buf) and vim.bo.filetype == "" and vim.b.indent_guide == false,
			order[1] .. " released the other rule's limits"
		)
		vim.cmd.Faster("disable", order[2])
		assert(vim.bo.filetype == "text" and vim.b.indent_guide == nil, "last file limit did not restore")
		api.nvim_set_current_buf(small)
		for _, name in ipairs(order) do
			vim.cmd.Faster("enable", name)
		end
	end

	edit("pending.txt", 80, 32000)
	toggle("b")
	local settled = false
	vim.schedule(function()
		settled = true
	end)
	assert(vim.wait(1000, function()
		return settled
	end))
	assert(
		not rules.bigfile.is_active() and vim.bo.filetype == "text" and vim.b.indent_guide == nil,
		"queued read applied bigfile after it stopped"
	)
	api.nvim_set_current_buf(small)
	toggle("b")
end

local function check_save(small)
	-- Clearing the filetype must not expose multiline literals to squeeze_blanks.
	local path = root .. "/long.swift"
	local lines = { "//" .. string.rep("x", 131072), 'let s = """', "one", "", "", "two", '"""' }
	vim.fn.writefile(lines, path)
	vim.cmd.edit(path)
	assert(vim.wait(1000, function()
		return vim.b.faster_longline_triggered and vim.bo.filetype == ""
	end))
	local format = require("khanelivim.autoformat")
	for _, automatic in ipairs({ true, false }) do
		if not automatic then
			toggle("v")
		end
		assert(format.skip_reason(0) == "filetype suspended by Faster")
		vim.cmd("silent write")
		assert(vim.deep_equal(vim.fn.readfile(path), lines), "generic formatting rewrote Swift")
		if automatic then
			vim.cmd.Faster("disable", "longline")
		else
			toggle("v")
		end
		assert(vim.bo.filetype == "swift" and not format.skip_reason(0), "save policy did not resume")
	end
	api.nvim_set_current_buf(small)
	vim.cmd.Faster("enable", "longline")
end

local function check_pause(small)
	local status = vim.o.laststatus
	for _, setting in ipairs({ 0, 2 }) do
		vim.o.laststatus = setting
		toggle("a")
		toggle("a")
		assert(vim.o.laststatus == setting, "pause overrode an independent status line setting")
	end
	vim.o.laststatus = status
	local lualine = require("lualine")
	lualine.hide()
	local hidden = vim.go.statusline
	toggle("a")
	toggle("a")
	assert(vim.go.statusline == hidden, "pause unhid Lualine")
	lualine.hide({ unhide = true })

	toggle("d")
	local source = edit("macro.txt", 5, 1)
	vim.wo[0][0].list = true
	local events, statusline = vim.o.eventignore, vim.go.statusline
	toggle("a")
	assert(vim.o.showtabline == 0 and vim.g.faster_lualine_hidden and not vim.wo.list)
	vim.fn.setreg("q", ":lua assert(vim.o.eventignore == 'all' and vim.o.lazyredraw)\r:bnext\r")
	vim.cmd.normal("@q")
	assert(
		vim.wait(1000, function()
			return vim.o.eventignore == events
		end),
		"macro did not restore events"
	)
	assert(api.nvim_get_current_buf() == small, "macro did not switch buffers")
	assert(vim.o.showtabline == 2 and vim.go.statusline == statusline, "macro leaked a paused UI")
	assert(vim.b.indent_guide == false and vim.b[source].indent_guide == nil, "restored the wrong buffer")
	toggle("d")
	api.nvim_set_current_buf(source)
	assert(vim.wo.list, "macro left the original window's display options disabled")
	api.nvim_set_current_buf(small)
end

local function run()
	vim.fn.mkdir(root, "p")
	-- The mappings are installed before the lazy event.
	for _, key in ipairs({ "b", "m" }) do
		local name = key == "b" and "bigfile" or "fastmacro"
		for _, enabled in ipairs({ false, true }) do
			toggle(key)
			assert(FasterConfig.behaviours[name].on == enabled)
		end
	end
	api.nvim_exec_autocmds("User", { pattern = "DeferredUIEnter" })
	assert(
		vim.wait(2000, function()
			return FasterConfig.features.noice.is_active()
		end),
		"Noice did not initialize"
	)
	local small = edit("small.txt", 5, 1)
	Snacks.scroll.enable()
	vim.o.showtabline = 2
	local git = require("gitsigns.config").config
	local function globals()
		return {
			git.signcolumn,
			git.current_line_blame,
			vim.o.showtabline,
			Snacks.scroll.enabled,
			Snacks.indent.enabled,
			undoreload = vim.o.undoreload,
			FasterConfig.features.matchparen.is_active(),
		}
	end

	toggle("p")
	assert(FasterConfig.features.matchparen.is_active())
	local before = globals()
	local indent = require("blink.indent")
	assert(indent.is_enabled({ bufnr = small }))
	toggle("v")
	assert(vim.bo.filetype == "" and FasterConfig.features.filetype.on)
	for _, case in ipairs({ { "bigfile", 80, 32000 }, { "longline", 1024, 128 } }) do
		local buf = edit(case[1] .. ".txt", case[2], case[3])
		assert(
			vim.wait(1000, function()
				return vim.b["faster_" .. case[1] .. "_triggered"] and vim.bo.filetype == ""
			end),
			case[1] .. " did not apply local limits"
		)
		assert(vim.b.indent_guide == false)
		if case[1] == "longline" then
			toggle("b")
			assert(vim.bo.filetype == "", "bigfile restored longline's filetype")
			toggle("b")
		end
		api.nvim_set_current_buf(small)
		if case[1] == "bigfile" then
			toggle("b")
			assert(vim.bo.filetype == "", "stopping bigfile restored an unrelated filetype")
			api.nvim_set_current_buf(buf)
			assert(vim.bo.filetype == "text" and vim.b.indent_guide == nil, "hidden bigfile stayed limited")
			api.nvim_set_current_buf(small)
			toggle("b")
		end
		assert(vim.b.indent_guide == nil)
		assert(vim.deep_equal(before, globals()), case[1] .. " changed global settings")
	end
	toggle("v")
	assert(vim.bo.filetype == "text" and indent.is_enabled({ bufnr = small }))
	check_overlap(small)
	check_save(small)

	vim.o.showtabline = 1
	vim.cmd.FasterDisableBufferline()
	assert(vim.o.showtabline == 0)
	vim.cmd.FasterEnableBufferline()
	assert(vim.o.showtabline == 1)
	vim.wo.list = true
	local undo = vim.bo.undolevels
	for key, name in pairs({
		s = "syntax",
		p = "matchparen",
		y = "vimopts",
		n = "noice",
		u = "lualine",
		o = "bufferline",
		g = "gitsigns",
		d = "blink_indent",
		k = "snacks",
	}) do
		for _, enabled in ipairs({ false, true }) do
			toggle(key)
			assert(FasterConfig.features[name].is_active(small) == enabled, name)
		end
	end
	assert(vim.b.indent_guide == nil, "individual toggle overrode global indent guides")
	toggle("u")
	toggle("m")
	assert(vim.g.faster_lualine_hidden, "fastmacro restored a manually hidden status line")
	toggle("m")
	toggle("u")
	toggle("a")
	toggle("o")
	toggle("g")
	toggle("a")
	assert(vim.b.indent_guide == nil, "aggregate toggle overrode global indent guides")
	api.nvim_feedkeys(" ui", "xt", false)
	assert(not indent.is_enabled({ bufnr = small }))
	api.nvim_feedkeys(" ui", "xt", false)
	assert(vim.wo.list and vim.o.showtabline == 1)
	assert(vim.bo.undolevels == undo)
	vim.o.showtabline = 2
	assert(vim.deep_equal(before, globals()))

	check_pause(small)
	check_clients(small)
	vim.cmd.Faster("disable", "snacks")
	require("gitsigns").toggle_signs(false)
	local mixed = globals()
	local source = api.nvim_get_current_buf()
	toggle("a")
	assert(not git.current_line_blame and vim.o.showtabline == 0)
	assert(vim.o.undoreload == before.undoreload and vim.bo.undolevels == undo)
	api.nvim_set_current_buf(small)
	api.nvim_buf_delete(source, { force = true })
	assert(vim.deep_equal(mixed, globals()), "paused global settings leaked across buffers")
	io.stdout:write("PASS Faster shortcuts, shared LSP client and local file limits\n")
end

api.nvim_create_autocmd("VimEnter", {
	once = true,
	callback = vim.schedule_wrap(function()
		local ok, err = xpcall(run, debug.traceback)
		vim.fn.delete(root, "rf")
		if not ok then
			io.stderr:write(err .. "\n")
			vim.cmd("cquit 1")
		else
			vim.cmd("qa!")
		end
	end),
})
