-- Unified MRU history for regular and special workspaces.
--
-- Hyprland's `workspace previous` only tracks regular workspaces. This module
-- keeps both kinds in one history so Alt-Tab can treat full-window special
-- workspaces as regular context peers. Transient specials can be configured
-- to stay out of the history.

local M = {}

local MAX_HISTORY = 50

local history = {}
local suppressed = false
local transient_specials = {}

local function is_transient(name)
	return transient_specials[name] == true
end

local function is_transient_context(context)
	return context.kind == "special" and is_transient(context.name)
end

---Mark special workspaces that should stay out of the Alt-Tab history.
---Names may be given with or without the `special:` prefix.
---@param names string[]
function M.set_transient_specials(names)
	transient_specials = {}
	for _, name in ipairs(names) do
		transient_specials[name:gsub("^special:", "")] = true
	end

	for i = #history, 1, -1 do
		if is_transient_context(history[i]) then
			table.remove(history, i)
		end
	end
end

local function context_key(kind, address)
	return kind .. ":" .. address
end

---@param ws table|nil
---@return table|nil
local function regular_context(ws)
	if not ws then
		return nil
	end

	return {
		kind = "regular",
		key = context_key("regular", ws.addressable_name),
		selector = ws.addressable_name,
	}
end

---@param ws table|nil
---@return table|nil
local function special_context(ws)
	if not ws then
		return nil
	end

	local name = ws.name:match "^special:(.+)$" or ws.name
	return {
		kind = "special",
		key = context_key("special", name),
		name = name,
		selector = "special:" .. name,
	}
end

---@return table|nil
local function current_context()
	local monitor = hl.get_active_monitor()
	if not monitor then
		return nil
	end

	local special = hl.get_active_special_workspace(monitor)
	if special then
		return special_context(special)
	end

	return regular_context(hl.get_active_workspace(monitor))
end

---@param context table|nil
local function record(context)
	if not context then
		return
	end

	if is_transient_context(context) then
		return
	end

	for i = #history, 1, -1 do
		if history[i].key == context.key then
			table.remove(history, i)
		end
	end

	table.insert(history, 1, context)

	if #history > MAX_HISTORY then
		history[MAX_HISTORY + 1] = nil
	end
end

---@param fn function
local function guarded(fn)
	local was_suppressed = suppressed
	suppressed = true
	local ok, err = pcall(fn)
	suppressed = was_suppressed
	if not ok then
		error(err)
	end
end

---@param context table
local function focus_special(context)
	guarded(function()
		hl.dispatch(hl.dsp.focus { workspace = context.selector })
	end)
	record(context)
end

---@return table|nil
local function sync_current()
	local actual = current_context()
	if not actual then
		return history[1]
	end

	if is_transient_context(actual) then
		return actual
	end

	if not history[1] or history[1].key ~= actual.key then
		record(actual)
	else
		history[1] = actual
	end

	return actual
end

---@param context table
local function leave_special(context)
	local monitor = hl.get_active_monitor()
	local base = monitor and regular_context(hl.get_active_workspace(monitor)) or nil
	if base then
		M.focus_workspace(base.selector)
		return
	end

	guarded(function()
		hl.dispatch(hl.dsp.workspace.toggle_special(context.name))
	end)
	sync_current()
end

---@param selector string
function M.focus_workspace(selector)
	guarded(function()
		local current = sync_current()
		if current and current.kind == "special" then
			hl.dispatch(hl.dsp.workspace.toggle_special(current.name))
		end
		hl.dispatch(hl.dsp.focus { workspace = selector })
	end)

	sync_current()
end

---@param name string
function M.open_special(name)
	name = name:gsub("^special:", "")

	local current = sync_current()
	if current and current.kind == "special" and current.name == name then
		if is_transient(name) then
			leave_special(current)
		else
			M.back()
		end
		return
	end

	focus_special {
		kind = "special",
		key = context_key("special", name),
		name = name,
		selector = "special:" .. name,
	}
end

function M.back()
	local current = sync_current()
	local previous = history[2]

	if not previous then
		if current and current.kind == "special" then
			leave_special(current)
		else
			M.focus_workspace "previous"
		end
		return
	end

	if previous.kind == "special" then
		focus_special(previous)
	else
		M.focus_workspace(previous.selector)
	end
end

hl.on("workspace.active", function(ws)
	if suppressed then
		return
	end

	local monitor = hl.get_active_monitor()
	if not monitor or ws.monitor ~= monitor then
		return
	end

	-- The regular workspace changed underneath an open special. The special
	-- remains the visible context; its close event will record the new base.
	if hl.get_active_special_workspace(monitor) then
		return
	end

	record(regular_context(ws))
end)

hl.on("workspace.special_active", function(ws, monitor)
	if suppressed then
		return
	end

	if monitor ~= hl.get_active_monitor() then
		return
	end

	if ws then
		record(special_context(ws))
	else
		record(regular_context(hl.get_active_workspace(monitor)))
	end
end)

-- Seed the current context when the config loads. If Hyprland is not ready
-- yet, the first public call or event will populate the history.
local initial = current_context()
if initial then
	record(initial)
end

return M
