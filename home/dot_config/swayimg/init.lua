-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- ============================================================================
-- General settings
-- ============================================================================
swayimg.mode = "viewer"
swayimg.set_window_size(1280, 720)
swayimg.overlay = false
swayimg.decoration = false
swayimg.dnd_button = "Shift-MouseRight"

-- Mirror key bindings for the Russian (ЙЦУКЕН) layout.
require("layout-bindings").install()

-- Signal handlers (SIGUSR1/SIGUSR2)
swayimg.viewer.on_signal("USR1", function()
	swayimg.viewer.reload()
end)
swayimg.viewer.on_signal("USR2", function()
	swayimg.viewer.open("next")
end)

-- ============================================================================
-- Image list
-- ============================================================================
swayimg.imagelist.order = "alpha"
swayimg.imagelist.reverse = false
swayimg.imagelist.recursive = false
swayimg.imagelist.adjacent = true
swayimg.imagelist.fsmon = true

-- ============================================================================
-- Font & text layer (global)
-- ============================================================================
swayimg.text.font = "monospace"
swayimg.text.size = 12
swayimg.text.color = 0xffebdbb2
swayimg.text.shadow = 0xd0000000
swayimg.text.background = 0x00000000
swayimg.text.padding = 10
swayimg.text.timeout = 5
local status_timeout = 3
swayimg.text.status_timeout = status_timeout
swayimg.text.visible = false

-- ============================================================================
-- Transparent image background
-- ============================================================================
local chessboard_size = 10
local chessboard_color1 = 0xffaaaaaa
local chessboard_color2 = 0xff555555
local white_background = false

local function apply_image_background()
	if white_background then
		swayimg.viewer.set_image_background(0xffffffff)
		swayimg.slideshow.set_image_background(0xffffffff)
	else
		swayimg.viewer.set_image_chessboard(chessboard_size, chessboard_color1, chessboard_color2)
		swayimg.slideshow.set_image_chessboard(chessboard_size, chessboard_color1, chessboard_color2)
	end
end

apply_image_background()

local function toggle_image_background()
	white_background = not white_background
	apply_image_background()
	swayimg.text.status = white_background and "Background: white" or "Background: chessboard"
end

-- ============================================================================
-- Viewer mode
-- ============================================================================
-- Background & transparency
swayimg.viewer.set_window_background(0xff282828)

-- Scale, position, antialiasing
swayimg.antialiasing = true

-- Force set scale mode on window resize (useful for tiling compositors)
swayimg.on_window_resize(function()
	local mode = swayimg.mode
	if mode == "viewer" then
		swayimg.viewer.set_fix_scale("optimal")
	elseif mode == "slideshow" then
		swayimg.slideshow.set_fix_scale("optimal")
	end
end)
swayimg.viewer.default_position = "center"
swayimg.viewer.loop = true
swayimg.viewer.history = 50
swayimg.viewer.preload = 25

-- Text overlay
swayimg.viewer.text = {
	topleft = {
		"{name}",
		"{format}",
		"{sizehr}",
		"{frame.width}x{frame.height}",
	},
	topright = {
		"{list.index}/{list.total}",
	},
	bottomleft = {
		"{scale}",
		"{frame.index}/{frame.total}",
	},
}

-- ============================================================================
-- Slideshow mode
-- ============================================================================
local slideshow_timeout = 5
local slideshow_paused = false

swayimg.slideshow.timeout = slideshow_timeout
swayimg.slideshow.set_window_background(0xff282828)
swayimg.slideshow.default_scale = "optimal"
swayimg.slideshow.default_position = "center"
swayimg.slideshow.loop = true
swayimg.slideshow.autopos = "center"
swayimg.slideshow.preload = 25
swayimg.slideshow.history = 50

-- Text overlay
swayimg.slideshow.text = {
	bottomright = {
		"{dir}",
	},
}

