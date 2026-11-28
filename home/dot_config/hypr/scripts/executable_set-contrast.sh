#!/usr/bin/env bash

# Poll the monitor with a lightweight DDC read instead of sleeping blindly.
# A successful getvcp means I2C communication is up after DPMS resume.
for _ in {1..20}; do
    if ddcutil --maxtries 1,1,1 getvcp 12 >/dev/null 2>&1; then
        exec ddcutil setvcp 12 79
    fi
    sleep 0.2
done

# Best effort if the monitor never answered.
exec ddcutil setvcp 12 79
