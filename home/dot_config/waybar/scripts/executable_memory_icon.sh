#!/usr/bin/env sh
# Print combined RAM and swap usage as a percentage for Waybar.

free | awk '
/Mem|Swap/ { used += $3; total += $2 }
END { print (total > 0 ? int(used / total * 100) : 0) }
'
