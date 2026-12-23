--- @sync entry
-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
local function get_files()
	local files = {}
	for _, file in pairs(cx.active.selected) do
		files[#files + 1] = {
			url = tostring(file.url),
			regular = file.url.spec.is_regular,
		}
	end
	if #files == 0 then
		local hovered = cx.active.current.hovered
		if hovered then
			files[1] = {
				url = tostring(hovered.url),
				regular = hovered.url.spec.is_regular,
			}
		end
	end
	return files
end

local function encode_path(path)
	return (path:gsub("[^A-Za-z0-9%-._~/]", function(char)
		return string.format("%%%02X", string.byte(char))
	end))
end

local function copy_uri_list(files)
	local uris = {}
	for i, file in ipairs(files) do
		uris[i] = file.regular and "file://" .. encode_path(file.url) or file.url
	end

	local data = table.concat(uris, "\r\n") .. "\r\n"
	local child = Command("wl-copy"):arg({ "--type", "text/uri-list" }):stdin(Command.PIPED):spawn()
	if not child then
		ya.clipboard(data)
		return
	end

	local ok = child:write_all(data)
	if ok then
		ok = child:flush()
	end
	if ok then
		local status = child:wait()
		if status and status.success then
			return
		end
	else
		child:start_kill()
	end
	ya.clipboard(data)
end

local function entry()
	ya.emit("yank", {})

	local files = get_files()
	if #files > 0 then
		ya.async(function()
			copy_uri_list(files)
		end)
	end
end

return { entry = entry }