-- ============================================================================
-- Gallery mode
-- ============================================================================
swayimg.gallery.thumb_size = 200
swayimg.gallery.selected_scale = 1.15
swayimg.gallery.aspect = "fill"
swayimg.gallery.padding_size = 5
swayimg.gallery.selected_color = 0xff3c3836
swayimg.gallery.unselected_color = 0xff32302f
swayimg.gallery.border_color = 0xff928374
swayimg.gallery.border_size = 4
swayimg.gallery.window_color = 0xff282828
swayimg.gallery.cache = 100
swayimg.gallery.preload = true
swayimg.gallery.pstore = false

-- Text overlay
swayimg.gallery.text = {
	bottomright = {
		"{name}",
	},
}

-- ============================================================================
-- Key bindings – helper functions
-- ============================================================================
local viewer = swayimg.viewer

local function toggle_text()
	swayimg.text.visible = not swayimg.text.visible
end

local function toggle_antialiasing()
	swayimg.antialiasing = not swayimg.antialiasing
	swayimg.text.status = "Antialiasing: " .. (swayimg.antialiasing and "on" or "off")
end

-- Help
local help_timeout = 15

local viewer_help = table.concat({
	"F1  Show this help",
	"h/j/k/l  Previous/next image",
	"g/G  First/last image",
	"Space/Shift+Space  Next/previous image",
	"s  Slideshow    f  Fullscreen",
	"a  Antialiasing    b  Background",
	"n  Stop animation    t  Text",
	"r  Reload    Ctrl+d/Ctrl+Shift+d  Next/prev directory",
	"Shift+r  Random    o/O  Next/previous frame",
	"Return  Gallery",
	"[  Rotate CCW    ]  Rotate CW",
	"m/M  Flip vertical/horizontal",
	"w/W  Fit width/height",
	"z/Z  Fit/fill    0  Real size",
	"Backspace  Optimal    Alt+p  Center",
	"Alt+z  Keep scale    Alt+s  Optimal",
	"d/Delete  Trash    D/Shift+Delete  Delete (confirm)",
	"u  Restore last trashed",
	"q  Quit",
}, "\n")

local slideshow_help = table.concat({
	"F1  Show this help",
	"h/j/k/l  Previous/next image",
	"g/G  First/last image",
	"Space  Pause/resume",
	"s  Stop slideshow    f  Fullscreen",
	"a  Antialiasing    b  Background",
	"Ctrl+d/Ctrl+Shift+d  Next/prev directory    Shift+r  Random",
	"[  Rotate CCW    ]  Rotate CW",
	"m/M  Flip vertical/horizontal",
	"t  Text    Return  Viewer",
	"d/Delete  Trash    D/Shift+Delete  Delete (confirm)",
	"u  Restore last trashed",
	"q  Quit",
}, "\n")

local gallery_help = table.concat({
	"F1  Show this help",
	"h/j/k/l  Move selection",
	"g/G  First/last    PgUp/PgDn  Page",
	"Enter  Open    s  Slideshow",
	"f  Fullscreen    a  Antialiasing",
	"+/-  Thumbnail size    t  Text",
	"r  Reload",
	"d/Delete  Trash    D/Shift+Delete  Delete (confirm)",
	"u  Restore last trashed",
	"q  Quit",
}, "\n")

local function show_help(text)
	swayimg.text.status_timeout = help_timeout
	swayimg.text.status = text
	swayimg.text.status_timeout = status_timeout
end

local function step_left(dx)
	local pos = viewer.get_position()
	viewer.set_abs_position(pos.x + dx, pos.y)
end

local function step_right(dx)
	local pos = viewer.get_position()
	viewer.set_abs_position(pos.x - dx, pos.y)
end

local function step_up(dy)
	local pos = viewer.get_position()
	viewer.set_abs_position(pos.x, pos.y + dy)
end

local function step_down(dy)
	local pos = viewer.get_position()
	viewer.set_abs_position(pos.x, pos.y - dy)
end

