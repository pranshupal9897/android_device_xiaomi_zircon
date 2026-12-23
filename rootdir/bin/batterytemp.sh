#!/vendor/bin/sh
# Fallback battery thermal logger helper for zircon
TEMP_NODE="/sys/class/power_supply/battery/temp"
if [ -r "$TEMP_NODE" ]; then
    cat "$TEMP_NODE"
fi
