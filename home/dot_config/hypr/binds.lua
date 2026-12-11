-- All keybindings and submap definitions

local paths = require "lib.paths"

-- ===========================================================================
-- Helper functions
-- ===========================================================================

-- Reset submap, then run the given dispatcher
---@param dispatcher function|table   # a plain function or any hl.dsp.* dispatcher
local function reset_then(dispatcher)
	return function()
		hl.dispatch(hl.dsp.submap "reset")
		hl.dispatch(dispatcher)
	end
end

-- systemctl --user helper
---@param subcmd string   # systemctl subcommand (e.g., "reload waybar")
---@return string         # Full systemctl --user command
local function scu(subcmd)
	return "systemctl --user " .. subcmd
end

-- Helper to build uwsm app commands
---@param cmd string   # Command to run under uwsm
---@return string      # Full uwsm command
local function uwsm_app(cmd)
	return "uwsm app -- " .. cmd
end

local emacs = "emacsclient -nc"

---@param expr string        # Emacs Lisp expression (without outer quotes)
---@param extra string|nil   # Optional extra arguments (e.g., --frame-parameters=...)
---@return string            # Full emacsclient command
local function emacs_cmd(expr, extra)
	local cmd = emacs .. ' -e "' .. expr .. '"'
	if extra then
		cmd = cmd .. " " .. extra
	end
	return cmd
end

---@param expr string  # Emacs Lisp expression (without outer quotes)
---@return string      # emacsclient command that reuses the current Emacs frame
local function emacs_eval(expr)
	return 'emacsclient -e "' .. expr .. '"'
end

-- Close active special workspace if any; returns true if closed
local function close_special()
	local sp = hl.get_active_special_workspace()
	if not sp then
		return false
	end
	local name = sp.name:match "^special:(.+)$" or sp.name
	hl.dispatch(hl.dsp.workspace.toggle_special(name))
	return true
end

-- Sets english layout
local set_layout_en = "hyprctl switchxkblayout kanata 0"

-- Prefix a command with the layout switch and wrap it in a subshell, so
-- dmenu launchers always start on the english layout.
local function with_en_layout(cmd)
	return "(" .. set_layout_en .. " && " .. cmd .. ")"
end

-- ===========================================================================
-- Variables
-- ===========================================================================

-- Apps
local browser = uwsm_app(os.getenv "BROWSER" or "qutebrowser")
local discord = uwsm_app 'goofcord --password-store="gnome-libsecret"'
local telegram = uwsm_app "AyuGram"
local youtube_music = uwsm_app "youtube-music --enable-features=WebRTCPipeWireCapturer --ozone-platform-hint=auto"

-- Emacs
local emacs_agenda = emacs_cmd '(org-agenda nil \\"d\\")'
local emacs_capture = emacs_cmd('(org-capture nil \\"t\\")', '--frame-parameters="((name . \\"emacs-capture\\"))"')
local emacs_eshell = emacs_cmd '(eshell \\"γνῶθι σεαυτόν\\")'
local emacs_elfeed = emacs_cmd "(fr/elfeed-open-and-update)"
local emacs_telega = emacs_cmd "(telega)"
local emacs_trashed = emacs_cmd "(trashed)"
local emacs_ibuffer = emacs_cmd "(ibuffer)"
local emacs_scratch = emacs_cmd "(scratch-buffer)"
local emacs_dired = emacs_cmd "(dired-jump)"
local emacs_ghostel = emacs_cmd "(ghostel-new)"
local emacs_pass = emacs_cmd "(pass)"
local emacs_mu4e = emacs_cmd "(=mu4e)"

-- Terminal
local term = "footclient"
local term_calc = "footclient -T 'footclient-center-half-float-calc' qalc"
local term_top = "footclient -T 'footclient-center-half-float-top' btm -b --hide_avg_cpu"
local term_yazi = "footclient -T 'footclient-center-half-float-yazi' yazi"
local term_youtube = "footclient -T 'footclient-center-half-float-yt' yt-x"

