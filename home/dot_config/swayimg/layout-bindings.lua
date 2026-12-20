-- SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Mirror key bindings between the US and Russian (ЙЦУКЕН) layouts.

-- Only mirror keys that produce Cyrillic keysyms in the Russian layout.
-- Mirroring Latin punctuation would collide with other physical keys in the
-- US layout.
local ru_keys = {
	grave = "Cyrillic_io",
	q = "Cyrillic_shorti",
	w = "Cyrillic_tse",
	e = "Cyrillic_u",
	r = "Cyrillic_ka",
	t = "Cyrillic_ie",
	y = "Cyrillic_en",
	u = "Cyrillic_ghe",
	i = "Cyrillic_sha",
	o = "Cyrillic_shcha",
	p = "Cyrillic_ze",
	bracketleft = "Cyrillic_ha",
	bracketright = "Cyrillic_hardsign",
	a = "Cyrillic_ef",
	s = "Cyrillic_yeru",
	d = "Cyrillic_ve",
	f = "Cyrillic_a",
	g = "Cyrillic_pe",
	h = "Cyrillic_er",
	j = "Cyrillic_o",
	k = "Cyrillic_el",
	l = "Cyrillic_de",
	semicolon = "Cyrillic_zhe",
	apostrophe = "Cyrillic_e",
	z = "Cyrillic_ya",
	x = "Cyrillic_che",
	c = "Cyrillic_es",
	v = "Cyrillic_em",
	b = "Cyrillic_i",
	n = "Cyrillic_te",
	m = "Cyrillic_softsign",
	comma = "Cyrillic_be",
	period = "Cyrillic_yu",
}

local function mirror_key(key)
	local mods, base = key:match("^(.-)([^+]+)$")
	if not base then
		return nil
	end

	local mapped = ru_keys[base]
	if mapped then
		return mods .. mapped
	end
	return nil
end

local function expand_keys(keys)
	if type(keys) == "string" then
		local mirror = mirror_key(keys)
		if mirror then
			return { keys, mirror }
		end
		return keys
	end

	local expanded, seen = {}, {}
	for _, key in ipairs(keys) do
		if not seen[key] then
			expanded[#expanded + 1] = key
			seen[key] = true
		end

		local mirror = mirror_key(key)
		if mirror and not seen[mirror] then
			expanded[#expanded + 1] = mirror
			seen[mirror] = true
		end
	end
	return expanded
end

local function install_mode(mode)
	local on_key = mode.on_key
	mode.on_key = function(keys, fn)
		on_key(expand_keys(keys), fn)
	end
end

local M = {}

function M.install()
	install_mode(swayimg.viewer)
	install_mode(swayimg.slideshow)
	install_mode(swayimg.gallery)
end

return M
