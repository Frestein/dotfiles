#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Report mako notification state for Waybar.

if ! command -v makoctl >/dev/null 2>&1; then
	printf '\n'
	exit 0
fi

mode=$(makoctl mode 2>/dev/null)

if printf '%s\n' "$mode" | grep -q dnd; then
	count=$(makoctl list -j 2>/dev/null | jq length 2>/dev/null)
	if [ -n "$count" ] && [ "$count" -gt 0 ] 2>/dev/null; then
		printf ' %s\n' "$count"
	else
		printf '\n'
	fi
else
	printf '\n'
fi