-- Dmenu
local dmenu_launcher = "fuzzel -p ' ' -l 15"
local dmenu_clipboard = "cliphist-fuzzel-img"
local dmenu_pass = "gopass-menu"
local dmenu_files = "dmenu_extended_run --no-settings"
local dmenu_launch_as_root = paths.scripts_path .. "/fuzzel/launch-as-root.sh"
local dmenu_switch_window = paths.scripts_path .. "/fuzzel/switch-window.sh"

-- Bar
-- stylua: ignore
local bar_toggle_auto_hide = scu("is-active --quiet waybar-auto-hide")
	.. " && " .. scu("stop waybar-auto-hide")
	.. " || " .. scu("start waybar-auto-hide")
local bar_toggle_visibility = paths.scripts_path .. "/toggle-waybar-visibility.sh"
local bar_lock_visibility = paths.scripts_path .. "/toggle-waybar-lock.sh"
local bar_reload_config = scu "reload waybar"
local bar_restart_service = scu "restart waybar"

-- Hyprland scripts
local colorpicker = paths.scripts_path .. "/colorpicker.sh"
local kill_active = require "scripts.kill_active"
local move_focus = require "scripts.smart_focus"
local toggle_monocle = require "scripts.toggle_monocle"
local zoom = require "scripts.zoom"

-- ===========================================================================
-- Binds
-- ===========================================================================

-- Apps
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(term))
hl.bind("XF86HomePage", hl.dsp.exec_cmd(browser))
hl.bind("SHIFT + XF86HomePage", hl.dsp.exec_cmd "firefox")
hl.bind("SUPER + Q", hl.dsp.exec_cmd(browser))
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd "firefox")

