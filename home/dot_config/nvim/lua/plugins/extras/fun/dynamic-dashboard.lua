return {
	"folke/snacks.nvim",
	optional = true,
	opts = function(_, opts)
		opts.dashboard = opts.dashboard or {}
		opts.dashboard.preset = opts.dashboard.preset or {}
		opts.dashboard.preset.header = require("seasonal-headers").get_header()

		return opts
	end,
}
