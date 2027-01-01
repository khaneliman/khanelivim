-- luacheck: globals vim

local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
	.. "/khanelivim-tests/github-"
	.. vim.uv.hrtime()
local calls = root .. "/calls"
local enabled = (vim.env.CHECK_GITHUB or vim.env.CHECK_SNACKS) == "1"

local function stub(name, script)
	local path = root .. "/" .. name
	vim.fn.writefile(vim.split("#!/bin/sh\n" .. script, "\n"), path)
	assert(vim.fn.setfperm(path, "rwx------") == 1 and vim.fn.exepath(name) == path, name .. " stub missing")
end

local function check_blink()
	stub(
		"git",
		[[
case "$*" in
  "--git-dir .git --work-tree "*) echo "$*" >> "$TEST_CALLS.probes"; exit 1 ;;
  "rev-parse --show-toplevel") pwd ;;
  "rev-parse --is-inside-work-tree") echo true ;;
  "remote get-url "*) echo "https://$TEST_HOST/fixture/project.git" ;;
  *" log "*) printf 'commit 1234567890\n\n    Local commit\n' ;;
  *) exit 1 ;;
esac]]
	)
	vim.cmd("noautocmd setlocal filetype=gitcommit")
	require("lz.n").trigger_load("blink.cmp")
	require("lz.n").trigger_load("blink-cmp-git")
	local sources = require("blink.cmp.sources.lib")
	assert(vim.tbl_contains(sources.get_enabled_provider_ids("default"), "git"), "missing Git completion")
	local provider
	for host, cli in pairs({ ["github.com"] = "gh", ["gitlab.com"] = "glab" }) do
		vim.env.TEST_HOST = host
		vim.fn.writefile({}, calls)
		if provider then
			vim.cmd.BlinkCmpGitReloadCache()
		else
			provider = sources.get_provider_by_id("git")
		end
		-- Blink fills the local and remote caches together, even without a manual completion.
		assert(
			vim.wait(3000, function()
				return provider.module.cache:get(":") ~= nil
			end),
			"Git completion timed out"
		)
		local result
		provider.module:get_completions({ trigger = { initial_character = ":" }, cursor = { 1, 1 } }, function(data)
			result = data.items
		end)
		assert(result and result[1] and result[1].textEdit.newText == "1234567", "lost local commit completion")
		local requests = vim.fn.readfile(calls)
		assert(#requests == (enabled and 3 or 0), host .. ": " .. vim.inspect(requests))
		for _, request in ipairs(requests) do
			assert(request:find("^" .. cli .. " api "), request)
		end
	end
	assert(vim.fn.filereadable(calls .. ".probes") == 0, "Blink queried its packaged sources with Git")
end

local function run()
	vim.fn.mkdir(root, "p")
	vim.env.PATH = root .. ":" .. vim.env.PATH
	vim.env.TEST_CALLS = calls
	for _, cli in ipairs({ "gh", "glab", "curl" }) do
		stub(
			cli,
			[[
printf '%s %s\n' "${0##*/}" "$*" >> "$TEST_CALLS"
if [ "$1" = issue ]; then
  echo '{"number":17,"title":"Fixture","author":{"login":"test"},"state":"OPEN","body":"Issue body"}'
else
  echo '[]'
fi]]
		)
	end
	if vim.env.CHECK_SNACKS == "1" then
		check_blink()
	end
	for _, suffix in ipairs({ "i", "I", "p", "P" }) do
		local key = " gv" .. suffix
		assert((vim.fn.maparg(key, "n") ~= "") == enabled, "unexpected mapping state: " .. key)
	end
	local handlers = vim.api.nvim_get_autocmds({ event = "BufReadCmd", pattern = "gh://*" })
	assert((#handlers > 0) == enabled, "unexpected gh:// handler state")
	vim.fn.writefile({}, calls)
	vim.cmd.edit("gh://fixture/project/issue/17")
	if enabled then
		assert(
			vim.wait(3000, function()
				return vim.tbl_contains(vim.api.nvim_buf_get_lines(0, 0, -1, false), "Issue body")
			end),
			"gh:// did not render the issue"
		)
		assert(vim.fn.readfile(calls)[1]:find("^gh issue view 17 "), "wrong gh:// command")
	else
		assert(not package.loaded["snacks.gh"] and #vim.fn.readfile(calls) == 0, "gh:// activated GitHub")
	end
end

local ok, err = xpcall(run, debug.traceback)
vim.fn.delete(root, "rf")
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
end
io.stdout:write("PASS GitHub account controls\n")
vim.cmd("qa!")
