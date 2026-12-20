-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- shader-profiles.lua
-- Persist manually selected GLSL shader presets per playlist or directory.
--
-- Bindings:
--   script-message shader-profiles-select <preset>

local utils = require("mp.utils")

local SHADER_DIR = "~~/shaders/"
local STATE_VERSION = 1

local function shaders(names)
	local list = {}
	for _, name in ipairs(names) do
		list[#list + 1] = SHADER_DIR .. name
	end
	return list
end

local PRESETS = {
	["anime4k-a"] = {
		message = "Anime4K: Mode A (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Restore_CNN_M.glsl",
			"Anime4K_Upscale_CNN_x2_M.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["anime4k-b"] = {
		message = "Anime4K: Mode B (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Restore_CNN_Soft_M.glsl",
			"Anime4K_Upscale_CNN_x2_M.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["anime4k-c"] = {
		message = "Anime4K: Mode C (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Upscale_Denoise_CNN_x2_M.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["anime4k-aa"] = {
		message = "Anime4K: Mode A+A (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Restore_CNN_M.glsl",
			"Anime4K_Upscale_CNN_x2_M.glsl",
			"Anime4K_Restore_CNN_S.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["anime4k-bb"] = {
		message = "Anime4K: Mode B+B (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Restore_CNN_Soft_M.glsl",
			"Anime4K_Upscale_CNN_x2_M.glsl",
			"Anime4K_Restore_CNN_Soft_S.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["anime4k-ca"] = {
		message = "Anime4K: Mode C+A (Fast)",
		shaders = shaders({
			"Anime4K_Clamp_Highlights.glsl",
			"Anime4K_Upscale_Denoise_CNN_x2_M.glsl",
			"Anime4K_AutoDownscalePre_x2.glsl",
			"Anime4K_AutoDownscalePre_x4.glsl",
			"Anime4K_Restore_CNN_S.glsl",
			"Anime4K_Upscale_CNN_x2_S.glsl",
		}),
	},
	["fsrcnnx"] = {
		message = "FSRCNNX enabled",
		shaders = shaders({ "FSRCNNX_x2_16-0-4-1.glsl" }),
	},
	["fsr"] = {
		message = "FSR enabled",
		shaders = shaders({ "FSR.glsl" }),
	},
	off = {
		message = "GLSL shaders cleared",
		shaders = {},
	},
}

local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then
	state_home = (os.getenv("HOME") or ".") .. "/.local/state"
end
local STATE_PATH = state_home .. "/mpv/shader-profiles.json"

local current_mode = "auto"
local desired_shaders = nil

local function normalize_path(path)
	if path:sub(1, 1) == "/" then
		return path
	end

	local cwd = mp.get_property("working-directory")
	if cwd and cwd ~= "" then
		return utils.join_path(cwd, path)
	end

	return path
end

local function media_key()
	local playlist_path = mp.get_property("playlist-path")
	if playlist_path and playlist_path ~= "" then
		return "playlist:" .. normalize_path(playlist_path)
	end

	local path = mp.get_property("path")
	if not path or path == "" or path == "-" then
		return nil
	end

	if path:match("^[%a][%w+.-]*://") then
		return "url:" .. path
	end

	local absolute = normalize_path(path)
	local dir = absolute:match("^(.*)/[^/]+$")
	if not dir or dir == "" then
		dir = "/"
	end
	return "dir:" .. dir
end

local function read_file(path)
	local file, err = io.open(path, "rb")
	if not file then
		return nil, err
	end
	local data = file:read("*a")
	file:close()
	return data
end

local function write_file(path, data)
	local file, err = io.open(path, "wb")
	if not file then
		return nil, err
	end
	local written, write_err = file:write(data)
	if not written then
		file:close()
		return nil, write_err
	end
	local closed, close_err = file:close()
	if not closed then
		return nil, close_err
	end
	return true
end

local function ensure_dir(path)
	local result = utils.subprocess({ args = { "mkdir", "-p", path }, playback_only = false })
	return result and result.status == 0
end

local function load_state()
	local data = read_file(STATE_PATH)
	if not data then
		return { version = STATE_VERSION, profiles = {} }
	end

	local parsed = utils.parse_json(data)
	if type(parsed) == "table" and type(parsed.profiles) == "table" then
		return parsed
	end

	return { version = STATE_VERSION, profiles = {} }
end

local function save_selection(key, preset_id)
	local state = load_state()
	state.version = STATE_VERSION
	if type(state.profiles) ~= "table" then
		state.profiles = {}
	end
	state.profiles[key] = preset_id

	local dir = STATE_PATH:match("^(.*)/[^/]+$")
	if dir and dir ~= "" and not ensure_dir(dir) then
		mp.msg.warn("Failed to create shader profile state directory: " .. dir)
		return
	end

	local json, json_err = utils.format_json(state)
	if not json then
		mp.msg.warn("Failed to encode shader profile state: " .. tostring(json_err))
		return
	end

	local tmp_path = STATE_PATH .. ".tmp"
	local written, write_err = write_file(tmp_path, json)
	if not written then
		mp.msg.warn("Failed to write shader profile state: " .. tostring(write_err))
		return
	end

	local renamed, rename_err = os.rename(tmp_path, STATE_PATH)
	if not renamed then
		os.remove(tmp_path)
		mp.msg.warn("Failed to replace shader profile state: " .. tostring(rename_err))
	end
end

local function same_shaders(left, right)
	if #left ~= #right then
		return false
	end
	for i = 1, #left do
		if left[i] ~= right[i] then
			return false
		end
	end
	return true
end

local function has_picture_video()
	local video = mp.get_property_native("current-tracks/video")
	return video ~= nil and not video.image and not video.albumart
end

local function apply_mode(mode)
	local preset = PRESETS[mode]
	if not preset then
		current_mode = "auto"
		desired_shaders = nil
		mp.set_property_native("glsl-shaders", {})
		mp.set_property("user-data/shader-profile", "auto")
		return
	end

	current_mode = mode
	desired_shaders = preset.shaders
	mp.set_property("user-data/shader-profile", mode)
	mp.set_property_native("glsl-shaders", desired_shaders)
end

local function restore_for_current_file()
	local key = media_key()
	local mode = "auto"

	if key then
		local state = load_state()
		local saved = state.profiles[key]
		if type(saved) == "string" and PRESETS[saved] then
			mode = saved
		end
	end

	apply_mode(mode)
end

mp.observe_property("glsl-shaders", "native", function(_, value)
	if current_mode == "auto" or not desired_shaders or not has_picture_video() then
		return
	end
	if type(value) ~= "table" then
		value = {}
	end
	if not same_shaders(value, desired_shaders) then
		mp.set_property_native("glsl-shaders", desired_shaders)
	end
end)

mp.register_event("file-loaded", restore_for_current_file)

mp.register_script_message("shader-profiles-select", function(preset_id)
	local preset = PRESETS[preset_id]
	if not preset then
		mp.msg.error("Unknown shader profile: " .. tostring(preset_id))
		return
	end

	local key = media_key()
	if key then
		save_selection(key, preset_id)
	end

	apply_mode(preset_id)
	mp.osd_message(preset.message, 2)
end)
