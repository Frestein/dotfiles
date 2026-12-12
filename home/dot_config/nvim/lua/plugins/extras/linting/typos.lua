return {
	"neovim/nvim-lspconfig",
	optional = true,
	---@class PluginLspOpts
	opts = {
		---@type lspconfig.options
		servers = {
			typos_lsp = {
				init_options = {
					diagnosticSeverity = "Info",
				},
			},
		},
	},
}
