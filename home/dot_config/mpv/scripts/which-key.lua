-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- which-key.lua
-- Show available continuations while typing a multi-key binding prefix.
--
-- Reads active bindings from mpv's input-bindings property, including
-- translated prefixes from layout-bindings keymaps, but always displays the
-- canonical English keys and descriptions.

local mp = require("mp")
local mp_options = require("mp.options")
local utils = require("mp.utils")
local assdraw = require("mp.assdraw")

local script_name = mp.get_script_name()

local options = {
	timeout = 0,
	idle_delay = 0.2,
	idle_secondary_delay = 0.0,
}

mp_options.read_options(options, "which_key")

local overlay = mp.create_osd_overlay("ass-events")

local tree = {}
local root_view = {}
local keymap = { forward = {} }
local prefix_bindings = {}
local special_keys = {}
local last_fingerprint = nil
local refresh_scheduled = false
local refresh_pending = false
local safe_refresh_prefixes
local schedule_refresh

local state = {
	active = false,
	root_mode = false,
	path = {},
	node = nil,
	show_timer = nil,
	hide_timer = nil,
	shown = false,
	capture_bindings = {},
}

local function log_debug(...)
	mp.msg.verbose(...)
end

local function hex_to_ass(hex, default)
	local value = (hex or default):gsub("#", "")
	if #value ~= 6 then
		value = default
	end
	local r = value:sub(1, 2)
	local g = value:sub(3, 4)
	local b = value:sub(5, 6)
	return (b .. g .. r):upper()
end

