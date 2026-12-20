-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
local ENTRIES = {
	{ on = "h", desc = "Home", dir = "~/" },
	{ on = "d", desc = "Downloads", dir = "~/Downloads" },
	{ on = "D", desc = "Documents", dir = "~/Documents" },
	{ on = "v", desc = "Videos", dir = "~/Videos" },
	{ on = "m", desc = "Music", dir = "~/Music" },
	{ on = "c", desc = "Config", dir = "~/.config" },
	{ on = "C", desc = "Dotfiles", dir = "~/.local/share/chezmoi/home/dot_config" },
	{ on = "p", desc = "Pictures", dir = "~/Pictures" },
	{ on = "P", desc = "Projects", dir = "~/Projects" },
	{ on = "M", desc = "Drives", dir = "/mnt" },
}

return {
	entry = function()
		local idx = ya.which { cands = ENTRIES }
		if not idx then
			return
		end

		ya.emit("cd", { ENTRIES[idx].dir })
	end,
}
