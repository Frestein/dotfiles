return {
	"Frestein/seasonal-headers.nvim",
	url = "https://codeberg.org/Frestein/seasonal-headers.nvim.git",
	version = "v0.2.0",
	opts = {
		themes = {
			{ theme = "birthday", month = 2, day = 22 },
			{ theme = "valentines_day", month = 2, day = 14 },
			{ theme = "halloween", month = 10, day = 31 },
			{
				theme = "starwars",
				from = { month = 11, day = 1 },
				to = { month = 11, day = 30 },
			},
			{
				theme = "xmas",
				from = { month = 12, day = 28 },
				to = { month = 1, day = 14 },
			},
			{
				theme = "anime",
				from = { month = 1, day = 1 },
				to = { month = 12, day = 31 },
				include = { "6", "11", "13", "15", "16" },
			},
		},
	},
}
