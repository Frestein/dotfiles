#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Print combined RAM and swap usage as a percentage for Waybar.

free | awk '
/Mem|Swap/ { used += $3; total += $2 }
END { print (total > 0 ? int(used / total * 100) : 0) }
'