local function blend_hex(foreground, background, alpha)
	local fg = (foreground or "ebdbb2"):gsub("#", "")
	local bg = (background or "32302f"):gsub("#", "")
	if #fg ~= 6 then
		fg = "ebdbb2"
	end
	if #bg ~= 6 then
		bg = "32302f"
	end
	local channels = {}
	for offset = 1, 5, 2 do
		local f = tonumber(fg:sub(offset, offset + 1), 16) or 0
		local b = tonumber(bg:sub(offset, offset + 1), 16) or 0
		channels[#channels + 1] = string.format("%02x", math.floor(f * alpha + b * (1 - alpha) + 0.5))
	end
	return table.concat(channels)
end

local function ass_escape(text)
	text = tostring(text or "")
	text = text:gsub("\\", "\\\239\187\191")
	text = text:gsub("{", "\\{")
	text = text:gsub("}", "\\}")
	text = text:gsub("[\r\n]+", " ")
	return text
end

local function trim(text)
	return (text or ""):match("^%s*(.-)%s*$")
end

local function read_file(path)
	local file = io.open(path, "r")
	if not file then
		return nil
	end
	local data = file:read("*a")
	file:close()
	return data
end

local function expand_path(path)
	if not path or path == "" then
		return path
	end
	local expanded = mp.command_native({ "expand-path", path })
	return expanded or path
end

local UOSC_COLOR_DEFAULTS = {
	foreground = "ffffff",
	foreground_text = "000000",
	background = "000000",
	background_text = "ffffff",
	window_border = "000000",
	curtain = "111111",
	success = "a5e075",
	error = "ff616e",
	match = "69c5ff",
	heatmap = "00adee",
}

local function parse_bool(value, default)
	local normalized = trim(value):lower()
	if normalized == "yes" or normalized == "true" or normalized == "1" then
		return true
	end
	if normalized == "no" or normalized == "false" or normalized == "0" then
		return false
	end
	return default
end

local function parse_number(value, default)
	local number = tonumber(trim(value))
	return number or default
end

local function round_number(value)
	return math.floor(value + 0.5)
end

local function opacity_to_alpha(opacity)
	opacity = math.max(0, math.min(1, opacity or 1))
	if opacity >= 1 then
		return nil
	end
	return string.format("%02X", math.floor((1 - opacity) * 255 + 0.5))
end

local function parse_uosc_config()
	local data = read_file(expand_path("~~/script-opts/uosc.conf"))
	if not data then
		return nil
	end
	local values = {}
	for line in string.gmatch(data, "[^\r\n]+") do
		local entry = trim(line)
		if entry ~= "" and entry:sub(1, 1) ~= "#" then
			local key, value = entry:match("^([%w_%-]+)%s*=%s*(.-)%s*$")
			if key then
				values[key] = value:gsub("%s+#.*$", "")
			end
		end
	end
	return values
end

local function parse_color_overrides(value)
	local colors = {}
	for key, default in pairs(UOSC_COLOR_DEFAULTS) do
		colors[key] = default
	end
	for pair in string.gmatch(value or "", "([^,]+)") do
		local key, color = pair:match("^%s*([%w_%-]+)%s*=%s*([%x#]+)%s*$")
		if key and color then
			color = color:gsub("#", "")
			if #color >= 6 then
				colors[key] = color:sub(1, 6)
			end
		end
	end
	return colors
end

local function parse_opacity_overrides(value)
	local values = {}
	for pair in string.gmatch(value or "", "([^,]+)") do
		local key, number = pair:match("^%s*([%w_%-]+)%s*=%s*([%d%.]+)%s*$")
		if key and number then
			values[key] = tonumber(number)
		end
	end
	return values
end

local function get_osd_style(osd_height)
	local font_size = mp.get_property_number("options/osd-font-size", 30) or 30
	local osd_scale = mp.get_property_number("options/osd-scale", 1) or 1
	local scale_by_window = mp.get_property_native("options/osd-scale-by-window")
	if scale_by_window == nil then
		scale_by_window = true
	end
	if scale_by_window then
		font_size = font_size * (osd_height or 720) / 720
	end
	font_size = math.max(1, round_number(font_size * osd_scale))

	local row_height = math.max(1, round_number(font_size * 1.4))
	local margin_x = mp.get_property_number("options/osd-margin-x", 16) or 16
	local margin_bottom = mp.get_property_number("options/osd-margin-y", 16) or 16
	return {
		mode = "osd",
		font = mp.get_property("options/osd-font") or "sans-serif",
		bold = mp.get_property_native("options/osd-bold") == true,
		font_size = font_size,
		key_font_size = font_size,
		prefix_font_size = font_size,
		row_height = row_height,
		key_size = 0,
		prefix_badge_height = 0,
		prefix_padding = 0,
		prefix_gap = round_number(font_size * 0.25),
		content_padding = 0,
		padding_y = 0,
		panel_radius = 0,
		key_radius = 0,
		item_gap = round_number(font_size * 0.25),
		column_gap = 8,
		background = "000000",
		foreground = "ffffff",
		key = "ffffff",
		panel_opacity = 1,
		key_bg_opacity = 0,
		separator_opacity = 0,
		min_column_width = round_number(font_size * 12),
		margin_x = math.max(0, margin_x),
		margin_bottom = math.max(0, margin_bottom),
	}
end

local function build_style(osd_height)
	local uosc = parse_uosc_config()
	if not uosc then
		local style = get_osd_style(osd_height)
		log_debug(
			"which-key: using mpv OSD style: font=" .. tostring(style.font) .. " size=" .. tostring(style.font_size)
		)
		return style
	end

	local colors = parse_color_overrides(uosc.color)
	local opacities = parse_opacity_overrides(uosc.opacity)
	local fullormaxed = mp.get_property_native("fullscreen") or mp.get_property_native("window-maximized")
	local hidpi = mp.get_property_number("display-hidpi-scale", 1) or 1
	local scale =
		math.max(0.1, hidpi * (fullormaxed and parse_number(uosc.scale_fullscreen, 1.3) or parse_number(uosc.scale, 1)))
	local item_height = math.max(1, round_number(parse_number(uosc.menu_item_height, 36) * scale))
	local padding = math.max(0, round_number(parse_number(uosc.menu_padding, 4) * scale))
	local state_radius = math.max(0, round_number(parse_number(uosc.border_radius, 4) * scale))
	local font_size = math.max(1, round_number(item_height * 0.48 * parse_number(uosc.font_scale, 1)))

	local style = {
		mode = "uosc",
		font = mp.get_property("options/osd-font") or "sans-serif",
		bold = parse_bool(uosc.font_bold, false),
		font_size = font_size,
		key_font_size = font_size,
		prefix_font_size = math.max(1, round_number(font_size * 1.1)),
		row_height = math.max(1, round_number(item_height * 0.89)),
		key_size = math.max(1, round_number(font_size * 1.26)),
		prefix_badge_height = math.max(1, round_number(font_size * 1.48)),
		prefix_padding = math.max(0, round_number(font_size * 1.05)),
		prefix_gap = math.max(0, round_number(item_height / 3)),
		content_padding = math.max(0, round_number(item_height / 3)),
		padding_y = math.max(padding, round_number(font_size * 0.32)),
		panel_radius = state_radius > 0 and math.min(state_radius + padding, state_radius * 3) or 0,
		key_radius = state_radius,
		item_gap = math.max(0, round_number((item_height - font_size) * 0.6)),
		column_gap = 8,
		key_padding = 2 * round_number(font_size * 0.32),
		background = colors.background,
		foreground = colors.foreground,
		key = colors.foreground,
		panel_opacity = opacities.timeline or 0.9,
		key_bg_opacity = 0.15,
		separator_opacity = 0.2,
		min_column_width = math.max(1, round_number(font_size * 16)),
		margin_x = 24,
		margin_bottom = 56,
	}

	style.key_background = blend_hex(style.foreground, style.background, style.key_bg_opacity)
	style.separator_color = blend_hex(style.foreground, style.background, style.separator_opacity)

	log_debug(
		"which-key: using uosc style: font="
			.. tostring(style.font)
			.. " size="
			.. tostring(style.font_size)
			.. " row="
			.. tostring(style.row_height)
			.. " radius="
			.. tostring(style.panel_radius)
	)

	return style
end

local function split_key_parts(key)
	local parts = {}
	for part in string.gmatch(key, "([^+]+)") do
		table.insert(parts, part)
	end
	if key == "+" or key:sub(-1) == "+" then
		table.insert(parts, "+")
	end
	return parts
end

local function split_key_sequence(key)
	local parts = {}
	local length = #key
	local position = 1

	-- Mirrors mpv's key sequence parsing: a trailing dash belongs to the key
	-- name, while a literal dash key next to a separator is written as `--`.
	while true do
		local dash = string.find(key, "-", position, true)
		if not dash or dash >= length then
			table.insert(parts, string.sub(key, position))
			break
		end

		local end_position = dash
		if key:sub(position, position) == "-" and key:sub(dash + 1, dash + 1) == "-" then
			end_position = dash + 1
		end

		table.insert(parts, string.sub(key, position, end_position - 1))
		if end_position >= length then
			break
		end
		position = end_position + 1
	end

	return parts
end

local function translate_component(component, mapping)
	local parts = split_key_parts(component)
	if #parts == 0 then
		return component, false
	end

	local index = #parts
	local mapped = mapping[parts[index]]
	if mapped and mapped ~= parts[index] then
		parts[index] = mapped
		return table.concat(parts, "+"), true
	end

	return component, false
end

local function translate_key_sequence(key, mapping)
	local components = split_key_sequence(key)
	local changed = false
	for i, component in ipairs(components) do
		local translated, part_changed = translate_component(component, mapping)
		components[i] = translated
		if part_changed then
			changed = true
		end
	end
	if not changed then
		return nil
	end
	return table.concat(components, "-")
end

local function parse_keymap(data)
	local forward = {}
	if not data then
		return { forward = forward }
	end

	for line in string.gmatch(data, "[^\r\n]+") do
		local entry = trim(line)
		entry = entry:gsub("%s+#.*$", "")
		if entry ~= "" and entry:sub(1, 1) ~= "#" then
			local source, target = entry:match("^(%S+)%s+(%S+)%s*$")
			if source and target then
				forward[source] = target
			end
		end
	end

	return { forward = forward }
end

local function load_keymap()
	local config_path = expand_path("~~/script-opts/layout-bindings.conf")
	local config = read_file(config_path)
	local keymap_path = nil

	if config then
		for line in string.gmatch(config, "[^\r\n]+") do
			local entry = trim(line)
			entry = entry:gsub("%s+#.*$", "")
			if entry:sub(1, 1) ~= "#" then
				local path = entry:match("^keymap_file%s*=%s*(.-)%s*$")
				if path and path ~= "" then
					keymap_path = path
					break
				end
			end
		end
	end

	if not keymap_path or keymap_path == "" then
		return { forward = {} }
	end

	return parse_keymap(read_file(expand_path(keymap_path)))
end

local function keymap_fingerprint(map)
	local fields = {}
	for source, target in pairs(map.forward) do
		fields[#fields + 1] = source .. "=" .. target
	end
	table.sort(fields)
	return table.concat(fields, ";")
end

local function is_own_binding(binding)
	local owner = binding.owner or ""
	local section = binding.section or ""
	local cmd = binding.cmd or ""
	if owner == script_name or section == ("input_" .. script_name) then
		return true
	end
	if section:find(script_name, 1, true) ~= nil then
		return true
	end
	return cmd:match("^script%-binding%s+" .. script_name .. "/") ~= nil
end

local function is_layout_bindings(binding)
	local owner = binding.owner or ""
	local section = binding.section or ""
	local cmd = binding.cmd or ""
	if
		owner == "layout_bindings"
		or owner == "layout-bindings"
		or section == "input_layout_bindings"
		or section == "input_layout-bindings"
	then
		return true
	end
	if section:find("layout_bindings", 1, true) ~= nil or section:find("layout-bindings", 1, true) ~= nil then
		return true
	end
	return cmd:match("^script%-binding layout[_%-]bindings/") ~= nil
end

local function is_ignore_command(cmd)
	local first = trim(cmd or ""):match("^([^%s;]+)")
	return first == "ignore"
end

local function is_active_binding(binding)
	if not binding.key or binding.key == "" or not binding.cmd then
		return false
	end
	if binding.section == "encode" then
		return false
	end
	if binding.priority ~= nil and binding.priority < 0 then
		return false
	end
	if binding.is_weak and not binding.owner then
		return false
	end
	-- Script-owned bindings are runtime/UI internals (menus, prompts, etc.),
	-- not user key bindings.
	if binding.owner and binding.owner ~= "" then
		return false
	end
	return not is_own_binding(binding) and not is_layout_bindings(binding)
end

local function is_preferred(binding, index, other, other_index)
	local weak_a = binding.is_weak and 0 or 1
	local weak_b = other.is_weak and 0 or 1
	if weak_a ~= weak_b then
		return weak_a > weak_b
	end
	local priority_a = binding.priority or 0
	local priority_b = other.priority or 0
	if priority_a ~= priority_b then
		return priority_a > priority_b
	end
	return index > other_index
end

local function collect_bindings()
	local raw = mp.get_property_native("input-bindings")
	if not raw then
		return {}
	end

	local selected = {}
	for index, binding in ipairs(raw) do
		if is_active_binding(binding) then
			local current = selected[binding.key]
			if not current or is_preferred(binding, index, current.binding, current.index) then
				selected[binding.key] = { binding = binding, index = index }
			end
		end
	end

	local result = {}

	-- Preserve input order after effective binding selection.
	for index, binding in ipairs(raw) do
		local current = selected[binding.key]
		if current and current.index == index then
			if not is_ignore_command(binding.cmd) then
				result[#result + 1] = binding
			end
		end
	end

	return result
end

local function comment_text(comment)
	local raw = trim(comment)
	local is_label = raw:match("^!%s*") ~= nil
	local text = raw:gsub("^!%s*", "")
	if not is_label then
		return text
	end
	local last = nil
	for part in string.gmatch(text, "[^>]+") do
		last = trim(part)
	end
	return last or text
end

local function build_description_map(bindings)
	local descriptions = {}
	for _, binding in ipairs(bindings) do
		local text = comment_text(binding.comment)
		if text ~= "" then
			descriptions[binding.cmd] = text
		end
	end
	return descriptions
end

local function describe_binding(binding, descriptions)
	local text = comment_text(binding.comment)
	if text ~= "" then
		return text
	end

	text = descriptions[binding.cmd]
	if text and text ~= "" then
		return text
	end

	local cmd = trim(binding.cmd)
	local script_binding = cmd:match("^script%-binding%s+(.+)$")
	if script_binding then
		return script_binding
	end
	return cmd
end

local function sort_key_components(a, b)
	local lower_a = a:lower()
	local lower_b = b:lower()
	if lower_a ~= lower_b then
		return lower_a < lower_b
	end
	return a > b
end

local function add_to_tree(bindings)
	local root = {}
	local descriptions = build_description_map(bindings)

	for _, binding in ipairs(bindings) do
		local components = split_key_sequence(binding.key)
		if #components > 1 then
			local node = root
			for _, component in ipairs(components) do
				node.children = node.children or {}
				node.children[component] = node.children[component] or {}
				node = node.children[component]
			end
			node.binding = {
				cmd = binding.cmd,
				description = describe_binding(binding, descriptions),
				key = binding.key,
			}
		end
	end

	local function sort_children(node)
		if not node.children then
			return
		end
		local keys = {}
		for key in pairs(node.children) do
			keys[#keys + 1] = key
		end
		table.sort(keys, sort_key_components)

		local sorted = {}
		for _, key in ipairs(keys) do
			local child = node.children[key]
			sort_children(child)
			sorted[key] = child
		end
		node.children = sorted
		node.child_order = keys
	end

	sort_children(root)
	return root
end

local function has_children(node)
	return node and node.children and node.child_order and #node.child_order > 0
end

local function get_top_prefixes(root)
	local prefixes = {}
	if not root.children then
		return prefixes
	end
	for _, key in ipairs(root.child_order or {}) do
		local node = root.children[key]
		if has_children(node) and not node.binding then
			prefixes[#prefixes + 1] = { path = { key }, node = node }
		end
	end
	return prefixes
end

local function collect_active_first_components(bindings)
	local used = {}
	for _, binding in ipairs(bindings) do
		local components = split_key_sequence(binding.key)
		if components[1] then
			used[components[1]] = true
		end
	end
	return used
end

local function build_fingerprint(bindings, map)
	local fields = { keymap_fingerprint(map) }
	for _, binding in ipairs(bindings) do
		fields[#fields + 1] = table.concat({
			binding.key or "",
			binding.cmd or "",
			binding.comment or "",
			binding.section or "",
			tostring(binding.priority or ""),
			tostring(binding.is_weak or ""),
			binding.owner or "",
		}, "\0")
	end
	return table.concat(fields, "\1")
end

local function remove_prefix_bindings()
	for name in pairs(prefix_bindings) do
		mp.remove_key_binding(name)
	end
	prefix_bindings = {}
end

local function close_menu()
	if state.show_timer then
		state.show_timer:kill()
		state.show_timer = nil
	end
	if state.hide_timer then
		state.hide_timer:kill()
		state.hide_timer = nil
	end
	local removed_capture = false
	for _, name in ipairs(state.capture_bindings) do
		mp.remove_key_binding(name)
		removed_capture = true
	end
	state.capture_bindings = {}
	if removed_capture then
		mp.flush_keybindings()
	end
	state.active = false
	state.root_mode = false
	state.shown = false
	state.path = {}
	state.node = nil
	overlay:remove()
	if refresh_pending and schedule_refresh then
		refresh_pending = false
		schedule_refresh()
	end
end

local function get_osd_size()
	local width, height = mp.get_osd_size()
	if not width or not height or width <= 0 or height <= 0 then
		local dims = mp.get_property_native("osd-dimensions")
		if type(dims) == "table" then
			local dw = dims.w or dims[1]
			local dh = dims.h or dims[2]
			if (not width or width <= 0) and dw and dw > 0 then
				width = dw
			end
			if (not height or height <= 0) and dh and dh > 0 then
				height = dh
			end
		end
	end
	if not width or width <= 0 then
		width = 1280
	end
	if not height or height <= 0 then
		height = 720
	end
	return width, height
end

-- Effective advance widths in 1/1000 em as rendered by libass for Noto Sans
-- (fontconfig sans-serif on this system); other fonts are approximate.
local ASCII_WIDTHS = {
	171,
	177,
	269,
	425,
	377,
	547,
	482,
	148,
	197,
	197,
	363,
	377,
	176,
	212,
	176,
	245,
	377,
	377,
	377,
	377,
	377,
	377,
	377,
	377,
	377,
	377,
	176,
	176,
	377,
	377,
	377,
	286,
	592,
	421,
	428,
	416,
	481,
	366,
	342,
	479,
	488,
	223,
	180,
	407,
	345,
	597,
	500,
	514,
	398,
	514,
	409,
	361,
	366,
	481,
	395,
	612,
	386,
	373,
	377,
	217,
	245,
	217,
	377,
	292,
	185,
	369,
	405,
	316,
	405,
	371,
	226,
	405,
	407,
	170,
	170,
	352,
	170,
	616,
	407,
	398,
	405,
	405,
	272,
	315,
	238,
	407,
	334,
	517,
	348,
	336,
	309,
	250,
	363,
	250,
	377,
}

local WIDTH_CONSERVATIVE_SCALE = 1.02
local WIDTH_CONSERVATIVE_OFFSET = 1
local BOLD_WIDTH_FACTOR = 1.05
local UTF8_CHAR_PATTERN = "[%z\1-\127\194-\244][\128-\191]*"

local function char_width_factor(ch)
	local byte = ch:byte()
	if #ch == 1 and byte >= 32 and byte <= 126 then
		return ASCII_WIDTHS[byte - 31] / 1000
	end
	return 0.408
end

local function text_width_estimate(text, font_size, conservative, bold)
	local width = 0
	for ch in tostring(text or ""):gmatch(UTF8_CHAR_PATTERN) do
		local factor = char_width_factor(ch)
		if bold then
			factor = factor * BOLD_WIDTH_FACTOR
		end
		width = width + factor * font_size
	end
	if conservative then
		width = width * WIDTH_CONSERVATIVE_SCALE + WIDTH_CONSERVATIVE_OFFSET
	end
	return width
end

local function key_badge_width(key, font_size, pad, bold)
	return math.ceil(text_width_estimate(key, font_size, false, bold) + (pad or 0))
end

local function truncate_text(text, font_size, max_width, bold)
	if not text or text == "" then
		return ""
	end
	if max_width <= 0 then
		return ""
	end
	if text_width_estimate(text, font_size, true, bold) <= max_width then
		return text
	end
	local ellipsis = "..."
	local ellipsis_width = text_width_estimate(ellipsis, font_size, true, bold)
	if ellipsis_width >= max_width then
		return ""
	end
	local limit = max_width - ellipsis_width
	local raw_limit = (limit - WIDTH_CONSERVATIVE_OFFSET) / WIDTH_CONSERVATIVE_SCALE
	local out = {}
	local raw_width = 0
	for ch in text:gmatch(UTF8_CHAR_PATTERN) do
		local factor = char_width_factor(ch)
		if bold then
			factor = factor * BOLD_WIDTH_FACTOR
		end
		local char_width = factor * font_size
		if raw_width + char_width > raw_limit then
			break
		end
		raw_width = raw_width + char_width
		out[#out + 1] = ch
	end
	return table.concat(out) .. ellipsis
end

local function compute_layout(style, width, height, items, prefix_width)
	local count = #items
	local margin_x = math.min(style.margin_x, math.max(0, math.floor(width / 2)))
	local panel_width = math.max(1, width - margin_x * 2)
	local content_x = margin_x + prefix_width + style.prefix_gap
	local content_width = math.max(120, panel_width - prefix_width - style.prefix_gap - style.content_padding)
	local min_column_width = math.max(120, style.min_column_width or 304)
	local column_gap = style.column_gap or 8
	local row_height = math.max(1, style.row_height or 1)

	local columns = math.max(1, math.floor(content_width / min_column_width))
	columns = math.max(1, math.min(columns, count))
	local rows = math.ceil(count / columns)

	local max_rows = math.floor((height - style.margin_bottom - 8 - style.padding_y * 2) / row_height)
	max_rows = math.max(1, max_rows)
	local min_fit_column_width = math.max(40, style.font_size * 4)
	local max_columns_fit = math.max(1, math.floor((content_width + column_gap) / (min_fit_column_width + column_gap)))
	if rows > max_rows then
		columns = math.min(math.ceil(count / max_rows), max_columns_fit)
	end
	columns = math.max(1, math.min(columns, count, max_columns_fit))
	rows = math.ceil(count / columns)
	columns = math.ceil(count / rows)

	local column_width = math.max(1, (content_width - column_gap * (columns - 1)) / columns)
	local column_xs = {}
	for col = 1, columns do
		column_xs[col] = content_x + (col - 1) * (column_width + column_gap)
	end
	local item_gap = style.item_gap or 0
	for _, item in ipairs(items) do
		local limit = column_width - item.key_width - item_gap
		item.display_description = truncate_text(item.description, style.font_size, limit, style.bold)
	end

	local panel_height =
		math.max(rows * row_height + style.padding_y * 2, style.prefix_badge_height + style.padding_y * 2)
	local panel_x = margin_x
	local panel_y = height - style.margin_bottom - panel_height
	if panel_y < 8 then
		panel_y = 8
	end

	return {
		width = width,
		height = height,
		panel_x = panel_x,
		panel_y = panel_y,
		panel_width = panel_width,
		panel_height = panel_height,
		prefix_width = prefix_width,
		content_x = content_x,
		content_width = content_width,
		columns = columns,
		rows = rows,
		column_xs = column_xs,
		column_width = column_width,
		column_gap = column_gap,
		row_height = row_height,
	}
end

local function add_rounded_rect(ass, x, y, width, height, radius, color, opacity)
	ass:new_event()
	local alpha = opacity_to_alpha(opacity or 1)
	local alpha_tag = alpha and string.format("\\1a&H%s&", alpha) or ""
	ass:append(string.format("{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&%s}", hex_to_ass(color, "000000"), alpha_tag))
	ass:draw_start()
	ass:round_rect_cw(x, y, x + width, y + height, radius, radius)
	ass:draw_stop()
end

local function add_rect(ass, x, y, width, height, color, opacity)
	ass:new_event()
	local alpha = opacity_to_alpha(opacity or 1)
	local alpha_tag = alpha and string.format("\\1a&H%s&", alpha) or ""
	ass:append(string.format("{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&%s}", hex_to_ass(color, "000000"), alpha_tag))
	ass:draw_start()
	ass:rect_cw(x, y, x + width, y + height)
	ass:draw_stop()
end

local function add_text(ass, x, y, text, size, color, font, alignment, bold, opacity, clip, inherit_style)
	local alpha = opacity_to_alpha(opacity or 1)
	local alpha_tag = alpha and string.format("\\1a&H%s&", alpha) or ""
	local clip_tag = ""
	if clip then
		clip_tag = string.format(
			"\\clip(%d,%d,%d,%d)",
			math.floor(clip[1] + 0.5),
			math.floor(clip[2] + 0.5),
			math.floor(clip[3] + 0.5),
			math.floor(clip[4] + 0.5)
		)
	end
	local optical_y = y - math.max(1, math.floor(size / 19 + 0.5))
	ass:new_event()
	if inherit_style then
		ass:append(
			string.format(
				"{\\an%d\\pos(%d,%d)\\fs%d%s}%s",
				alignment or 4,
				math.floor(x + 0.5),
				math.floor(optical_y + 0.5),
				size,
				clip_tag,
				ass_escape(text)
			)
		)
		return
	end
	ass:append(
		string.format(
			"{\\an%d\\pos(%d,%d)\\bord0\\shad0\\fn%s\\fs%d\\b%d\\1c&H%s&%s%s}%s",
			alignment or 4,
			math.floor(x + 0.5),
			math.floor(optical_y + 0.5),
			font,
			size,
			bold and 1 or 0,
			hex_to_ass(color, "ffffff"),
			alpha_tag,
			clip_tag,
			ass_escape(text)
		)
	)
end

local function render_menu()
	if not state.active or not state.node then
		return
	end

	local keys = state.node.child_order or {}
	local count = #keys
	if count == 0 then
		close_menu()
		return
	end

	local osd_width, osd_height = get_osd_size()
	local style = build_style(osd_height)
	local osd_mode = style.mode == "osd"
	local is_root_view = state.root_mode and #state.path == 0
	local pressed_text
	if is_root_view then
		pressed_text = "all"
	else
		pressed_text = table.concat(state.path, " ")
	end
	local prefix_badge_h = style.prefix_badge_height
	local prefix_pad = osd_mode and 0 or style.key_padding
	local prefix_badge_w = key_badge_width(pressed_text, style.prefix_font_size, prefix_pad, style.bold)
	local prefix_col_width = prefix_badge_w + style.prefix_padding

	local items = {}
	for i, component in ipairs(keys) do
		local child = state.node.children[component]
		local description
		if is_root_view then
			if child.binding then
				description = child.binding.description
			else
				local child_count = #(child.child_order or {})
				description = string.format(
					"%d %s: %s",
					child_count,
					child_count == 1 and "key" or "keys",
					table.concat(child.child_order or {}, " ")
				)
			end
		elseif child.binding then
			description = child.binding.description
		elseif has_children(child) then
			description = "..."
		else
			description = ""
		end
		local key_width
		if osd_mode then
			key_width = math.ceil(text_width_estimate(component, style.key_font_size, true, style.bold))
		else
			key_width = key_badge_width(component, style.key_font_size, style.key_padding, style.bold)
		end
		items[i] = { component = component, description = description, key_width = key_width }
	end

	local layout = compute_layout(style, osd_width, osd_height, items, prefix_col_width)
	local panel_x = layout.panel_x
	local panel_y = layout.panel_y
	local panel_w = layout.panel_width
	local panel_h = layout.panel_height

	local ass = assdraw.ass_new()

	local prefix_cx = panel_x + layout.prefix_width / 2
	local prefix_badge_x = prefix_cx - prefix_badge_w / 2
	local prefix_badge_y = panel_y + panel_h / 2 - prefix_badge_h / 2

	if osd_mode then
		-- Plain OSD text inherits mpv's osd-* style; layout only needs sizes.
		add_text(
			ass,
			panel_x,
			panel_y + panel_h / 2,
			pressed_text,
			style.prefix_font_size,
			style.key,
			style.font,
			4,
			false,
			1,
			nil,
			true
		)
	else
		-- Flat uosc-like panel background.
		add_rounded_rect(
			ass,
			panel_x,
			panel_y,
			panel_w,
			panel_h,
			style.panel_radius,
			style.background,
			style.panel_opacity
		)

		local separator_x = panel_x + layout.prefix_width
		local separator_inset =
			math.min(round_number(style.row_height * 0.4), math.max(style.padding_y, panel_h / 2 - 8))
		add_rect(ass, separator_x, panel_y + separator_inset, 1, panel_h - separator_inset * 2, style.separator_color)

		-- Prefix block.
		add_rounded_rect(
			ass,
			prefix_badge_x,
			prefix_badge_y,
			prefix_badge_w,
			prefix_badge_h,
			style.key_radius,
			style.key_background
		)
		add_text(
			ass,
			prefix_cx,
			panel_y + panel_h / 2,
			pressed_text,
			style.prefix_font_size,
			style.key,
			style.font,
			5,
			style.bold,
			1,
			{ prefix_badge_x, prefix_badge_y, prefix_badge_x + prefix_badge_w, prefix_badge_y + prefix_badge_h }
		)
	end

	-- Grid geometry.
	local grid_top = panel_y + style.padding_y
	local rows = layout.rows

	-- Keycaps and texts.
	for i, item in ipairs(items) do
		local component = item.component
		local col = math.floor((i - 1) / rows) + 1
		local row = (i - 1) % rows
		local col_x = layout.column_xs[col]
		local row_cy = grid_top + row * layout.row_height + layout.row_height / 2
		local badge_x = col_x
		local badge_w = item.key_width

		if osd_mode then
			add_text(
				ass,
				badge_x,
				row_cy,
				component,
				style.key_font_size,
				style.key,
				style.font,
				4,
				false,
				1,
				nil,
				true
			)
		else
			local badge_h = style.key_size
			local badge_y = row_cy - badge_h / 2
			add_rounded_rect(ass, badge_x, badge_y, badge_w, badge_h, style.key_radius, style.key_background)
			add_text(
				ass,
				badge_x + badge_w / 2,
				row_cy,
				component,
				style.key_font_size,
				style.key,
				style.font,
				5,
				style.bold,
				1,
				{ badge_x, badge_y, badge_x + badge_w, badge_y + badge_h }
			)
		end

		local description = item.display_description or ""
		local description_x = badge_x + badge_w + style.item_gap
		local clip_x2 = math.min(col_x + layout.column_width + layout.column_gap - 2, panel_x + panel_w - 2)
		add_text(
			ass,
			description_x,
			row_cy,
			description,
			style.font_size,
			style.foreground,
			style.font,
			4,
			style.bold,
			1,
			{ description_x - 2, panel_y, clip_x2, panel_y + panel_h },
			osd_mode
		)
	end

	overlay.res_x = osd_width
	overlay.res_y = osd_height
	overlay.data = ass.text
	overlay:update()

	log_debug(
		"which-key: rendered "
			.. tostring(count)
			.. " options in "
			.. tostring(layout.columns)
			.. " columns for "
			.. tostring(osd_width)
			.. "x"
			.. tostring(osd_height)
	)
end

local function raw_child_map(node)
	local map = {}
	for _, canonical in ipairs(node.child_order or {}) do
		map[canonical] = canonical
		local translated = translate_component(canonical, keymap.forward)
		if translated ~= canonical and map[translated] == nil then
			map[translated] = canonical
		end
	end
	return map
end

local function kill_show_timer()
	if state.show_timer then
		state.show_timer:kill()
		state.show_timer = nil
	end
end

local function reset_hide_timer()
	if state.hide_timer then
		state.hide_timer:kill()
		state.hide_timer = nil
	end
	if options.timeout and options.timeout > 0 then
		state.hide_timer = mp.add_timeout(options.timeout, function()
			state.hide_timer = nil
			close_menu()
		end)
	end
end

local function show_menu()
	state.show_timer = nil
	if not state.active then
		return
	end
	state.shown = true
	render_menu()
	reset_hide_timer()
end

local function schedule_show(delay)
	kill_show_timer()
	delay = tonumber(delay) or 0
	if delay <= 0 then
		show_menu()
	else
		state.show_timer = mp.add_timeout(delay, show_menu)
	end
end

local function go_back()
	if #state.path <= 1 then
		if state.root_mode and #state.path == 1 and has_children(root_view) then
			state.path = {}
			state.node = root_view
			if state.shown then
				schedule_show(options.idle_secondary_delay)
			else
				schedule_show(options.idle_delay)
			end
			return
		end
		close_menu()
		return
	end
	table.remove(state.path)
	local node = tree
	for _, component in ipairs(state.path) do
		node = node.children[component]
		if not node then
			close_menu()
			return
		end
	end
	state.node = node
	if state.shown then
		schedule_show(options.idle_secondary_delay)
	else
		schedule_show(options.idle_delay)
	end
end

local function handle_key(raw_key)
	if not state.active or not state.node then
		return
	end

	local map = raw_child_map(state.node)
	local canonical = map[raw_key]
	if not canonical then
		close_menu()
		return
	end

	local child = state.node.children[canonical]
	if child.binding then
		local cmd = child.binding.cmd
		close_menu()
		log_debug("which-key: executing " .. tostring(cmd))
		local ok, err = mp.command(cmd)
		if ok == false then
			mp.msg.error("which-key: command failed: " .. tostring(err))
		end
		return
	end

	if has_children(child) then
		state.path[#state.path + 1] = canonical
		state.node = child
		if state.shown then
			schedule_show(options.idle_secondary_delay)
		else
			schedule_show(options.idle_delay)
		end
		return
	end

	close_menu()
end

local function on_text_input(info)
	if not state.active or not info then
		return
	end
	if info.is_mouse then
		close_menu()
		return
	end
	local event = info.event
	if event ~= "press" and event ~= "down" and event ~= "repeat" then
		return
	end
	local raw_key = info.key_name
	if not raw_key or raw_key == "" then
		raw_key = info.key_text
	end
	if not raw_key or raw_key == "" then
		return
	end
	handle_key(raw_key)
end

local function capture_special_handler(key)
	if key:match("^MBTN_") or key:match("^WHEEL_") then
		return function()
			close_menu()
		end
	end
	return function()
		handle_key(key)
	end
end

local function install_capture_bindings()
	if #state.capture_bindings > 0 then
		return
	end

	local names = {
		{ "any_unicode", "capture_text", on_text_input, { complex = true } },
		{
			"ESC",
			"cancel",
			function()
				close_menu()
			end,
		},
		{
			"BS",
			"backspace",
			function()
				go_back()
			end,
		},
	}

	for _, binding in ipairs(names) do
		mp.add_forced_key_binding(binding[1], binding[2], binding[3], binding[4] or {})
		state.capture_bindings[#state.capture_bindings + 1] = binding[2]
	end

	local fixed_keys = {
		"UP",
		"DOWN",
		"LEFT",
		"RIGHT",
		"ENTER",
		"KP_ENTER",
		"TAB",
		"DEL",
		"INS",
		"HOME",
		"END",
		"PGUP",
		"PGDWN",
		"Shift+UP",
		"Shift+DOWN",
		"Shift+LEFT",
		"Shift+RIGHT",
		"Shift+TAB",
		"MBTN_LEFT",
		"MBTN_RIGHT",
		"MBTN_MID",
		"MBTN_BACK",
		"MBTN_FORWARD",
	}
	local keys = {}
	local seen = { ESC = true, BS = true }
	for _, key in pairs(prefix_bindings) do
		seen[key] = true
	end
	for _, key in ipairs(fixed_keys) do
		if not seen[key] then
			seen[key] = true
			keys[#keys + 1] = key
		end
	end
	local dynamic_keys = {}
	for key in pairs(special_keys) do
		if not seen[key] then
			seen[key] = true
			dynamic_keys[#dynamic_keys + 1] = key
		end
	end
	table.sort(dynamic_keys)
	for _, key in ipairs(dynamic_keys) do
		keys[#keys + 1] = key
	end
	for index, key in ipairs(keys) do
		local name = "capture_special_" .. tostring(index)
		mp.add_forced_key_binding(key, name, capture_special_handler(key))
		state.capture_bindings[#state.capture_bindings + 1] = name
	end
	mp.flush_keybindings()
end

local function start_prefix(path)
	close_menu()
	local node = tree
	for _, component in ipairs(path) do
		if not node or not node.children then
			return
		end
		node = node.children[component]
	end
	if not node or not has_children(node) then
		return
	end

	state.active = true
	state.root_mode = false
	state.shown = false
	state.path = {}
	for i, component in ipairs(path) do
		state.path[i] = component
	end
	state.node = node
	install_capture_bindings()
	schedule_show(options.idle_delay)
end

local function open_root_menu()
	close_menu()
	if safe_refresh_prefixes then
		safe_refresh_prefixes()
	end
	if not has_children(root_view) then
		return
	end
	state.active = true
	state.root_mode = true
	state.shown = false
	state.path = {}
	state.node = root_view
	install_capture_bindings()
	schedule_show(0)
end

local function toggle_root_menu()
	if state.active and state.root_mode and #state.path == 0 then
		close_menu()
	else
		open_root_menu()
	end
end

mp.add_key_binding(nil, "show-top-level", toggle_root_menu)

local function is_single_char_key(key)
	return key:match("^" .. UTF8_CHAR_PATTERN .. "$") ~= nil
end

local function collect_special_keys(bindings)
	local keys = {}
	for _, binding in ipairs(bindings) do
		for _, component in ipairs(split_key_sequence(binding.key)) do
			if not is_single_char_key(component) then
				keys[component] = true
			end
		end
	end
	return keys
end

local function refresh_prefixes()
	if state.active then
		return
	end

	local bindings = collect_bindings()
	local map = load_keymap()
	local fingerprint = build_fingerprint(bindings, map)
	if fingerprint == last_fingerprint then
		return
	end
	last_fingerprint = fingerprint
	keymap = map
	special_keys = collect_special_keys(bindings)
	tree = add_to_tree(bindings)

	remove_prefix_bindings()

	local prefixes = get_top_prefixes(tree)
	local root_children = {}
	local root_keys = {}
	for _, prefix in ipairs(prefixes) do
		local key = prefix.path[1]
		root_children[key] = prefix.node
		root_keys[key] = true
	end

	local descriptions = build_description_map(bindings)
	for _, binding in ipairs(bindings) do
		local components = split_key_sequence(binding.key)
		if #components == 1 then
			local key = components[1]
			if not root_children[key] then
				root_children[key] = {
					binding = {
						cmd = binding.cmd,
						description = describe_binding(binding, descriptions),
						key = binding.key,
					},
				}
				root_keys[key] = true
			end
		end
	end

	local ordered_root_keys = {}
	for key in pairs(root_keys) do
		ordered_root_keys[#ordered_root_keys + 1] = key
	end
	table.sort(ordered_root_keys, sort_key_components)
	root_view = { children = root_children, child_order = ordered_root_keys }

	local used_first = collect_active_first_components(bindings)
	local installed_raw = {}
	local binding_counter = 0

	for _, prefix in ipairs(prefixes) do
		local canonical_key = prefix.path[1]
		local raw_keys = { canonical_key }
		local translated = translate_component(canonical_key, keymap.forward)
		if translated ~= canonical_key then
			if used_first[translated] or installed_raw[translated] then
				log_debug("which-key: skipping translated prefix " .. tostring(translated))
			else
				raw_keys[#raw_keys + 1] = translated
			end
		end

		for _, raw_key in ipairs(raw_keys) do
			binding_counter = binding_counter + 1
			local name = "prefix_" .. tostring(binding_counter)
			mp.add_forced_key_binding(raw_key, name, function()
				if state.active then
					handle_key(raw_key)
				else
					start_prefix(prefix.path)
				end
			end)
			prefix_bindings[name] = raw_key
			installed_raw[raw_key] = true
			log_debug("which-key: installed prefix binding " .. tostring(raw_key) .. " -> " .. tostring(canonical_key))
		end
	end

	mp.flush_keybindings()
end

local function rerender_if_shown()
	if state.active and state.shown then
		render_menu()
	end
end

safe_refresh_prefixes = function()
	local ok, err = pcall(refresh_prefixes)
	if not ok then
		mp.msg.error("which-key: refresh failed: " .. tostring(err))
	end
end

schedule_refresh = function()
	if refresh_scheduled then
		return
	end
	refresh_scheduled = true
	mp.add_timeout(0, function()
		refresh_scheduled = false
		if state.active then
			refresh_pending = true
			return
		end
		safe_refresh_prefixes()
	end)
end

mp.observe_property("osd-dimensions", "native", function(_, dims)
	if dims then
		rerender_if_shown()
	end
end)
mp.observe_property("fullscreen", "bool", rerender_if_shown)
mp.observe_property("window-maximized", "bool", rerender_if_shown)
mp.observe_property("display-hidpi-scale", "number", rerender_if_shown)
mp.observe_property("input-bindings", "native", function(_, bindings)
	if bindings then
		schedule_refresh()
	end
end)

mp.register_event("file-loaded", function()
	schedule_refresh()
end)

mp.add_timeout(0.1, safe_refresh_prefixes)
