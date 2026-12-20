#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

# Toggle waybar visibility and keep the shared state file in sync, so the
# auto-hide loop and manual toggles agree on the bar's visibility.

SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=home/dot_config/hypr/scripts/waybar-state.sh
. "$SCRIPT_DIR/waybar-state.sh"

if [ "$(cat "$STATE" 2>/dev/null)" = "hidden" ]; then
	echo shown >"$STATE"
else
	echo hidden >"$STATE"
fi

pkill -USR1 waybar
