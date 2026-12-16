-- luacheck: globals vim FasterConfig

local M = {}
local api = vim.api
local restore

local global = {
	bufferline = true,
	gitsigns = true,
	lualine = true,
	matchparen = true,
	mini_clue = true,
	noice = true,
	snacks = true,
}

local function suspend(name, buf, active)
	local feature = FasterConfig.features[name]
	if feature and feature.on and feature.is_active and feature.is_active(buf) then
		active[name] = active[name] or {}
		feature.disable(active[name])
	end
end

local function restore_display(buf, win)
	-- Window-local options for a hidden buffer are only accessible once it returns.
	local function apply()
		if not api.nvim_win_is_valid(win) then
			return true
		end
		if api.nvim_win_get_buf(win) == buf then
			api.nvim_win_call(win, FasterConfig.features.vimopts.enable)
			return true
		end
	end
	if not apply() and api.nvim_buf_is_loaded(buf) then
		api.nvim_create_autocmd("BufWinEnter", { buffer = buf, callback = apply })
	end
end

local function resume(active, name, buf, win)
	local feature = FasterConfig.features[name]
	if not active[name] or not feature.on then
		return
	end
	if name == "vimopts" then
		restore_display(buf, win)
	elseif global[name] then
		if not feature.is_active(buf) then
			feature.enable()
		end
	elseif api.nvim_buf_is_loaded(buf) and (name == "lsp" or not feature.is_active(buf)) then
		-- A different client may have attached while our clients were paused.
		api.nvim_buf_call(buf, function()
			feature.enable(active[name])
		end)
	end
end

-- Restore the filetype before its dependents, disable it last.
local file_features = { "filetype", "lsp", "treesitter", "mini_indentscope", "blink_indent" }

local function limited(buf)
	local rules = FasterConfig.behaviours
	return rules.bigfile.is_active(buf) or rules.longline.is_active(buf)
end

function M.limit_buffer()
	local buf = api.nvim_get_current_buf()
	-- BufReadPost can queue a disable pass just before :Faster stops the rule.
	for _, name in ipairs({ "bigfile", "longline" }) do
		if not FasterConfig.behaviours[name].on then
			vim.b["faster_" .. name .. "_triggered"] = nil
		end
	end
	if not limited(buf) then
		return
	end
	local active = vim.b.faster_file_limits or {}
	for i = #file_features, 1, -1 do
		suspend(file_features[i], buf, active)
	end
	vim.b.faster_file_limits = active
end

function M.stop_rule(rule)
	-- Upstream clears this rule's markers everywhere but only resumes the current buffer.
	require("faster." .. rule).stop()
	for _, buf in ipairs(api.nvim_list_bufs()) do
		local active = vim.b[buf].faster_file_limits
		if active and not limited(buf) then
			vim.b[buf].faster_file_limits = nil
			for _, name in ipairs(file_features) do
				resume(active, name, buf)
			end
		end
	end
end

local function pause(buf)
	local win = api.nvim_get_current_win()
	local status = vim.o.laststatus
	local active = {}
	local group = api.nvim_create_augroup("KhanelivimFasterPause", {})
	restore = function()
		api.nvim_del_augroup_by_id(group)
		restore = nil
		for name in pairs(active) do
			resume(active, name, buf, win)
		end
		if active.lualine and FasterConfig.features.lualine.on then
			vim.o.laststatus = status
		end
	end
	api.nvim_create_autocmd({ "BufLeave", "WinLeave" }, { group = group, buffer = buf, callback = restore })
	-- Fastmacro suppresses leave events until it restores eventignore.
	api.nvim_create_autocmd("OptionSet", {
		group = group,
		pattern = "eventignore",
		callback = function()
			if api.nvim_get_current_buf() ~= buf or api.nvim_get_current_win() ~= win then
				restore()
			end
		end,
	})
	for name in pairs(FasterConfig.features) do
		-- Cycling filetype would restart intentionally detached LSP clients and highlighting.
		if name ~= "filetype" then
			suspend(name, buf, active)
		end
	end
end

function M.toggle(name)
	if not vim.g.loaded_faster_nvim then
		require("lz.n").trigger_load("faster.nvim")
	end
	local buf = api.nvim_get_current_buf()
	local behaviour = FasterConfig.behaviours[name]
	if behaviour then
		vim.cmd.Faster(behaviour.on and "disable" or "enable", name)
	elseif name == "features" then
		if restore then
			restore()
		else
			pause(buf)
		end
	else
		-- :Faster disable also opts every future buffer out of this automatic rule.
		local feature = FasterConfig.features[name]
		if feature.is_active(buf) then
			feature.disable()
		else
			feature.enable()
		end
	end
end

return M