local function step_frame(delta)
	local image = viewer.get_image()
	if not image or image.frames <= 1 then
		return
	end

	local frame = viewer.frame + delta
	if frame < 0 then
		frame = image.frames - 1
	elseif frame >= image.frames then
		frame = 0
	end
	viewer.frame = frame
end

local function zoom(amount)
	local scale = viewer.scale
	viewer.scale = scale + amount
end

local function shell_quote(value)
	return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function snapshot_trashed_lines()
	local lines = {}
	local pipe = io.popen("trash-list --files 2>/dev/null")
	if not pipe then
		return lines
	end
	for line in pipe:lines() do
		lines[line] = true
	end
	pipe:close()
	return lines
end

local function find_new_trashed_file(before, path)
	local pipe = io.popen("trash-list --files 2>/dev/null")
	if not pipe then
		return nil
	end
	for line in pipe:lines() do
		if not before[line] and line:sub(21, 20 + #path) == path and line:sub(21 + #path, 24 + #path) == " -> " then
			local trashed_file = line:sub(25 + #path)
			pipe:close()
			return trashed_file
		end
	end
	pipe:close()
	return nil
end

local function delete_current_image(mode, permanent)
	local image = mode.get_image()
	if not image then
		return
	end

	local before = not permanent and snapshot_trashed_lines() or nil

	if permanent then
		local ok, err = os.remove(image.path)
		if not ok then
			swayimg.text.status = "Delete failed: " .. tostring(err)
			return
		end
	else
		local ok, _, code = os.execute("trash-put -- " .. shell_quote(image.path))
		if ok ~= true and ok ~= 0 then
			swayimg.text.status = "Delete failed: trash-put exited with code " .. tostring(code or "unknown")
			return
		end
	end

	swayimg.imagelist.remove(image.path)

	local trashed_file = nil
	if not permanent then
		trashed_file = find_new_trashed_file(before, image.path)
	end
	return image.path, trashed_file
end

local trash_stack = {}

local delete_confirmation_timeout = 5
local delete_generation = 0
local pending_delete = nil

local function request_delete_confirmation(mode, permanent)
	local image = mode.get_image()
	if not image then
		pending_delete = nil
		return
	end

	if
		pending_delete
		and pending_delete.mode == mode
		and pending_delete.path == image.path
		and pending_delete.permanent == permanent
	then
		pending_delete = nil
		delete_generation = delete_generation + 1
		local deleted_path, trashed_file = delete_current_image(mode, permanent)
		if deleted_path and not permanent then
			trash_stack[#trash_stack + 1] = {
				path = deleted_path,
				trashed_file = trashed_file,
			}
		end
		return
	end

	delete_generation = delete_generation + 1
	local generation = delete_generation
	pending_delete = {
		mode = mode,
		path = image.path,
		permanent = permanent,
	}

	swayimg.text.status_timeout = delete_confirmation_timeout
	swayimg.text.status = "Press again to " .. (permanent and "permanently delete " or "trash ") .. image.path
	swayimg.text.status_timeout = status_timeout

	swayimg.defer(delete_confirmation_timeout, function()
		if delete_generation == generation then
			pending_delete = nil
		end
	end)
end

local function bind_delete(mode, key, permanent)
	mode.on_key(key, function()
		request_delete_confirmation(mode, permanent)
	end)
end

local function path_exists(path)
	local quoted = shell_quote(path)
	local ok = os.execute("test -e " .. quoted .. " || test -L " .. quoted)
	return ok == true or ok == 0
end

local function restore_via_trash_cli(path)
	local count = 0
	local pipe = io.popen("trash-list 2>/dev/null")
	if pipe then
		for line in pipe:lines() do
			if line:sub(21) == path then
				count = count + 1
			end
		end
		pipe:close()
	end
	if count == 0 then
		return false
	end

	local command =
		string.format("printf '%d\n' | trash-restore --sort date %s >/dev/null 2>&1", count - 1, shell_quote(path))
	os.execute(command)
	return path_exists(path)
end

local function restore_last_trashed()
	local entry = trash_stack[#trash_stack]
	if not entry then
		swayimg.text.status = "Trash restore stack is empty"
		return
	end

	local path = entry.path
	if path_exists(path) then
		swayimg.text.status = "Restore failed: destination exists: " .. path
		return
	end

	local restored = false
	if entry.trashed_file and entry.trashed_file ~= "" then
		if not path_exists(entry.trashed_file) then
			swayimg.text.status = "Restore failed: trashed file missing: " .. entry.trashed_file
			return
		end

		local dir, name = entry.trashed_file:match("^(.*)/files/([^/]+)$")
		local ok, err = os.rename(entry.trashed_file, path)
		if not ok then
			swayimg.text.status = "Restore failed: " .. tostring(err)
			return
		end
		if dir and name then
			os.remove(dir .. "/info/" .. name .. ".trashinfo")
		end
		restored = true
	else
		restored = restore_via_trash_cli(path)
	end

	if restored then
		table.remove(trash_stack)
		swayimg.text.status = "Restored: " .. path
	else
		swayimg.text.status = "Restore failed: " .. path
	end
end

local function bind_restore(mode)
	mode.on_key("u", restore_last_trashed)
end

local function start_slideshow()
	slideshow_paused = false
	swayimg.slideshow.timeout = slideshow_timeout
	swayimg.mode = "slideshow"
	swayimg.text.status = "Slide show started"
end

local function stop_slideshow()
	slideshow_paused = false
	swayimg.slideshow.timeout = slideshow_timeout
	swayimg.mode = "viewer"
	swayimg.text.status = "Slide show stopped"
end

local function restart_slideshow_timer()
	local image = swayimg.slideshow.get_image()
	if not image then
		return
	end

	local frame = swayimg.slideshow.frame
	local scale = swayimg.slideshow.scale
	local position = swayimg.slideshow.get_position()
	local animation = swayimg.slideshow.animation

	if swayimg.slideshow.open("next") then
		swayimg.slideshow.open("prev")
	else
		swayimg.slideshow.reload()
	end

	swayimg.slideshow.frame = frame
	swayimg.slideshow.scale = scale
	swayimg.slideshow.set_abs_position(position.x, position.y)
	swayimg.slideshow.animation = animation
end

local function toggle_slideshow_pause()
	slideshow_paused = not slideshow_paused
	swayimg.slideshow.timeout = slideshow_paused and 0 or slideshow_timeout
	restart_slideshow_timer()
	swayimg.text.status = slideshow_paused and "Slide show paused" or "Slide show resumed"
end

local function bind_open(mode, key, direction)
	mode.on_key(key, function()
		mode.open(direction)
	end)
end

local function bind_select(mode, key, direction)
	mode.on_key(key, function()
		mode.select(direction)
	end)
end

-- ============================================================================
-- Viewer mode key bindings
-- ============================================================================

-- Navigation
local viewer_nav_bindings = {
	Home = "first",
	End = "last",
	g = "first",
	["Shift+g"] = "last",
	Prior = "prev",
	Next = "next",
	h = "prev",
	j = "next",
	k = "prev",
	l = "next",
	["Shift+Space"] = "prev",
	Space = "next",
	["Shift+r"] = "random",
	["Ctrl+Shift+d"] = "prev_dir",
	["Ctrl+d"] = "next_dir",
}

for key, direction in pairs(viewer_nav_bindings) do
	bind_open(viewer, key, direction)
end
viewer.on_key("Shift+o", function()
	step_frame(-1)
end)
viewer.on_key("o", function()
	step_frame(1)
end)

-- Special actions
viewer.on_key("s", function()
	start_slideshow()
end)
viewer.on_key("n", function()
	viewer.animation = false
	swayimg.text.status = "Animation stopped"
end)
viewer.on_key("f", function()
	swayimg.fullscreen = not swayimg.fullscreen
end)
viewer.on_key("t", toggle_text)
viewer.on_key("F1", function()
	show_help(viewer_help)
end)
viewer.on_key("Return", function()
	swayimg.mode = "gallery"
end)

-- Movement & zoom
viewer.on_key("Left", function()
	step_left(10)
end)
viewer.on_key("Right", function()
	step_right(10)
end)
viewer.on_key("Up", function()
	step_up(10)
end)
viewer.on_key("Down", function()
	step_down(10)
end)
viewer.on_key("Equal", function()
	zoom(0.1)
end)
viewer.on_key("Plus", function()
	zoom(0.1)
end)
viewer.on_key("Minus", function()
	zoom(-0.1)
end)
viewer.on_key("w", function()
	viewer.set_fix_scale("width")
end)
viewer.on_key("Shift+w", function()
	viewer.set_fix_scale("height")
end)
viewer.on_key("z", function()
	viewer.set_fix_scale("fit")
end)
viewer.on_key("Shift+z", function()
	viewer.set_fix_scale("fill")
end)
viewer.on_key("0", function()
	viewer.set_fix_scale("real")
end)
viewer.on_key("BackSpace", function()
	viewer.set_fix_scale("optimal")
end)
viewer.on_key("Alt+z", function()
	viewer.set_fix_scale("keep")
end)
viewer.on_key("Alt+s", function()
	viewer.set_fix_scale("optimal")
end)
viewer.on_key("Alt+p", function()
	viewer.set_fix_position("center")
end)

-- Transformations
viewer.on_key("bracketleft", function()
	viewer.rotate(270)
end)
viewer.on_key("bracketright", function()
	viewer.rotate(90)
end)
viewer.on_key("m", function()
	viewer.flip_vertical()
end)
viewer.on_key("Shift+m", function()
	viewer.flip_horizontal()
end)

-- Misc
viewer.on_key("a", toggle_antialiasing)
viewer.on_key("b", function()
	toggle_image_background()
end)
viewer.on_key("r", function()
	viewer.reload()
end)
bind_delete(viewer, "d", false)
bind_delete(viewer, "Shift+d", true)
bind_delete(viewer, "Delete", false)
bind_delete(viewer, "Shift+Delete", true)
bind_restore(viewer)
viewer.on_key("q", function()
	swayimg.exit()
end)

-- Mouse bindings
-- Sign conventions follow swayimg: vertical < 0 means scrolling up,
-- horizontal > 0 means scrolling right.
viewer.on_scroll(function(kmods, horizontal, vertical)
	if kmods == "Ctrl" then
		if vertical < 0 then
			zoom(0.1)
		elseif vertical > 0 then
			zoom(-0.1)
		end
	elseif kmods == "Alt" then
		if vertical < 0 then
			step_frame(-1)
		elseif vertical > 0 then
			step_frame(1)
		end
	elseif kmods == "Shift" then
		if horizontal < 0 then
			step_left(5)
		elseif horizontal > 0 then
			step_right(5)
		elseif vertical < 0 then
			step_up(5)
		elseif vertical > 0 then
			step_down(5)
		end
	else
		if horizontal < 0 then
			step_right(5)
		elseif horizontal > 0 then
			step_left(5)
		elseif vertical < 0 then
			viewer.open("prev")
		elseif vertical > 0 then
			viewer.open("next")
		end
	end
end)
viewer.on_mouse("MouseSide", function()
	viewer.open("prev")
end)
viewer.on_mouse("MouseExtra", function()
	viewer.open("next")
end)
viewer.on_mouse("MouseRight", function()
	swayimg.mode = "gallery"
end)

-- ============================================================================
-- Slideshow mode key bindings
-- ============================================================================
local slideshow = swayimg.slideshow

local slideshow_nav_bindings = {
	Home = "first",
	End = "last",
	g = "first",
	["Shift+g"] = "last",
	Prior = "prev",
	Next = "next",
	Left = "prev",
	Right = "next",
	Up = "prev",
	Down = "next",
	h = "prev",
	j = "next",
	k = "prev",
	l = "next",
	["Shift+r"] = "random",
	["Ctrl+Shift+d"] = "prev_dir",
	["Ctrl+d"] = "next_dir",
}

for key, direction in pairs(slideshow_nav_bindings) do
	bind_open(slideshow, key, direction)
end
slideshow.on_key("Space", function()
	toggle_slideshow_pause()
end)
slideshow.on_key("s", function()
	stop_slideshow()
end)
slideshow.on_key("f", function()
	swayimg.fullscreen = not swayimg.fullscreen
end)
slideshow.on_key("a", toggle_antialiasing)
slideshow.on_key("b", function()
	toggle_image_background()
end)

-- Transformations
slideshow.on_key("bracketleft", function()
	slideshow.rotate(270)
end)
slideshow.on_key("bracketright", function()
	slideshow.rotate(90)
end)
slideshow.on_key("m", function()
	slideshow.flip_vertical()
end)
slideshow.on_key("Shift+m", function()
	slideshow.flip_horizontal()
end)

-- Text layer
slideshow.on_key("t", toggle_text)
slideshow.on_key("F1", function()
	show_help(slideshow_help)
end)

bind_delete(slideshow, "d", false)
bind_delete(slideshow, "Shift+d", true)
bind_delete(slideshow, "Delete", false)
bind_delete(slideshow, "Shift+Delete", true)
bind_restore(slideshow)
slideshow.on_key("Return", function()
	swayimg.mode = "viewer"
end)
slideshow.on_key("q", function()
	swayimg.exit()
end)
slideshow.on_mouse("MouseRight", function()
	swayimg.mode = "gallery"
end)

-- ============================================================================
-- Gallery mode key bindings
-- ============================================================================
local gallery = swayimg.gallery

local function change_thumbnail_size(delta)
	gallery.thumb_size = math.max(10, gallery.thumb_size + delta)
end

local gallery_nav_bindings = {
	Home = "first",
	End = "last",
	g = "first",
	["Shift+g"] = "last",
	Left = "left",
	Right = "right",
	Up = "up",
	Down = "down",
	h = "left",
	j = "down",
	k = "up",
	l = "right",
	Prior = "pgup",
	Next = "pgdown",
}

for key, direction in pairs(gallery_nav_bindings) do
	bind_select(gallery, key, direction)
end
gallery.on_key("s", function()
	start_slideshow()
end)
gallery.on_key("f", function()
	swayimg.fullscreen = not swayimg.fullscreen
end)
gallery.on_key("Return", function()
	swayimg.mode = "viewer"
end)
gallery.on_key("a", toggle_antialiasing)

-- Text layer
gallery.on_key("t", toggle_text)

gallery.on_key("F1", function()
	show_help(gallery_help)
end)

gallery.on_key("r", function()
	gallery.reload()
end)
gallery.on_key("Equal", function()
	change_thumbnail_size(20)
end)
gallery.on_key("Plus", function()
	change_thumbnail_size(20)
end)
gallery.on_key("Minus", function()
	change_thumbnail_size(-20)
end)
bind_delete(gallery, "d", false)
bind_delete(gallery, "Shift+d", true)
bind_delete(gallery, "Delete", false)
bind_delete(gallery, "Shift+Delete", true)
bind_restore(gallery)
gallery.on_key("q", function()
	swayimg.exit()
end)

-- Mouse bindings for gallery
gallery.on_scroll(function(kmods, horizontal, vertical)
	if kmods == "Ctrl" then
		if vertical < 0 then
			change_thumbnail_size(20)
		elseif vertical > 0 then
			change_thumbnail_size(-20)
		end
	elseif horizontal < 0 then
		gallery.select("left")
	elseif horizontal > 0 then
		gallery.select("right")
	elseif vertical < 0 then
		gallery.select("up")
	elseif vertical > 0 then
		gallery.select("down")
	end
end)
gallery.on_mouse("MouseRight", function()
	swayimg.mode = "viewer"
end)
