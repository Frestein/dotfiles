# shellcheck shell=sh
# Shared runtime paths for Waybar autohide state.

: "${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"

# shellcheck disable=SC2034 # Consumed by the scripts that source this file.
LOCK="$XDG_RUNTIME_DIR/waybar-autohide.lock"
# shellcheck disable=SC2034
STATE="$XDG_RUNTIME_DIR/waybar-autohide.state"
