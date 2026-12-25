#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Report mako notification state, active items and history for Waybar.

MAX_NOTIFICATIONS=5
MAX_BODY_CHARS=200

if ! command -v makoctl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
	printf '%s\n' '{"text":"󰂚","class":"normal","tooltip":"<b>Notifications</b>\nUnavailable"}'
	exit 0
fi

mode=$(makoctl mode 2>/dev/null)
if printf '%s\n' "$mode" | grep -q dnd; then
	state=dnd
else
	state=normal
fi

active=$(makoctl list -j 2>/dev/null)
history=$(makoctl history -j 2>/dev/null)
if ! printf '%s' "$active" | jq -e 'type == "array"' >/dev/null 2>&1; then
	active='[]'
fi
if ! printf '%s' "$history" | jq -e 'type == "array"' >/dev/null 2>&1; then
	history='[]'
fi

jq -cn \
	--arg mode "$state" \
	--argjson active "$active" \
	--argjson history "$history" \
	--argjson limit "$MAX_NOTIFICATIONS" \
	--argjson body_limit "$MAX_BODY_CHARS" '
  def clip($n): if length > $n then .[0:$n] + "…" else . end;
  def clean: gsub("\\s+"; " ") | sub("^ +"; "") | sub(" +$"; "");
  def render($body_limit):
    (.app_name // "" | clean | clip(40)) as $app
    | (.summary // "" | clean | clip(80)) as $summary
    | (.body // "" | clean | clip($body_limit)) as $body
    | (if (.urgency // "") == "critical"
       then "<span foreground=\"#fb4934\">" + ($summary | @html) + "</span>"
       else "<b>" + ($summary | @html) + "</b>" end) as $head
    | (if $app != ""
       then "<span foreground=\"#83a598\">" + ($app | @html) + "</span>  "
       else "" end) + $head
      + (if $body != "" then "\n" + ($body | @html) else "" end);
  ($active | length) as $active_total
  | (reduce ($active + $history)[] as $item ([];
      if any(.[]; (.id // -1) == ($item.id // -1)) then . else . + [$item] end)) as $deduped
  | ($deduped | sort_by(.id // 0) | reverse) as $sorted
  | ($sorted | length) as $total
  | ($sorted[0:$limit] | map(render($body_limit)) | join("\n\n")) as $items
  | (if $mode == "dnd" then " <span foreground=\"#fabd2f\">DND</span>" else "" end) as $dnd
  | (if $total == 0 then
       "<b>Notifications</b>" + $dnd + "\nNo notifications"
     else
       "<b>Notifications (" + ($total | tostring) + ")</b>" + $dnd + "\n" + $items
       + (if $total > $limit
          then "\n\n<span foreground=\"#83a598\">… and " + (($total - $limit) | tostring) + " more</span>"
          else "" end)
     end) as $tooltip
  | if $mode == "dnd" then
      if $active_total > 0 then
        {text: ("󰂛  " + ($active_total | tostring)), class: ["dnd", "has-count"], tooltip: $tooltip}
      else
        {text: "󰂛", class: ["dnd", "dnd-only"], tooltip: $tooltip}
      end
    else
      {text: "󰂚", class: "normal", tooltip: $tooltip}
    end
'
