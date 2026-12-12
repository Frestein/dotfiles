local fs = require "utils.fs"

local function find_selene_config(filename)
	return vim.fs.find({ "selene.toml", ".selene.toml" }, {
		path = vim.fs.dirname(filename),
		upward = true,
	})[1]
end

local plugins = {
	recommended = function()
		return LazyVim.extras.wants {
			ft = "lua",
			root = {
				".luarc.json",
				"stylua.toml",
				"selene.toml",
			},
		}
	end,

	{
		"mfussenegger/nvim-lint",
		optional = true,
		opts = {
			linters_by_ft = {
				lua = { "selene" },
			},
			---@type table<string, table>
			linters = {
				selene = {
					condition = function(ctx)
						return find_selene_config(ctx.filename) ~= nil
					end,
					args = {
						"--config",
						function()
							return find_selene_config(vim.api.nvim_buf_get_name(0)) or "selene.toml"
						end,
						"--display-style",
						"json",
						"-",
					},
				},
			},
		},
	},
}

---@param plugin LazyPluginSpec
local function add_plugin(plugin)
	table.insert(plugins, plugin)
end

if fs.exists "mpv" then
	add_plugin {
		"Frestein/mpv-types-lua",
		name = "mpv-types",
	}

	add_plugin {
		"folke/lazydev.nvim",
		optional = true,
		opts = function(_, opts)
			opts.library = opts.library or {}
			table.insert(opts.library, { path = "mpv-types/types", words = { "mp" } })
		end,
	}
end

return plugins
