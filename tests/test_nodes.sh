#!/bin/sh
# Self-check: set_node/set_gov save originals and boost_off restores them.
set -e
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export MODDIR=$T BOOST_LIB=1
. "$(dirname "$0")/../service.sh"
mkdir -p "$T/gpu" && echo "msm-adreno-tz" > "$T/gpu/governor" && echo "msm-adreno-tz performance" > "$T/gpu/available_governors"
echo 0 > "$T/touch"
# stub Android settings CLI with files
settings() { case $1 in get) cat "$T/set.$2.$3" 2>/dev/null || echo null;; put) echo "$4" > "$T/set.$2.$3";; delete) rm -f "$T/set.$2.$3";; esac; }
echo 60 > "$T/set.system.peak_refresh_rate"
set_node "$T/touch" 1; set_node "$T/touch" 1   # second write must not overwrite saved original
set_gov "$T/gpu/governor" performance
set_gov "$T/gpu/governor" bogus                 # unavailable governor is ignored
printf '4\t4\t1\t7\n' > "$T/printk"; set_node "$T/printk" "0 0 0 0"
set_setting system min_refresh_rate 120          # key absent before: restore must delete it
set_setting system peak_refresh_rate 120
[ "$(cat "$T/touch")" = 1 ] && [ "$(cat "$T/gpu/governor")" = performance ]
boost_off
[ "$(cat "$T/touch")" = 0 ] && [ "$(cat "$T/gpu/governor")" = msm-adreno-tz ] && [ ! -f "$STATE" ] \
  && [ "$(cat "$T/printk")" = "$(printf '4\t4\t1\t7')" ] \
  && [ ! -f "$T/set.system.min_refresh_rate" ] && [ "$(cat "$T/set.system.peak_refresh_rate")" = 60 ]
# RAM: 1000MB avail of 8000MB total is 12.5% -> low; 2000MB is 25% -> not low
printf 'MemTotal: 8192000 kB\nMemFree: 1 kB\nMemAvailable: 1024000 kB\n' > "$T/mi"; MEMINFO=$T/mi
mem_low && [ "$(mem_avail_mb)" = 1000 ]
printf 'MemTotal: 8192000 kB\nMemAvailable: 2048000 kB\n' > "$T/mi"
! mem_low
am() { echo "$*" > "$T/am"; }
ram_boost && [ "$(cat "$T/am")" = kill-all ] && [ -n "$last_ram" ] && grep -q 'ram: 2000MB' "$T/boost.log"
echo PASS
