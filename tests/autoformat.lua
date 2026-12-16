-- luacheck: globals vim

local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
	.. "/khanelivim-tests/autoformat-"
	.. vim.uv.hrtime()
local buffers = {}
local function buffer(name)
	local path = root .. "/" .. name
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.cmd.enew()
	vim.api.nvim_buf_set_name(0, path)
	table.insert(buffers, vim.api.nvim_get_current_buf())
	vim.bo.filetype = "fixture"
	return path
end

local function save()
	vim.api.nvim_buf_set_lines(0, 0, -1, false, { "raw text  " })
	vim.cmd("silent write")
end

local function check_lsp()
	local other = buffer("other")
	local file = buffer("client")
	local function start(name, capability)
		local id = assert(vim.lsp.start({
			name = name,
			cmd = { "python3", vim.fn.getcwd() .. "/tests/fixtures/lsp-server.py", "0", capability },
			root_dir = root,
		}))
		local client = vim.lsp.get_client_by_id(id)
		assert(vim.lsp.buf_attach_client(vim.fn.bufnr(other), id))
		assert(
			vim.wait(3000, function()
				return client.initialized
					and client.attached_buffers[vim.fn.bufnr(file)]
					and client.attached_buffers[vim.fn.bufnr(other)]
			end),
			name .. " did not attach"
		)
		return client
	end
	local observer = start("non-formatter")
	local client = start("format-fixture", "format")
	local function expect(path, text)
		-- A response from the same server drains any preceding formatting request.
		assert(client:request_sync("fixture/barrier", {}, 3000))
		local buf = vim.fn.bufnr(path)
		assert(vim.deep_equal(vim.fn.readfile(path), { text }), "unexpected saved text in " .. path)
		assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { text }) and not vim.bo[buf].modified)
	end
	assert(client:notify("fixture/formatDelay", { seconds = 0.22 }))
	save()
	vim.cmd.buffer(vim.fn.bufnr(other))
	expect(file, "FMT text")
	assert(vim.api.nvim_get_current_line() == "" and not vim.bo.modified and vim.fn.filereadable(other) == 0)
	vim.cmd.buffer(vim.fn.bufnr(file))

	-- The wait can run callbacks before the formatter responds.
	for _, action in ipairs({ "edit", "disable" }) do
		assert(client:notify("fixture/formatDelay", { seconds = 0.22 }))
		vim.schedule(function()
			if action == "edit" then
				vim.api.nvim_buf_set_lines(0, 0, -1, false, { "newer text  " })
			else
				vim.cmd("FormatDisable!")
			end
		end)
		save()
		expect(file, action == "edit" and "newer text  " or "raw text")
		vim.cmd("FormatEnable!")
	end
	-- A timed-out reply must not replace a subsequent disabled save, even without an edit.
	assert(client:notify("fixture/formatDelay", { seconds = 0.75 }))
	save()
	vim.cmd.FormatDisable()
	vim.cmd("silent write")
	expect(file, "raw text")
	vim.cmd.FormatEnable()

	for _, bang in ipairs({ "", "!" }) do
		vim.cmd("FormatDisable" .. bang)
		save()
		expect(file, "raw text  ")
		vim.cmd.buffer(vim.fn.bufnr(other))
		save()
		expect(other, bang == "!" and "FMT text" or "raw text  ")
		vim.cmd.buffer(vim.fn.bufnr(file))
		vim.cmd.Format()
		expect(file, "FMT text  ")
		vim.cmd("FormatToggle" .. bang)
		save()
		expect(file, "FMT text")
	end
	local options = require("lsp-format").format_options
	options.fixture = { exclude = { client.name } }
	save()
	expect(file, "raw text")

	local second = start("second-formatter", "format")
	options.fixture = {
		order = { second.name, client.name },
		tabSize = function()
			return 7
		end,
	}
	local requests = {}
	for _, server in ipairs({ client, second }) do
		local request = server.request_sync
		function server:request_sync(method, params, ...)
			if method == "textDocument/formatting" then
				table.insert(requests, { self.name, params.options.tabSize })
			end
			return request(self, method, params, ...)
		end
	end
	save()
	expect(file, "FMT text")
	assert(vim.deep_equal(requests, { { second.name, 7 }, { client.name, 7 } }), vim.inspect(requests))
	second:stop(true)
	client:stop(true)
	observer:stop(true)
end

local function check_neorg()
	local original = { "* Heading", "        Paragraph" }
	for _, case in ipairs({
		{ "global", "FormatDisable" },
		{ "buffer", "FormatDisable!" },
		{ ".direnv/note" },
		{ "node_modules/note" },
		{ "enabled" },
	}) do
		local file = root .. "/" .. case[1] .. ".norg"
		vim.fn.mkdir(vim.fs.dirname(file), "p")
		vim.fn.writefile(original, file)
		vim.cmd.edit(file)
		table.insert(buffers, vim.api.nvim_get_current_buf())
		if case[2] then
			vim.cmd(case[2])
		end
		local on_save = require("khanelivim.tooling_info").describe(0).formatting.on_save
		vim.cmd("silent write")
		local enabled = case[1] == "enabled"
		local expected = enabled and { "* Heading", "  Paragraph" } or original
		assert(vim.deep_equal(vim.fn.readfile(file), expected), "unexpected Neorg indentation: " .. case[1])
		assert((on_save:find("Neorg indent before save", 1, true) ~= nil) == enabled, on_save)
		vim.cmd.FormatEnable()
		vim.cmd("FormatEnable!")
	end
end

local function check_conform()
	require("lz.n").trigger_load("conform.nvim")
	local conform = require("conform")
	local calls, delay = 0, false
	conform.formatters_by_ft.fixture = { "probe" }
	conform.formatters.probe = {
		format = function(_, _, _, done)
			calls = calls + 1
			if delay then
				delay = false
				-- Let the real synchronous save time out, then answer the async retry.
				return
			end
			done(nil, { "formatted" })
		end,
	}
	local function excluded(name)
		local file = buffer(name)
		local before = calls
		save()
		assert(calls == before and vim.fn.readfile(file)[1] == "raw text  ", "formatted " .. name)
	end
	excluded("node_modules/before")
	local file = buffer("slow")
	delay = true
	save()
	assert(
		vim.wait(2000, function()
			return calls == 2 and vim.fn.readfile(file)[1] == "formatted"
		end),
		"did not retry after timeout"
	)
	local on_save = require("khanelivim.tooling_info").describe(0).formatting.on_save
	assert(on_save:find("Conform after save") and on_save:find("timed out"), on_save)
	excluded("node_modules/after")
	excluded(".direnv/after")
	vim.cmd("FormatDisable")
	excluded("disabled")
	vim.cmd("FormatEnable")
	file = buffer("xdirenv/normal")
	save()
	assert(
		vim.wait(2000, function()
			return vim.fn.readfile(file)[1] == "formatted"
		end),
		"ordinary files must still format"
	)
	check_neorg()
end

local ok, err = xpcall(vim.fn.exists(":Conform") == 2 and check_conform or check_lsp, debug.traceback)
for _, buf in ipairs(buffers) do
	vim.api.nvim_buf_delete(buf, { force = true })
end
vim.fn.delete(root, "rf")
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
end
io.stdout:write("PASS automatic formatting and save exclusions\n")
vim.cmd("qa!")
