-- luacheck: globals vim

local function run()
	local count = 0
	local function eq(a, b, label)
		assert(vim.deep_equal(a, b), label .. ": " .. vim.inspect(a))
		count = count + 1
	end
	local profile = vim.env.CHECK_PROFILE
	local snacks = vim.env.CHECK_SNACKS == "1"
	if profile then
		eq(vim.fn.exists(":ProfilerExportJson") == 2, profile ~= "minimal", profile .. " profiler")
		eq(vim.fn.exists(":ConformInfo") == 2, snacks, profile .. " Conform")
		if profile ~= "minimal" then
			local parser = vim.treesitter.get_string_parser("const view = <main />;", "tsx")
			eq(parser:parse()[1]:root():has_error(), false, "TSX parser")
			local highlights = assert(vim.treesitter.query.get("tsx", "highlights"))
			eq(vim.list_contains(highlights.captures, "tag.delimiter"), true, "TSX inherits JSX highlights")
		end
		if snacks then
			eq(vim.fn.maparg(" hr", "n") ~= "", profile ~= "standard", profile .. " HTTP client")
			eq(vim.fn.maparg(" uxa", "n") ~= "", profile ~= "debug", profile .. " Faster")
		end
	end
	local function feed(keys)
		vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
	end
	local function press(keys)
		assert(vim.fn.maparg(keys, "n") ~= "", "mapping missing: " .. keys)
		feed(keys)
	end
	local function message(text)
		-- Observe real built-in notification history, without replacing vim.notify.
		assert(vim.fn.execute("messages"):find(text, 1, true), "notification missing: " .. text)
		count = count + 1
	end
	vim.cmd("enew!")
	vim.cmd("vsplit")
	local w1 = vim.api.nvim_get_current_win()
	vim.cmd("wincmd w")
	local w2 = vim.api.nvim_get_current_win()
	vim.wo[w1].spell = false
	vim.wo[w2].spell = true
	if not snacks then
		vim.api.nvim_set_current_win(w1)
		vim.g.spell_enabled = true
		press(" ues")
		eq(vim.wo[w1].spell, true, "native spell ignores stale global")
		eq(vim.wo[w2].spell, true, "other window unchanged")
		vim.cmd("setlocal nospell")
		press(" ues")
		eq(vim.wo.spell, true, "manual nospell respected")
		vim.cmd("setlocal spell")
		press(" ues")
		eq(vim.wo.spell, false, "manual spell respected")
		vim.api.nvim_set_current_win(w2)
		press(" ues")
		eq(vim.wo[w2].spell, false, "second window toggle")
		eq(vim.wo[w1].spell, false, "first window unchanged")
		vim.wo.diff = false
		press(" gD")
		eq(vim.wo.diff, true, "native diff on")
		press(" gD")
		eq(vim.wo.diff, false, "native diff off")
	end
	vim.api.nvim_set_current_win(w1)
	vim.wo.foldcolumn = "3"
	local foldcolumn = vim.go.foldcolumn
	vim.cmd("messages clear")
	press(" ueo")
	eq(vim.wo.foldcolumn, "0", "fold column off")
	eq(vim.go.foldcolumn, foldcolumn, "global fold column unchanged")
	message("Fold Column off")
	vim.api.nvim_set_current_win(w2)
	vim.cmd("setlocal foldcolumn=5")
	press(" ueo")
	local original = vim.api.nvim_get_current_buf()
	local other = vim.api.nvim_create_buf(true, false)
	vim.api.nvim_set_current_buf(other)
	vim.cmd("setlocal foldcolumn=7")
	press(" ueo")
	vim.api.nvim_set_current_buf(original)
	vim.api.nvim_set_current_win(w1)
	vim.cmd("messages clear")
	press(" ueo")
	eq(vim.wo.foldcolumn, "3", "restore fold column")
	message("Fold Column on")
	vim.cmd("setlocal foldcolumn=0")
	press(" ueo")
	eq(vim.wo.foldcolumn, "1", "default restored column")
	local list, listchars = vim.go.list, vim.go.listchars
	vim.cmd("setlocal nolist")
	vim.wo[w2].list = false
	press(" ueW")
	eq(vim.wo.list, true, "first window shows whitespace")
	eq(vim.go.list, list, "global list unchanged")
	eq(vim.go.listchars, listchars, "global listchars unchanged")
	vim.api.nvim_set_current_win(w2)
	press(" ueo")
	eq(vim.wo.foldcolumn, "5", "second window restores its own width")
	vim.api.nvim_set_current_buf(other)
	press(" ueo")
	eq(vim.wo.foldcolumn, "7", "same split restores a different buffer's width")
	vim.api.nvim_set_current_buf(original)
	vim.api.nvim_buf_delete(other, {})
	press(" ueW")
	eq(vim.wo.list, true, "second window shows whitespace")
	vim.cmd("setlocal nolist")
	press(" ueW")
	eq(vim.wo.list, true, "manual nolist respected")
	press(" ueW")
	eq(vim.wo.list, false, "second window hides whitespace")
	eq(vim.wo[w1].list, true, "first window still shows whitespace")

	vim.cmd("enew!")
	vim.api.nvim_buf_set_lines(0, 0, -1, false, { "a", "b", "c", "d", "e", "f" })
	feed("2GVjJ")
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), { "a", "d", "b", "c", "e", "f" }, "move first selection down")
	eq(vim.fn.mode(), "V", "reselect moved lines")
	feed("<Esc>5GVjK")
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), { "a", "d", "b", "e", "f", "c" }, "move current selection up")
	feed("<Esc>")
	vim.cmd("bwipeout!")
	if snacks then
		if vim.fn.has("nvim-0.13") == 1 then
			eq(vim.fn.exists(":Guh"), 2, "Guh command registered")
			eq(vim.fn.maparg(" gvg", "n"):lower(), "<cmd>guh<cr>", "Guh shortcut")
		end
		press(" utc")
		local context = require("treesitter-context")
		eq(context.enabled(), false, "disable Tree-sitter context")
		press(" utc")
		eq(context.enabled(), true, "restore Tree-sitter context")
	else
		if vim.fn.has("nvim-0.12") == 1 then
			for _, kind in ipairs({ "V", "v" }) do
				vim.fn.setreg("a", "one", kind)
				vim.fn.setreg("b", "three", kind)
				for keys, expected in pairs({
					['"a[pj"b]p'] = { "  one", "  twoX", "  three", "end" },
					['"a3[pG.'] = { "  one", "  one", "  one", "  twoX", "one", "one", "one", "end" },
					['"b3]pG.'] = { "  twoX", "  three", "  three", "  three", "end", "three", "three", "three" },
				}) do
					vim.api.nvim_buf_set_lines(0, 0, -1, false, { "  two", "end" })
					feed("ggAX<Esc>" .. keys)
					eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), expected, kind .. " linewise paste " .. keys)
				end
			end
			vim.cmd("bwipeout!")
		end
		local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning")) .. "/khanelivim-tests/native"
		vim.fn.mkdir(root, "p")
		local path = root .. "/trim.txt"
		vim.cmd("enew!")
		vim.api.nvim_buf_set_name(0, path)
		vim.api.nvim_buf_set_lines(0, 0, -1, false, { "text  ", "tab\t", "   ", "clean" })
		vim.cmd("write!")
		eq(vim.fn.readfile(path), { "text", "tab", "", "clean" }, "real write strips trailing whitespace")
		local clean = vim.api.nvim_get_current_buf()
		local dirty = {}
		for i = 1, 2 do
			vim.cmd("enew")
			dirty[i] = vim.api.nvim_get_current_buf()
			vim.api.nvim_buf_set_lines(0, 0, -1, false, { "unsaved " .. i })
		end
		press(" bC")
		eq(vim.fn.buflisted(clean), 0, "close clean buffer")
		for i, buf in ipairs(dirty) do
			eq(vim.fn.buflisted(buf), 1, "unsaved buffer remains listed")
			eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "unsaved " .. i }, "preserve unsaved buffer")
		end
	end
	io.stdout:write("PASS " .. (snacks and "Snacks folding" or "native") .. ": " .. count .. " assertions", "\n")
end
local ok, err = xpcall(run, debug.traceback)
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
else
	vim.cmd("qa!")
end
