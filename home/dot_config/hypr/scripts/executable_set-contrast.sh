#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

# Wait for DDC reads, then write twice: a same-value write can report success
# while the monitor applies it only after it has settled post-DPMS.
for _ in {1..20}; do
	if ddcutil --maxtries 1,1,1 getvcp 12 > /dev/null 2>&1; then
		break
	fi
	sleep 0.2
done

for delay in 0 0.5; do
	if [ "$delay" != 0 ]; then
		sleep "$delay"
	fi
	for _ in {1..5}; do
		if ddcutil setvcp 12 79 > /dev/null 2>&1; then
			logger -t set-contrast -- "contrast write ok after ${delay}s"
			break
		fi
		sleep 0.3
	done
done
