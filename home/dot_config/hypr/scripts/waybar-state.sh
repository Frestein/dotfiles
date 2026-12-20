# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# shellcheck shell=sh
# Shared runtime paths for Waybar auto-hide state.

: "${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"

# shellcheck disable=SC2034 # Consumed by the scripts that source this file.
LOCK="$XDG_RUNTIME_DIR/waybar-auto-hide.lock"
# shellcheck disable=SC2034
STATE="$XDG_RUNTIME_DIR/waybar-auto-hide.state"