-- Editor
hl.bind("SUPER + E", hl.dsp.submap "editor")
hl.define_submap("editor", "reset", function()
	hl.bind("E", hl.dsp.exec_cmd(emacs))
	hl.bind("SHIFT + E", hl.dsp.exec_cmd(emacs_eshell))
	hl.bind("A", hl.dsp.exec_cmd(emacs_agenda))
	hl.bind("C", hl.dsp.exec_cmd(emacs_capture))
	hl.bind("N", hl.dsp.exec_cmd(emacs_elfeed))
	hl.bind("T", hl.dsp.exec_cmd(emacs_telega))
	hl.bind("SHIFT + T", hl.dsp.exec_cmd(emacs_trashed))
	hl.bind("I", hl.dsp.exec_cmd(emacs_ibuffer))
	hl.bind("RETURN", hl.dsp.exec_cmd(emacs_scratch))
	hl.bind("F", hl.dsp.exec_cmd(emacs_dired))
	hl.bind("S", hl.dsp.exec_cmd(emacs_ghostel))
	-- Pomm
	hl.bind("P", hl.dsp.submap "pomodoro")
	hl.bind("SHIFT + P", hl.dsp.submap "third-time")
	hl.bind("G", hl.dsp.exec_cmd(emacs_pass))
	hl.bind("M", hl.dsp.exec_cmd(emacs_mu4e))
	hl.bind("R", hl.dsp.exec_cmd(scu "reload emacs.service"))
	hl.bind("SHIFT + R", hl.dsp.exec_cmd(scu "restart emacs.service"))

	hl.define_submap("pomodoro", "reset", function()
		hl.bind("S", hl.dsp.exec_cmd(emacs_eval "(pomm-start)"))
		hl.bind("SHIFT + S", hl.dsp.exec_cmd(emacs_eval "(pomm-stop)"))
		hl.bind("P", hl.dsp.exec_cmd(emacs_eval "(pomm-pause)"))
		hl.bind("O", hl.dsp.exec_cmd(emacs_cmd "(pomm)"))
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.define_submap("third-time", "reset", function()
		hl.bind("S", hl.dsp.exec_cmd(emacs_eval "(pomm-third-time-start)"))
		hl.bind("SHIFT + S", hl.dsp.exec_cmd(emacs_cmd "(pomm-third-time-stop)"))
		hl.bind("T", hl.dsp.exec_cmd(emacs_eval "(pomm-third-time-switch)"))
		hl.bind("O", hl.dsp.exec_cmd(emacs_cmd "(pomm-third-time)"))
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Scratchpad
hl.bind("XF86Explorer", hl.dsp.workspace.toggle_special "yazi")
hl.bind("XF86Tools", hl.dsp.workspace.toggle_special "music")
hl.bind("XF86Calculator", hl.dsp.workspace.toggle_special "calc")

hl.bind("SUPER + S", hl.dsp.submap "scratchpad")
hl.define_submap("scratchpad", "reset", function()
	hl.bind("R", hl.dsp.workspace.toggle_special "music")
	hl.bind("T", hl.dsp.workspace.toggle_special "telega")
	hl.bind("SHIFT + T", hl.dsp.workspace.toggle_special "telegram")
	hl.bind("D", hl.dsp.workspace.toggle_special "discord")
	hl.bind("N", hl.dsp.workspace.toggle_special "elfeed")
	hl.bind("Y", hl.dsp.workspace.toggle_special "youtube")
	hl.bind("F", hl.dsp.workspace.toggle_special "yazi")
	hl.bind("A", hl.dsp.workspace.toggle_special "agenda")
	hl.bind("S", hl.dsp.workspace.toggle_special "scratch")
	hl.bind("C", hl.dsp.workspace.toggle_special "calc")
	hl.bind("SHIFT + B", hl.dsp.workspace.toggle_special "top")
	hl.bind("M", hl.dsp.workspace.toggle_special "mu4e")
	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Auto start apps when an empty special workspace is created
local special_autostart = {
	["special:music"] = youtube_music,
	["special:telega"] = emacs_telega,
	["special:telegram"] = telegram,
	["special:discord"] = discord,
	["special:elfeed"] = emacs_elfeed,
	["special:youtube"] = term_youtube,
	["special:yazi"] = term_yazi,
	["special:agenda"] = emacs_agenda,
	["special:scratch"] = emacs_scratch,
	["special:calc"] = term_calc,
	["special:top"] = term_top,
	["special:mu4e"] = emacs_mu4e,
}

hl.on("workspace.created", function(ws)
	if not ws.is_empty then
		return
	end

	local cmd = special_autostart[ws.name]
	if cmd then
		hl.dispatch(hl.dsp.exec_cmd(cmd))
	end
end)

-- Applets
hl.bind("CTRL + F1", hl.dsp.exec_cmd("pkill fuzzel || " .. with_en_layout(dmenu_launcher)))
hl.bind("SUPER + X", hl.dsp.exec_cmd("pkill fuzzel || " .. with_en_layout(dmenu_clipboard)))

hl.bind("SUPER + A", hl.dsp.submap "applets")
hl.define_submap("applets", function()
	hl.bind("Z", reset_then(hl.dsp.exec_cmd(with_en_layout(dmenu_pass))))
	hl.bind("F", reset_then(hl.dsp.exec_cmd(with_en_layout(dmenu_files))))
	hl.bind("R", reset_then(hl.dsp.exec_cmd(with_en_layout(dmenu_launch_as_root))))
	hl.bind("W", reset_then(hl.dsp.exec_cmd(with_en_layout(dmenu_switch_window))))
	hl.bind("Q", reset_then(hl.dsp.exec_cmd(with_en_layout "sessionctl --dmenu")))
	hl.bind("B", reset_then(hl.dsp.exec_cmd "brightnessctl --dmenu"))
	hl.bind("T", reset_then(hl.dsp.exec_cmd(with_en_layout "timerctl --menu")))
	hl.bind(
		"S",
		reset_then(
			hl.dsp.exec_cmd "pwmenu -l custom --launcher-command \"fuzzel -d --minimal-lines -w 58 -p 'PipeWire ' --placeholder 'Choose...'\""
		)
	)
	hl.bind(
		"SHIFT + S",
		reset_then(
			hl.dsp.exec_cmd 'uuctl fuzzel --dmenu -w 100 -p "Select Service " --placeholder "Search..." --minimal-lines'
		)
	)

	-- Emoji
	hl.bind("E", hl.dsp.submap "emoji")
	hl.define_submap("emoji", "reset", function()
		hl.bind("E", hl.dsp.exec_cmd(with_en_layout 'emojictl "Emoji " emoji'))
		hl.bind("N", hl.dsp.exec_cmd(with_en_layout 'emojictl "Nerd " nerd_font'))
		hl.bind("M", hl.dsp.exec_cmd(with_en_layout 'emojictl "Math " math'))
		hl.bind("W", hl.dsp.exec_cmd(with_en_layout 'emojictl "Writer " latin-1_supplement math'))
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Hyprland
hl.bind("SUPER + D", hl.dsp.submap "hyprland")
hl.define_submap("hyprland", function()
	hl.bind("M", reset_then(toggle_monocle))

	-- Session
	hl.bind("S", hl.dsp.submap "session")
	hl.define_submap("session", "reset", function()
		hl.bind("Q", hl.dsp.exec_cmd "sessionctl --shutdown --confirm", { locked = true })
		hl.bind("R", hl.dsp.exec_cmd "sessionctl --reboot --confirm", { locked = true })
		hl.bind("L", hl.dsp.exec_cmd "sessionctl --lock")
		hl.bind("SHIFT + L", hl.dsp.exec_cmd "sessionctl --logout --confirm", { locked = true })
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	-- Bar
	hl.bind("B", hl.dsp.submap "bar")
	hl.define_submap("bar", "reset", function()
		hl.bind("A", hl.dsp.exec_cmd(bar_toggle_auto_hide))
		hl.bind("T", hl.dsp.exec_cmd(bar_toggle_visibility))
		hl.bind("SHIFT + T", hl.dsp.exec_cmd(bar_lock_visibility))
		hl.bind("R", hl.dsp.exec_cmd(bar_reload_config))
		hl.bind("SHIFT + R", hl.dsp.exec_cmd(bar_restart_service))
		hl.bind("L", hl.dsp.exec_cmd(bar_lock_visibility))
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	-- Wallpaper
	hl.bind("W", hl.dsp.submap "wallpaper")
	hl.define_submap("wallpaper", function()
		hl.bind("R", hl.dsp.exec_cmd "waypaper --random")
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Window Management
hl.bind("SUPER + F", hl.dsp.window.fullscreen { action = "toggle" })
hl.bind("SUPER + C", kill_active)

-- Mouse binds
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true }) -- Drag and move window
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true }) -- Drag and resize window

-- "Smart" move focus
hl.bind("SUPER + H", function()
	move_focus "l"
end)
hl.bind("SUPER + J", function()
	move_focus "d"
end)
hl.bind("SUPER + K", function()
	move_focus "u"
end)
hl.bind("SUPER + L", function()
	move_focus "r"
end)

hl.bind("SUPER + W", hl.dsp.submap "window/workspace")

hl.define_submap("window/workspace", function()
	-- Prev/Next Workspace
	hl.bind("Q", hl.dsp.focus { workspace = "-1" })
	hl.bind("E", hl.dsp.focus { workspace = "+1" })

	-- Workspace Switching
	for i = 1, 10 do
		local key = i == 10 and "0" or tostring(i)
		local ws = i == 10 and "10" or tostring(i)
		hl.bind(key, function()
			hl.dispatch(hl.dsp.submap "reset")
			close_special()
			hl.dispatch(hl.dsp.focus { workspace = ws })
		end)
		hl.bind("SHIFT + " .. key, reset_then(hl.dsp.window.move { workspace = ws }))
	end

	-- Split, Float
	hl.bind("F", reset_then(hl.dsp.window.float { action = "toggle" }))
	hl.bind("S", reset_then(hl.dsp.layout "togglesplit"))

	-- Move Window
	hl.bind("H", hl.dsp.window.move { direction = "l" })
	hl.bind("J", hl.dsp.window.move { direction = "d" })
	hl.bind("K", hl.dsp.window.move { direction = "u" })
	hl.bind("L", hl.dsp.window.move { direction = "r" })

	-- Resize Active Window
	hl.bind("R", hl.dsp.submap "resize")
	hl.define_submap("resize", function()
		hl.bind("H", hl.dsp.window.resize { x = -50, y = 0, relative = true }, { repeating = true })
		hl.bind("J", hl.dsp.window.resize { x = 0, y = 50, relative = true }, { repeating = true })
		hl.bind("K", hl.dsp.window.resize { x = 0, y = -50, relative = true }, { repeating = true })
		hl.bind("L", hl.dsp.window.resize { x = 50, y = 0, relative = true }, { repeating = true })
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	-- Move Active Window
	hl.bind("SUPER + SHIFT + H", hl.dsp.window.move { x = -50, y = 0, relative = true }, { repeating = true })
	hl.bind("SUPER + SHIFT + K", hl.dsp.window.move { x = 0, y = -50, relative = true }, { repeating = true })
	hl.bind("SUPER + SHIFT + J", hl.dsp.window.move { x = 0, y = 50, relative = true }, { repeating = true })
	hl.bind("SUPER + SHIFT + L", hl.dsp.window.move { x = 50, y = 0, relative = true }, { repeating = true })

	-- Kill Active Window
	hl.bind("C", reset_then(hl.dsp.window.close { window = "active" }))

	-- Group Management
	hl.bind("G", hl.dsp.submap "group")
	hl.define_submap("group", function()
		hl.bind("T", hl.dsp.group.toggle())
		hl.bind("SHIFT + T", hl.dsp.group.lock { action = "toggle" })
		hl.bind("H", hl.dsp.group.prev(), { repeating = true })
		hl.bind("J", hl.dsp.group.next(), { repeating = true })
		hl.bind("K", hl.dsp.group.prev(), { repeating = true })
		hl.bind("L", hl.dsp.group.next(), { repeating = true })
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Workspace Management
-- -- Workspace Switching
for i = 1, 10 do
	local key = i == 10 and "0" or tostring(i)
	local ws = i == 10 and "10" or tostring(i)
	hl.bind("SUPER + " .. key, function()
		close_special()
		hl.dispatch(hl.dsp.focus { workspace = ws })
	end)
	hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move { workspace = ws })
end

-- -- Prev/Next Workspace
hl.bind("SUPER + SHIFT + H", hl.dsp.focus { workspace = "-1" })
hl.bind("SUPER + SHIFT + J", hl.dsp.focus { workspace = "-1" })
hl.bind("SUPER + SHIFT + K", hl.dsp.focus { workspace = "+1" })
hl.bind("SUPER + SHIFT + L", hl.dsp.focus { workspace = "+1" })

-- -- Alt-Tab
hl.bind("ALT + TAB", function()
	if not close_special() then
		hl.dispatch(hl.dsp.focus { workspace = "previous" })
	end
end)

-- Mouse Manipulations
-- -- Workspaces
hl.bind("ALT + mouse_up", function()
	close_special()
	hl.dispatch(hl.dsp.focus { workspace = "e+1" })
end)
hl.bind("ALT + mouse_down", function()
	close_special()
	hl.dispatch(hl.dsp.focus { workspace = "e-1" })
end)

-- -- Groups
hl.bind("ALT + SHIFT + mouse_down", hl.dsp.group.prev())
hl.bind("ALT + SHIFT + mouse_up", hl.dsp.group.next())

-- MPRIS
hl.bind("XF86AudioNext", hl.dsp.exec_cmd "playerctl next", { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd "playerctl previous", { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd "playerctl play-pause", { locked = true })
hl.bind("XF86AudioStop", hl.dsp.exec_cmd "playerctl stop", { locked = true })

hl.bind("ALT + mouse:276", hl.dsp.exec_cmd "playerctl next", { locked = true })
hl.bind("ALT + mouse:275", hl.dsp.exec_cmd "playerctl previous", { locked = true })
hl.bind("CTRL + mouse:276", hl.dsp.exec_cmd "playerctl play-pause", { locked = true })
hl.bind("CTRL + mouse:275", hl.dsp.exec_cmd "playerctl stop", { locked = true })

-- PipeWire
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd "volctl --inc", { repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd "volctl --dec", { repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd "volctl --toggle", { locked = true })

-- JamesDSP
hl.bind("SUPER + V", hl.dsp.submap "jamesdsp")
hl.define_submap("jamesdsp", "reset", function()
	hl.bind("T", hl.dsp.exec_cmd "jamesdspctl --toggle")
	hl.bind("S", hl.dsp.exec_cmd "jamesdspctl --state")
	hl.bind("C", hl.dsp.exec_cmd "jamesdspctl --choose-preset")
	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Brightness
hl.bind("SUPER + ALT + H", hl.dsp.exec_cmd "brightnessctl --inc", { repeating = true })
hl.bind("SUPER + ALT + G", hl.dsp.exec_cmd "brightnessctl --dec", { repeating = true })

-- Bluelight
hl.bind("SUPER + ALT + B", hl.dsp.exec_cmd "toggle-bluelight -n", { locked = true })

-- Colorpicker
hl.bind("SUPER + P", hl.dsp.exec_cmd(colorpicker))

-- Screencapture
hl.bind("SUPER + R", hl.dsp.submap "record")
hl.define_submap("record", "reset", function()
	hl.bind("O", hl.dsp.exec_cmd "gsr-ui-cli toggle-show")
	hl.bind("P", hl.dsp.exec_cmd "gsr-ui-cli toggle-pause")
	hl.bind("CTRL + S", hl.dsp.exec_cmd "gsr-ui-cli replay-save")
	hl.bind("R", hl.dsp.exec_cmd "gsr-ui-cli toggle-record")
	hl.bind("SHIFT + R", hl.dsp.exec_cmd "gsr-ui-cli toggle-replay")
	hl.bind("S", hl.dsp.exec_cmd "gsr-ui-cli toggle-stream")
	hl.bind("F1", hl.dsp.exec_cmd "gsr-ui-cli toggle-show")
	hl.bind("F2", hl.dsp.exec_cmd "gsr-ui-cli toggle-pause")
	hl.bind("F3", hl.dsp.exec_cmd "gsr-ui-cli replay-save")
	hl.bind("F4", hl.dsp.exec_cmd "gsr-ui-cli toggle-record")
	hl.bind("F5", hl.dsp.exec_cmd "gsr-ui-cli toggle-replay")
	hl.bind("F6", hl.dsp.exec_cmd "gsr-ui-cli toggle-stream")
	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Screenshot
hl.bind("PRINT", hl.dsp.submap "screenshot")
hl.define_submap("screenshot", "reset", function()
	hl.bind("RETURN", hl.dsp.exec_cmd "screenshot")
	hl.bind("PRINT", hl.dsp.exec_cmd "screenshot --now")
	hl.bind("S", hl.dsp.exec_cmd "screenshot --now")
	hl.bind("A", hl.dsp.exec_cmd "screenshot --active")
	hl.bind("C", hl.dsp.exec_cmd "screenshot --area")
	for i = 1, 10 do
		local key = i == 10 and "0" or tostring(i)
		hl.bind(key, hl.dsp.exec_cmd("screenshot --delay " .. i))
	end

	-- Edit
	hl.bind("E", hl.dsp.submap "screenshot-edit")
	hl.define_submap("screenshot-edit", "reset", function()
		hl.bind("PRINT", hl.dsp.exec_cmd "screenshot --now --edit")
		hl.bind("S", hl.dsp.exec_cmd "screenshot --now --edit")
		hl.bind("A", hl.dsp.exec_cmd "screenshot --active --edit")
		hl.bind("C", hl.dsp.exec_cmd "screenshot --area --edit")
		for i = 1, 10 do
			local key = i == 10 and "0" or tostring(i)
			hl.bind(key, hl.dsp.exec_cmd("screenshot --delay " .. i .. " --edit"))
		end
		hl.bind("catchall", hl.dsp.submap "reset")
	end)

	hl.bind("catchall", hl.dsp.submap "reset")
end)

-- Zoom
hl.bind("SUPER + Z", hl.dsp.submap "zoom")
-- stylua: ignore
hl.define_submap("zoom", function()
	hl.bind("Z", function() zoom(0.5) end, { repeating = true })
	hl.bind("SHIFT + Z", function() zoom(-0.5) end, { repeating = true })
	hl.bind("equal", function() zoom(0.5) end, { repeating = true })
	hl.bind("minus", function() zoom(-0.5) end, { repeating = true })
	hl.bind("R", function() zoom(0) end)
	hl.bind("0", function() zoom(0) end)
	hl.bind("1", function() zoom(1) end)
	hl.bind("2", function() zoom(2) end)
	hl.bind("3", function() zoom(3) end)
	hl.bind("catchall", hl.dsp.submap("reset"))
end)
