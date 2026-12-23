--- @sync entry
-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
return {
	entry = function()
		local h = cx.active.current.hovered
		ya.emit("tab_create", h and h.cha.is_dir and { h.url } or { current = true })
	end,
}
