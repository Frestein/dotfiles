return {
	"neovim/nvim-lspconfig",
	optional = true,
	event = { "BufReadPre", "BufNewFile", "BufWritePre" },
	---@class PluginLspOpts
	opts = {
		---@type vim.diagnostic.Opts
		diagnostics = {
			virtual_text = { prefix = "" },
		},
	},
}
