-- luacheck: globals vim

local M = {}
local slow = {}

function M.skip_reason(bufnr)
	local buftype = vim.bo[bufnr].buftype
	if buftype ~= "" then
		return "special buffer: " .. buftype
	end
	if vim.g.disable_autoformat then
		return "disabled globally"
	end
	if vim.b[bufnr].disable_autoformat then
		return "disabled for this buffer"
	end
	if vim.bo[bufnr].filetype == "" and vim.b[bufnr].faster_filetype then
		return "filetype suspended by Faster"
	end
	local path = vim.api.nvim_buf_get_name(bufnr)
	for _, dir in ipairs({ "node_modules", ".direnv" }) do
		if path:find("/" .. dir .. "/", 1, true) then
			return "excluded directory: " .. dir
		end
	end
end

function M.neorg_indent_on_save(bufnr)
	return vim.endswith(vim.api.nvim_buf_get_name(bufnr), ".norg")
		and vim.fn.exists(":Neorg") == 2
		and not M.skip_reason(bufnr)
end

local format_method = "textDocument/formatting"

-- Use lsp-format's per-filetype policy for both the save and its preview.
function M.lsp_formatters(buf)
	local plugin = package.loaded["lsp-format"]
	if not plugin or plugin.disabled or not plugin.buffers[buf] then
		return {}
	end
	local options = {}
	for ft in vim.gsplit(vim.bo[buf].filetype, ".", { plain = true, trimempty = true }) do
		if plugin.disabled_filetypes[ft] then
			return {}
		end
		if plugin.format_options[ft] then
			options = vim.tbl_deep_extend("keep", options, plugin.format_options[ft])
		end
	end
	for key, value in pairs(options) do
		if type(value) == "function" then
			options[key] = value()
		end
	end
	local clients = vim.tbl_filter(function(client)
		return vim.tbl_contains(plugin.buffers[buf], client.id)
			and not vim.tbl_contains(options.exclude or {}, client.name)
	end, vim.lsp.get_clients({ bufnr = buf, method = format_method }))
	-- Names in order run last, in the specified sequence.
	for _, name in ipairs(options.order or {}) do
		for i, client in ipairs(clients) do
			if client.name == name then
				table.insert(clients, table.remove(clients, i))
				break
			end
		end
	end
	options.exclude, options.order, options.sync, options.force = nil, nil, nil, nil
	return clients, options
end

local function lsp_before_save(args)
	local buf = args.buf
	if require("lsp-format").saving_buffers[buf] or M.skip_reason(buf) then
		return
	end
	local clients, options = M.lsp_formatters(buf)
	local params = vim.lsp.util.make_formatting_params(options)
	for _, client in ipairs(clients) do
		local tick = vim.api.nvim_buf_get_changedtick(buf)
		local reply, err = client:request_sync(format_method, params, 500, buf)
		-- The synchronous wait still runs callbacks that can edit or disable this buffer.
		if
			not vim.api.nvim_buf_is_loaded(buf)
			or vim.api.nvim_buf_get_changedtick(buf) ~= tick
			or M.skip_reason(buf)
		then
			return
		end
		if reply and reply.result then
			vim.lsp.util.apply_text_edits(reply.result, buf, client.offset_encoding)
		elseif err or (reply and reply.err) then
			vim.notify(("[%s] format: %s"):format(client.name, err or reply.err.message), vim.log.levels.WARN)
		end
	end
end

function M.setup_lsp_format()
	local plugin = require("lsp-format")
	local attach = plugin.on_attach
	plugin.on_attach = function(client, bufnr)
		bufnr = bufnr or vim.api.nvim_get_current_buf()
		if not client:supports_method(format_method, bufnr) then
			return
		end
		-- Keep :Format's client registration, but not its extra :update, even in sync mode.
		attach(client, bufnr)
		vim.api.nvim_clear_autocmds({ group = "Format", buffer = bufnr })
		vim.api.nvim_create_autocmd("BufWritePre", {
			group = "Format",
			buffer = bufnr,
			callback = lsp_before_save,
			desc = "Format on save",
		})
	end
end

function M.conform_timing(bufnr)
	local reason = M.skip_reason(bufnr)
	if reason then
		return nil, reason
	end
	if slow[vim.bo[bufnr].filetype] then
		return "after", "formatter timed out for this filetype"
	end
	return "before"
end

function M.before_save(bufnr)
	if M.conform_timing(bufnr) ~= "before" then
		return
	end
	local filetype = vim.bo[bufnr].filetype
	return { timeout_ms = 500 }, function(err)
		if err and err:match("timeout$") then
			slow[filetype] = true
		end
	end
end

function M.after_save(bufnr)
	if M.conform_timing(bufnr) == "after" then
		return {}
	end
end

return M
