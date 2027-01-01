-- luacheck: globals vim

local function matches(text, patterns)
	for _, pattern in ipairs(patterns) do
		if text:match(pattern) then
			return true
		end
	end
	return false
end

-- Neotest asks several adapters about the same path in succession. Share
-- filename detection only until the next turn of the event loop.
local last_path, last_type
local function filetype(path)
	if path == last_path then
		return last_type
	end
	local ok, ft = pcall(vim.filetype.match, { filename = path })
	if not ok then
		return nil
	end
	if not last_path then
		vim.schedule(function()
			last_path, last_type = nil, nil
		end)
	end
	last_path, last_type = path, ft
	return ft
end

local function root(path, spec)
	local marker = vim.fs.find(spec.rootPatterns, { path = vim.fs.dirname(path), upward = true })[1]
	if marker then
		return vim.fs.dirname(marker)
	end

	if spec.rootFilePatterns then
		for dir in vim.fs.parents(path) do
			local ok, entries = pcall(vim.fn.readdir, dir)
			if ok then
				for _, entry in ipairs(entries) do
					if matches(entry, spec.rootFilePatterns) then
						return dir
					end
				end
			end
		end
	end
end

local function matches_manifest(dir, patterns)
	if not patterns then
		return true
	end
	local ok, text = pcall(require("neotest.lib").files.read, vim.fs.joinpath(dir, "package.json"))
	return ok and matches(text, patterns)
end

return function(spec)
	if spec.beforeRequire then
		spec.beforeRequire()
	end
	local module = require(spec.name)
	local adapter = spec.setup and spec.setup(module) or module
	local is_test_file = adapter.is_test_file

	adapter.name = spec.name
	adapter.is_test_file = function(path)
		if not matches(path, spec.patterns) and not vim.list_contains(spec.filetypes, filetype(path)) then
			return false
		end

		local dir = root(path, spec)
		if not dir then
			return false
		end
		return matches_manifest(dir, spec.packageJsonPatterns) and is_test_file(path)
	end

	return adapter
end
