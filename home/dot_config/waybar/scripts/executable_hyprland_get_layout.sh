#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

LAYOUT=$(hyprctl activeworkspace -j | jq -r '.tiledLayout')

if [ "$LAYOUT" = "monocle" ]; then
	echo '{"text": " Monocle", "tooltip": "Change to Dwindle"}'
else
	echo '{"text": " Dwindle", "tooltip": "Change to Monocle"}'
fi
