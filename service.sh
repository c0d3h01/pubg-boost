#!/system/bin/sh
# Runs at late_start. Boosts only while a PUBG-family game is the top app, restores on exit.
MODDIR=${0%/*}
LOG=$MODDIR/boost.log
GAMES="com.pubg.imobile com.tencent.ig com.pubg.krmobile com.vng.pubgmobile com.rekoo.pubgm com.tencent.tmgp.pubgmhd"

# OEM touch "game mode" nodes (raise touch report rate). Missing ones are skipped.
TOUCH_NODES="/proc/touchpanel/game_switch_enable /sys/devices/virtual/touch/touch_dev/bump_sample_rate"

until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done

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
  for n in $TOUCH_NODES; do [ -w "$n" ] && echo 1 > "$n"; done
  for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -f "$MODDIR/gov.$(basename $p)" ] || cat "$p/scaling_governor" > "$MODDIR/gov.$(basename $p)"
    echo performance > "$p/scaling_governor" 2>/dev/null
  done
}

boost_off() {
  echo "$(date) off" >> "$LOG"
  for n in $TOUCH_NODES; do [ -w "$n" ] && echo 0 > "$n"; done
  for f in "$MODDIR"/gov.policy*; do
    [ -f "$f" ] || continue
    cat "$f" > "/sys/devices/system/cpu/cpufreq/${f##*gov.}/scaling_governor" 2>/dev/null
    rm -f "$f"
  done
}

# Clean leftovers from a crash/reboot mid-game.
boost_off
active=""
while true; do
  g=$(top_game)
  if [ -n "$g" ] && [ -z "$active" ]; then boost_on "$g"; active=$g
  elif [ -z "$g" ] && [ -n "$active" ]; then boost_off; active=""
  fi
  sleep 3
done
