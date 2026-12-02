return {
	"mikavilpas/yazi.nvim",
	version = "*",
	event = "VeryLazy",
	keys = {
		{ "<leader>e", "<cmd>Yazi<cr>", desc = "Yazi (current file)" },
		{ "<leader>E", "<cmd>Yazi cwd<cr>", desc = "Yazi (cwd)" },
		{ "<C-up>", "<cmd>Yazi toggle<cr>", desc = "Yazi (resume)" },
	},
	opts = {
		integrations = {
			grep_in_directory = "snacks.picker",
			grep_in_selected_files = "snacks.picker",
		},
	},
}
