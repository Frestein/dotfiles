local lsp = vim.g.lazyvim_python_lsp or "pyright"

local settings
if lsp == "ty" then
	settings = {
		ty = {
			diagnosticMode = "workspace",
		},
	}
elseif lsp == "basedpyright" then
	settings = {
		basedpyright = {
			analysis = {
				diagnosticMode = "workspace",
				typeCheckingMode = "off",
			},
		},
	}
else
	settings = {
		python = {
			analysis = {
				diagnosticMode = "workspace",
				typeCheckingMode = "off",
			},
		},
	}
end

return {
	recommended = function()
		return LazyVim.extras.wants {
			ft = "python",
			root = {
				"pyproject.toml",
				"setup.py",
				"setup.cfg",
				"requirements.txt",
				"Pipfile",
				"pyrightconfig.json",
			},
		}
	end,

	{
		"neovim/nvim-lspconfig",
		optional = true,
		opts = {
			servers = {
				[lsp] = {
					settings = settings,
				},
			},
		},
	},

	{
		"mfussenegger/nvim-lint",
		optional = true,
		opts = {
			linters_by_ft = {
				python = { "ruff" },
			},
		},
	},

	{
		"stevearc/conform.nvim",
		optional = true,
		cmd = "ConformInfo",
		---@module "conform"
		---@type conform.setupOpts
		opts = {
			formatters_by_ft = {
				python = { "ruff_format", "ruff_organize_imports", "ruff_fix" },
			},
		},
	},
}
