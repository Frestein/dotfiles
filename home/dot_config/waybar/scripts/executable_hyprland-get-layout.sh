#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

LAYOUT=$(hyprctl activeworkspace -j | jq -r '.tiledLayout')

if [ "$LAYOUT" = "monocle" ]; then
	printf '%s\n' '{"text": "M", "tooltip": "<b>Layout</b> <span foreground=\"#fabd2f\">Monocle</span>\n<span foreground=\"#83a598\">Click:</span> switch to Dwindle", "class": "monocle"}'
else
	printf '%s\n' '{"text": "D", "tooltip": "<b>Layout</b> <span foreground=\"#83a598\">Dwindle</span>\n<span foreground=\"#83a598\">Click:</span> switch to Monocle", "class": "dwindle"}'
fi
