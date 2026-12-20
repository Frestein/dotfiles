#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

# Force waybar visible if the shared state says it is hidden; run as the
# auto-hide service's ExecStopPost so disabling auto-hide never leaves the
# bar stuck off-screen.

SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=home/dot_config/hypr/scripts/waybar-state.sh
. "$SCRIPT_DIR/waybar-state.sh"

if [ "$(cat "$STATE" 2>/dev/null)" = "hidden" ]; then
	echo shown >"$STATE"
	pkill -USR1 waybar
fi
