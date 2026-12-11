#!/system/bin/sh
STATE=/data/adb/modules/pubg_boost/saved.state
[ -f "$STATE" ] && while read -r path val; do echo "$val" > "$path" 2>/dev/null; done < "$STATE"
