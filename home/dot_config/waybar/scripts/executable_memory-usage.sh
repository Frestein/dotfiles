#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Print combined RAM and swap usage for Waybar as JSON with a threshold class.

free | awk -v mode="${1:-}" '
/Mem|Swap/ { used += $3; total += $2 }
END {
  percentage = (total > 0 ? int(used / total * 100) : 0)
  class = (percentage >= 90 ? "critical" : (percentage >= 75 ? "warning" : "normal"))
  if (mode == "--hover") {
    if (percentage < 75) {
      printf "{\"text\":\"%d%%\",\"class\":\"normal\"}\n", percentage
    } else {
      printf "{\"text\":\"\"}\n"
    }
  } else if (percentage >= 75) {
    printf "{\"text\":\"%d%% \",\"class\":\"%s\"}\n", percentage, class
  } else {
    printf "{\"text\":\"\",\"class\":\"normal\"}\n"
  }
}
'
