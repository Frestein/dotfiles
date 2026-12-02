---@type snacks.dashboard.Item[]
local keys = {
	{ icon = "󰦛 ", key = "s", desc = "Restore", action = ":lua require('persistence').load { last = true }" },
	{ icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
	{ icon = " ", key = "r", desc = "Recent", action = ":lua Snacks.dashboard.pick('oldfiles')" },
	{ icon = "󱐁 ", key = "z", desc = "Zoxide", action = ":lua Snacks.picker.zoxide()" },
	{ icon = " ", key = "S", desc = "Sessions", action = ":lua require('persistence').select()" },
	{ icon = " ", key = "b", desc = "Keymaps", action = ":lua Snacks.dashboard.pick('keymaps')" },
	{ icon = " ", key = "x", desc = "Extras", action = ":LazyExtras" },
}

local function startup()
	local stats = require("lazy").stats()
	local ms = math.floor(stats.startuptime)

	return {
		align = "center",
		text = {
			{ " Loaded ", hl = "footer" },
			{ stats.loaded .. "/" .. stats.count, hl = "special" },
			{ " plugins in ", hl = "footer" },
			{ ms .. "ms", hl = "special" },
		},
	}
end

local function merge_keys(default_keys, user_keys)
	local map = {}

	for _, k in ipairs(default_keys or {}) do
		map[k.key] = k
	end

	for _, uk in ipairs(user_keys) do
		map[uk.key] = uk
	end

	local merged = {}
	for _, v in pairs(map) do
		table.insert(merged, v)
	end

	return merged
end

local function order_keys(merged_keys, order)
	local order_map = {}

	for i, key in ipairs(order) do
		order_map[key] = i
	end

	table.sort(merged_keys, function(a, b)
		local ia = order_map[a.key] or (#order + 1)
		local ib = order_map[b.key] or (#order + 1)
		return ia < ib
	end)

	return merged_keys
end

return {
	"folke/snacks.nvim",
	optional = true,
	opts = function(_, opts)
		local merged = merge_keys(opts.dashboard and opts.dashboard.preset and opts.dashboard.preset.keys or {}, keys)
		local desired_order = { "s", "p", "n", "f", "g", "r", "z", "S", "c", "b", "x", "l", "q" }

		opts.dashboard = opts.dashboard or {}
		opts.dashboard.preset = opts.dashboard.preset or {}
		opts.dashboard.preset.keys = order_keys(merged, desired_order)

		opts.dashboard.sections = {
			{ section = "header" },
			{ section = "keys", gap = 1, padding = 1 },
			{ startup },
		}

		if vim.tbl_contains(LazyVim.config.json.data.extras, "plugins.extras.ui.seasonal-headers") then
			opts.dashboard.preset.header = require("seasonal-headers").get_header()
		end

		return opts
	end,
}
