#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Toggle the Waybar auto-hide lock and report its state to Waybar.

SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=home/dot_config/waybar/scripts/auto-hide/state.sh
. "$SCRIPT_DIR/state.sh"

WAYBAR_SIGNAL=8

usage() {
	cat <<EOF
Usage: ${0##*/} [--status|--toggle|--help]

Options:
  --status   Print Waybar JSON with the current lock state
  --toggle   Toggle the lock and refresh Waybar (default)
  --help     Show this help
EOF
}

print_status() {
	if [ -f "$LOCK" ]; then
		printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' \
			"" "<b>Waybar auto-hide</b> <span foreground='#fabd2f'>locked</span>" "locked"
	else
		printf '{"text":"","tooltip":"%s","class":"%s"}\n' \
			"<b>Waybar auto-hide</b> <span foreground='#83a598'>unlocked</span>" "unlocked"
	fi
}

toggle_lock() {
	if [ -f "$LOCK" ]; then
		rm -f "$LOCK"
	else
		touch "$LOCK"
	fi

	pkill -SIGRTMIN+"$WAYBAR_SIGNAL" waybar >/dev/null 2>&1 || true
}

case ${1:-} in
--status) print_status ;;
--toggle | "") toggle_lock ;;
--help | -h) usage ;;
*)
	printf 'Invalid option: %s\n' "$1" >&2
	usage >&2
	exit 1
	;;
esac
