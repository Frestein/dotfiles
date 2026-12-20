-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- delete-current-file.lua (Linux only)
-- Delete the current local file after confirmation.
--
-- Bindings:
--   script-binding delete_current_file/trash
--   script-binding delete_current_file/permanent

local utils = require("mp.utils")

local script_name = mp.get_script_name()
local pending = nil
local token_counter = 0

local native_keys = {
	{ key = "y", suffix = "yes", decision = "yes" },
	{ key = "Y", suffix = "yes-uppercase", decision = "yes" },
	{ key = "ENTER", suffix = "enter", decision = "yes" },
	{ key = "KP_ENTER", suffix = "kp-enter", decision = "yes" },
	{ key = "n", suffix = "no", decision = "no" },
	{ key = "N", suffix = "no-uppercase", decision = "no" },
	{ key = "ESC", suffix = "escape", decision = "no" },
}

local function run(args)
	local res = utils.subprocess({ args = args, playback_only = false })
	return res.status == 0
end

local function move_to_trash(path)
	local commands = {
		{ "gio", "trash", "--", path },
		{ "trash-put", "--", path },
	}
	for _, args in ipairs(commands) do
		if run(args) then
			return true
		end
	end
	return false
end

local function delete_request(request)
	if request.mode == "trash" then
		if move_to_trash(request.path) then
			return true, "Moved to trash: " .. request.path
		end
		return false, "Failed to move file to trash: " .. request.path
	end

	if run({ "rm", "--", request.path }) then
		return true, "Permanently deleted: " .. request.path
	end
	return false, "Failed to delete file: " .. request.path
end

local function advance_playlist_after_removal()
	local pos = mp.get_property_number("playlist-pos")
	local count = mp.get_property_number("playlist-count", 0)

	if not pos or pos < 0 then
		return
	end

	if count > 1 then
		local new_pos = (pos == count - 1) and (pos - 1) or (pos + 1)
		mp.set_property_number("playlist-pos", new_pos)
	end

	mp.commandv("playlist-remove", tostring(pos))
end

local function clear_pending()
	if not pending then
		return
	end

	if pending.timeout then
		pending.timeout:kill()
	end

	if pending.native_bindings then
		for _, name in ipairs(pending.native_bindings) do
			mp.remove_key_binding(name)
		end
		mp.osd_message("", 0)
	end

	pending = nil
end

local function resolve_confirmation(token, decision)
	if not pending or pending.token ~= token then
		return
	end

	local request = pending
	clear_pending()

	if decision ~= "yes" then
		mp.osd_message("Deletion cancelled", 2)
		return
	end

	if mp.get_property("path") ~= request.path then
		mp.osd_message("Current file changed; deletion cancelled", 3)
		return
	end

	local success, message = delete_request(request)
	if success then
		advance_playlist_after_removal()
		mp.osd_message(message, 3)
		mp.msg.info(message)
	else
		mp.osd_message(message, 4)
		mp.msg.error(message)
	end
end

local function add_native_binding(request, key, suffix, decision)
	local name = "delete-current-file-confirm-" .. suffix
	mp.add_forced_key_binding(key, name, function()
		resolve_confirmation(request.token, decision)
	end)
	table.insert(request.native_bindings, name)
end

local function show_native_confirmation(request)
	request.native_bindings = {}

	local question = "Delete permanently? This cannot be undone!"
	if request.mode == "trash" then
		question = "Move to trash?"
	end
	local prompt = question .. "\n" .. request.path .. "\n\n[y/Enter] Confirm    [Esc/n] Cancel"
	mp.osd_message(prompt, 60)

	for _, binding in ipairs(native_keys) do
		add_native_binding(request, binding.key, binding.suffix, binding.decision)
	end

	request.timeout = mp.add_timeout(60, function()
		if pending ~= request then
			return
		end
		clear_pending()
		mp.osd_message("Deletion cancelled: confirmation timed out", 3)
	end)
end

local function show_uosc_confirmation(request)
	local is_trash = request.mode == "trash"
	local function callback(decision)
		return { "script-message-to", script_name, "confirm", request.token, decision }
	end

	local menu = {
		type = "delete-current-file-confirm",
		title = is_trash and "Move to trash?" or "Delete permanently?",
		footnote = request.path,
		search_style = "disabled",
		selected_index = 2,
		items = {
			{
				title = is_trash and "Move to trash" or "Delete permanently",
				hint = not is_trash and "This cannot be undone" or nil,
				value = callback("yes"),
			},
			{ title = "Cancel", value = callback("no") },
		},
	}

	local _, err = mp.command_native({
		"script-message-to",
		"uosc",
		"open-menu",
		utils.format_json(menu),
	})
	return err == nil
end

local function get_current_local_path()
	local path = mp.get_property("path")
	if not path or path == "" then
		mp.osd_message("No file is playing", 2)
		return nil
	end

	if path == "-" or path:match("^[%a][%w+.-]*://") then
		mp.osd_message("Not a local file: " .. path, 3)
		return nil
	end

	return path
end

local function request_delete(mode)
	clear_pending()

	local path = get_current_local_path()
	if not path then
		return
	end

	token_counter = token_counter + 1
	pending = {
		mode = mode,
		path = path,
		token = tostring(token_counter),
	}

	if not show_uosc_confirmation(pending) then
		mp.msg.info("uosc is unavailable, using native confirmation")
		show_native_confirmation(pending)
	end
end

mp.add_key_binding(nil, "trash", function()
	request_delete("trash")
end)

mp.add_key_binding(nil, "permanent", function()
	request_delete("permanent")
end)

mp.register_script_message("confirm", function(token, decision)
	resolve_confirmation(token, decision)
end)
