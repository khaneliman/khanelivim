-- luacheck: globals vim

local function run()
	local function press(lhs)
		assert(vim.fn.maparg(lhs, "n") ~= "", "missing mapping: " .. lhs)
		vim.api.nvim_feedkeys(lhs, "xt", false)
	end
	local function inspect(...)
		local message, notify = nil, vim.notify
		vim.notify = function(text, _, opts)
			if opts and opts.title == "Tooling Info" then
				message = text
			end
		end
		vim.cmd.ToolingInfo()
		vim.notify = notify
		for _, expected in ipairs({ ... }) do
			assert(message and message:find(expected, 1, true), "expected " .. expected .. " in " .. tostring(message))
		end
	end

	vim.bo.filetype = "fixture"
	inspect("Diagnostics: on | insert: off | virtual lines: current_line | jump: warn+")
	press(" ueI")
	press(" uev")
	vim.diagnostic.enable(false, { bufnr = 0 })
	inspect("Diagnostics: off | insert: on | virtual lines: off | jump: warn+")
	local conform = package.loaded.conform
	if conform then
		conform.formatters_by_ft.fixture = { "probe" }
		conform.formatters.probe = { command = "missing-fixture-executable" }
		inspect("On save: no available formatter", "Command 'missing-fixture-executable' not found")
	else
		inspect("On save: trim whitespace before save")
	end

	local id = assert(vim.lsp.start({
		name = "test-lsp",
		cmd = { "python3", vim.fn.getcwd() .. "/tests/fixtures/lsp-server.py", "0", "format" },
		root_dir = vim.fn.getcwd(),
	}))
	local client = vim.lsp.get_client_by_id(id)
	assert(
		vim.wait(3000, function()
			return client.initialized and client.attached_buffers[vim.api.nvim_get_current_buf()]
		end),
		"fixture LSP did not attach"
	)
	inspect(conform and "Conform before save" or "LSP before save", "LSP: test-lsp")
	if not conform then
		local options = require("lsp-format").format_options
		options.fixture = { exclude = { client.name } }
		local formatting = require("khanelivim.tooling_info").describe(0).formatting
		assert(#formatting.names == 0 and formatting.on_save == "trim whitespace before save")
		options.fixture = nil
	end
	vim.bo.buftype = "acwrite"
	inspect("On save: special buffer: acwrite")
	vim.bo.buftype = ""
	vim.cmd.FormatDisable()
	inspect("On save: disabled globally")
	vim.cmd.FormatEnable()
	vim.cmd("FormatDisable!")
	inspect("On save: disabled for this buffer")
	vim.cmd("FormatEnable!")
	vim.api.nvim_buf_set_name(0, vim.fn.getcwd() .. "/.direnv/fixture")
	inspect("On save: excluded directory: .direnv")
	local renamed = false
	vim.keymap.set("n", "grn", function()
		renamed = true
	end, { buffer = true })
	press(" lr")
	assert(renamed, "rename did not follow the active grn mapping")
	client:stop(true)
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
end
io.stdout:write("PASS tooling info and symbol rename\n")
vim.cmd("qa!")
