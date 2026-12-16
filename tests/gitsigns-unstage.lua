-- luacheck: globals vim

local function run()
	local original_cwd = vim.fn.getcwd()
	local root = (vim.env.XDG_CACHE_HOME or (vim.fn.getcwd() .. "/.planning"))
		.. "/khanelivim-tests/gitsigns-"
		.. vim.uv.hrtime()
	vim.fn.mkdir(root, "p")
	local function git(...)
		local command = {
			"git",
			"-C",
			root,
			"-c",
			"core.hooksPath=/dev/null",
			"-c",
			"commit.gpgsign=false",
			"-c",
			"user.name=Fixture",
			"-c",
			"user.email=fixture@example.invalid",
			"--literal-pathspecs",
		}
		vim.list_extend(command, { ... })
		local output = vim.fn.system(command)
		assert(vim.v.shell_error == 0, output)
		return output
	end
	git("-c", "init.templateDir=", "init", "-q")
	local deleted = "removed/nested/only.txt"
	vim.fn.mkdir(root .. "/removed/nested", "p")
	vim.fn.writefile({ "before" }, root .. "/" .. deleted)
	local names = {
		"space name.txt",
		"single'quote.txt",
		"meta;touch INJECTED;#.txt",
		"-leading.txt",
		"*.txt",
		":(glob)*.txt",
		"$HOME.txt",
		"outside.txt",
		"sentinel.txt",
	}
	for _, name in ipairs(names) do
		vim.fn.writefile({ "before" }, root .. "/" .. name)
	end
	git("add", "--all")
	git("commit", "-qm", "fixture")
	for _, name in ipairs(names) do
		vim.fn.writefile({ "after" }, root .. "/" .. name)
	end
	git("add", "--all")
	vim.fn.writefile({ "unstaged edit" }, root .. "/sentinel.txt")
	local callback = assert(vim.fn.maparg(" gU", "n", false, true).callback, "unstage mapping missing")
	local staged_before = git("diff", "--cached")
	vim.cmd.edit(vim.fn.fnameescape(root .. "/" .. deleted))
	local other = vim.api.nvim_create_buf(false, false)
	vim.api.nvim_buf_set_name(other, root .. "/removed/")
	git("rm", "--", deleted)
	assert(vim.fn.isdirectory(root .. "/removed") == 0, "git rm left a parent directory")
	local staged_deletion = git("diff", "--cached")
	vim.api.nvim_buf_call(other, function()
		callback()
		vim.api.nvim_buf_set_name(0, root)
		callback()
		vim.bo.buftype = "nofile"
		vim.api.nvim_buf_set_name(0, root .. "/sentinel.txt")
		callback()
	end)
	vim.api.nvim_buf_delete(other, {})
	assert(git("diff", "--cached") == staged_deletion, "directory or nonfile buffer changed the index")

	callback()
	assert(git("diff", "--cached") == staged_before, "unstage only the deleted file from outside the repository")
	assert(vim.fn.filereadable(root .. "/" .. deleted) == 0, "deleted file restored in working tree")

	vim.cmd.cd(vim.fn.fnameescape(root))
	for index, name in ipairs(names) do
		if name ~= "sentinel.txt" then
			if name == "outside.txt" then
				vim.cmd.cd(vim.fn.fnameescape(original_cwd))
			end
			vim.cmd.edit(vim.fn.fnameescape(root .. "/" .. name))
			callback()
			assert(vim.deep_equal(vim.fn.readfile(root .. "/" .. name), { "after" }), "working file changed")
			local staged = {}
			for _, path in ipairs(vim.split(git("diff", "--cached", "--name-only", "-z"), string.char(1))) do
				staged[path] = true
			end
			assert(not staged[name], "target still staged")
			for remaining = index + 1, #names do
				assert(staged[names[remaining]], "unrelated file unstaged")
			end
		end
	end
	assert(vim.fn.readfile(root .. "/sentinel.txt")[1] == "unstaged edit", "unrelated worktree edit changed")
	assert(vim.fn.filereadable(root .. "/INJECTED") == 0, "filename executed by shell")
	vim.fn.delete(root, "rf")
	io.stdout:write("PASS literal unstage paths and unchanged worktree\n")
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
	vim.api.nvim_err_writeln(err)
	vim.cmd("cquit 1")
else
	vim.cmd("qa!")
end
