#!/system/bin/sh
# Runs at late_start. Boosts only while a PUBG-family game is the top app, restores on exit.
MODDIR=${MODDIR:-${0%/*}}
LOG=$MODDIR/boost.log
STATE=$MODDIR/saved.state   # "path original_value" per line, used to restore
MEMINFO=${MEMINFO:-/proc/meminfo}
RAM_LOW_PCT=15     # reclaim when MemAvailable drops below this % of MemTotal
RAM_COOLDOWN=60    # min seconds between reclaims, so killed apps restarting can't cause a kill loop
GAMES="com.pubg.imobile com.tencent.ig com.pubg.krmobile com.vng.pubgmobile com.rekoo.pubgm com.tencent.tmgp.pubgmhd"

# OEM touch "game mode" nodes (raise touch report rate). Missing ones are skipped.
TOUCH_NODES="/proc/touchpanel/game_switch_enable /sys/devices/virtual/touch/touch_dev/bump_sample_rate"

# Write a value to a sysfs/procfs node, saving the original once so boost_off can restore it.
set_node() {
  [ -w "$1" ] || return 0
  grep -q "^$1 " "$STATE" 2>/dev/null || echo "$1 $(cat "$1")" >> "$STATE"
  echo "$2" > "$1" 2>/dev/null
}

# Same for an Android setting ("namespace key"); saved as "settings:ns:key value".
set_setting() {
  grep -q "^settings:$1:$2 " "$STATE" 2>/dev/null || echo "settings:$1:$2 $(settings get "$1" "$2")" >> "$STATE"
  settings put "$1" "$2" "$3"
}

# Set a devfreq/cpufreq governor only if the node offers it.
set_gov() {
  if grep -qw "$2" "${1%/*}/available_governors" "${1%/*}/scaling_available_governors" 2>/dev/null; then
    set_node "$1" "$2"
  fi
}

mem_avail_mb() { awk '/^MemAvailable:/{print int($2/1024)}' "$MEMINFO"; }

# True when MemAvailable < RAM_LOW_PCT % of MemTotal.
mem_low() {
  awk -v p="$RAM_LOW_PCT" '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{exit !(a*100 < t*p)}' "$MEMINFO"
}

# Free RAM for the game: kill only cached/background processes Android marks safe to kill
# (no foreground app, music service or anything with unsaved state), then defragment memory.
ram_boost() {
  before=$(mem_avail_mb)
  am kill-all 2>/dev/null
  [ -w /proc/sys/vm/compact_memory ] && echo 1 > /proc/sys/vm/compact_memory
  echo "$(date) ram: ${before}MB -> $(mem_avail_mb)MB free" >> "$LOG"
  last_ram=$(date +%s)
}

top_game() {
  # top-app cpuset holds the foreground app's processes; cheaper than dumpsys.
  for pid in $(cat /dev/cpuset/top-app/cgroup.procs 2>/dev/null); do
    cmd=$(tr '\0' '\n' < /proc/$pid/cmdline 2>/dev/null | head -n1)
    for g in $GAMES; do [ "$cmd" = "$g" ] && { echo "$g"; return; }; done
  done
}

boost_on() {
  echo "$(date) on: $1" >> "$LOG"
  cmd game mode performance "$1" 2>/dev/null
  ram_boost  # start the match with free RAM

  for n in $TOUCH_NODES; do set_node "$n" 1; done

  # CPU: max clocks on all clusters.
  for p in /sys/devices/system/cpu/cpufreq/policy*; do set_gov "$p/scaling_governor" performance; done

  # Scheduler: favour the foreground app (uclamp on 5.x kernels, schedtune on 4.x).
  set_node /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 1
  set_node /dev/stune/top-app/schedtune.prefer_idle 1
  set_node /dev/stune/top-app/schedtune.boost 20

  # GPU: Adreno (kgsl) and Mali/MediaTek devfreq to performance governor.
  for g in /sys/class/devfreq/*kgsl*/governor /sys/class/devfreq/*mali*/governor /sys/class/devfreq/*gpu*/governor \
           /sys/class/kgsl/kgsl-3d0/devfreq/governor; do
    set_gov "$g" performance
  done
  # Adreno: keep GPU clock on between frames (cuts wake-up latency).
  set_node /sys/class/kgsl/kgsl-3d0/force_clk_on 1
  set_node /sys/class/kgsl/kgsl-3d0/idle_timer 1000
  set_node /sys/class/kgsl/kgsl-3d0/force_bus_on 1
  set_node /sys/class/kgsl/kgsl-3d0/bus_split 0

  # Background apps: confine to the little cluster so big cores stay free for the game.
  little=$(tr ' ' ',' < /sys/devices/system/cpu/cpufreq/policy0/related_cpus 2>/dev/null)
  if [ -n "$little" ]; then
    set_node /dev/cpuset/background/cpus "$little"
    set_node /dev/cpuset/system-background/cpus "$little"
  fi

  # Kernel: less logging/stat overhead, keep file cache (game assets) longer.
  set_node /proc/sys/kernel/printk "0 0 0 0"
  set_node /proc/sys/kernel/sched_schedstats 0
  set_node /proc/sys/vm/stat_interval 10
  set_node /proc/sys/vm/vfs_cache_pressure 50

  # Storage: no entropy/stat accounting, finish I/O on the issuing core, larger read-ahead for asset loads.
  for q in /sys/block/sd?/queue /sys/block/mmcblk?/queue; do
    set_node "$q/iostats" 0
    set_node "$q/add_random" 0
    set_node "$q/rq_affinity" 2
    set_node "$q/read_ahead_kb" 512
  done

  # Display: pin refresh rate to the panel max so it never drops mid-match.
  peak=$(settings get system peak_refresh_rate)
  case "$peak" in ''|null) ;; *) set_setting system min_refresh_rate "$peak" ;; esac
}

boost_off() {
  [ -f "$STATE" ] || return 0
  echo "$(date) off" >> "$LOG"
  while read -r path val; do
    case "$path" in
      settings:*)
        ns=${path#settings:}; key=${ns#*:}; ns=${ns%%:*}
        if [ "$val" = null ]; then settings delete "$ns" "$key"; else settings put "$ns" "$key" "$val"; fi ;;
      *) echo "$val" > "$path" 2>/dev/null ;;
    esac
  done < "$STATE"
  rm -f "$STATE"
}

[ -n "$BOOST_LIB" ] && return 0  # sourced by tests: functions only

until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
boost_off  # restore leftovers from a crash/reboot mid-game
active="" last_ram=0
while true; do
  g=$(top_game)
  if [ -n "$g" ] && [ -z "$active" ]; then boost_on "$g"; active=$g
  elif [ -z "$g" ] && [ -n "$active" ]; then boost_off; active=""
  elif [ -n "$active" ] && [ $(( $(date +%s) - last_ram )) -ge $RAM_COOLDOWN ] && mem_low; then
    ram_boost
  fi
  sleep 3
done
