-- luacheck: globals vim

local M = {}

local autoformat = require("khanelivim.autoformat")
local web_tools = require("khanelivim.web_tools")

local diagnostic_severity_labels = {
	[vim.diagnostic.severity.ERROR] = "error",
	[vim.diagnostic.severity.WARN] = "warn",
	[vim.diagnostic.severity.INFO] = "info",
	[vim.diagnostic.severity.HINT] = "hint",
}

local function bool_text(value)
	return value and "on" or "off"
end

local function format_virtual_lines(value)
	if value == false or value == nil then
		return "off"
	end

	if type(value) == "table" and value.current_line then
		return "current_line"
	end

	return "on"
end

local function format_jump_severity(value)
	if value == nil then
		return "all"
	end

	if type(value) == "table" and value.min then
		return (diagnostic_severity_labels[value.min] or tostring(value.min)) .. "+"
	end

	if type(value) == "number" then
		return diagnostic_severity_labels[value] or tostring(value)
	end

	return tostring(value)
end

local function unique(list)
	local filtered = {}

	for _, item in ipairs(list) do
		if item and item ~= "" then
			table.insert(filtered, item)
		end
	end

	return vim.list.unique(filtered)
end

local function describe_clients(bufnr)
	local clients = vim.lsp.get_clients({ bufnr = bufnr })
	local described = {}

	for _, client in ipairs(clients) do
		local supports = function(method)
			return client:supports_method(method, bufnr)
		end

		table.insert(described, {
			id = client.id,
			name = client.name,
			root_dir = client.root_dir,
			formatting = supports("textDocument/formatting"),
			range_formatting = supports("textDocument/rangeFormatting"),
			code_lens = supports("textDocument/codeLens"),
			linked_editing = supports("textDocument/linkedEditingRange"),
			semantic_tokens = client.server_capabilities.semanticTokensProvider ~= nil,
			inlay_hints = client.server_capabilities.inlayHintProvider ~= nil,
		})
	end

	return described
end

local function describe_formatters(bufnr, clients)
	local info = { names = {}, unavailable = {} }
	local conform = package.loaded.conform
	if conform then
		local formatters, fallback = conform.list_formatters_to_run(bufnr)
		info.lsp_fallback = fallback
		for _, formatter in ipairs(formatters) do
			table.insert(info.names, formatter.name)
		end
		for _, name in ipairs(conform.list_formatters_for_buffer(bufnr)) do
			local formatter = conform.get_formatter_info(name, bufnr)
			if not formatter.available then
				table.insert(info.unavailable, name .. ": " .. formatter.available_msg)
			end
		end
		if fallback then
			for _, client in ipairs(clients) do
				if client.formatting then
					table.insert(info.names, "LSP: " .. client.name)
				end
			end
		end
		local timing, reason = autoformat.conform_timing(bufnr)
		if not timing then
			info.on_save = reason
		elseif #info.names == 0 then
			info.on_save = "no available formatter"
		else
			info.on_save = "Conform " .. timing .. " save" .. (reason and " (" .. reason .. ")" or "")
		end
	else
		for _, client in ipairs(autoformat.lsp_formatters(bufnr)) do
			table.insert(info.names, "LSP: " .. client.name)
		end
		local actions = "trim whitespace before save"
		if #info.names > 0 then
			actions = actions .. "; LSP before save"
		end
		info.on_save = autoformat.skip_reason(bufnr) or actions
	end
	if autoformat.neorg_indent_on_save(bufnr) then
		info.on_save = "Neorg indent before save; " .. info.on_save
	end
	return info
end

function M.describe(bufnr)
	bufnr = bufnr == 0 and vim.api.nvim_get_current_buf() or bufnr

	local buffer_path = vim.api.nvim_buf_get_name(bufnr)
	local clients = describe_clients(bufnr)
	local roots = unique(vim.tbl_map(function(client)
		return client.root_dir
	end, clients))
	local diagnostics = vim.diagnostic.config()
	local web = web_tools.describe(bufnr)

	return {
		path = buffer_path ~= "" and buffer_path or nil,
		filetype = vim.bo[bufnr].filetype,
		roots = roots,
		clients = clients,
		diagnostics = {
			enabled = vim.diagnostic.is_enabled({ bufnr = bufnr }),
			update_in_insert = diagnostics.update_in_insert == true,
			virtual_lines = format_virtual_lines(diagnostics.virtual_lines),
			jump_severity = format_jump_severity(diagnostics.jump and diagnostics.jump.severity),
		},
		formatting = describe_formatters(bufnr, clients),
		web = web,
	}
end

function M.notify(bufnr)
	local details = M.describe(bufnr)
	local lines = {
		"Filetype: " .. details.filetype,
		"Path: " .. (details.path or "[No Name]"),
		"Roots: " .. (#details.roots > 0 and table.concat(details.roots, ", ") or "none"),
		string.format(
			"Diagnostics: %s | insert: %s | virtual lines: %s | jump: %s",
			bool_text(details.diagnostics.enabled),
			bool_text(details.diagnostics.update_in_insert),
			details.diagnostics.virtual_lines,
			details.diagnostics.jump_severity
		),
	}

	if #details.clients > 0 then
		table.insert(lines, "LSP Clients:")
		for _, client in ipairs(details.clients) do
			table.insert(
				lines,
				string.format(
					"  - %s [fmt:%s range:%s lens:%s linked:%s sem:%s hints:%s]",
					client.name,
					bool_text(client.formatting),
					bool_text(client.range_formatting),
					bool_text(client.code_lens),
					bool_text(client.linked_editing),
					bool_text(client.semantic_tokens),
					bool_text(client.inlay_hints)
				)
			)
		end
	else
		table.insert(lines, "LSP Clients: none")
	end

	local formatting = details.formatting
	table.insert(lines, "On save: " .. formatting.on_save)
	if #formatting.names > 0 then
		table.insert(lines, "Formatters: " .. table.concat(formatting.names, ", "))
	end
	for _, unavailable in ipairs(formatting.unavailable) do
		table.insert(lines, "Unavailable: " .. unavailable)
	end

	if details.web.preferred then
		table.insert(lines, "Web Formatter Owner: " .. details.web.preferred.owner)
	end

	if details.web.diagnostics_owner then
		table.insert(lines, "Web Diagnostics Owner: " .. details.web.diagnostics_owner)
	end

	vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "Tooling Info" })
end

return M
