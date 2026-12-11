#!/system/bin/sh
for f in /data/adb/modules/pubg_boost/gov.policy*; do
  [ -f "$f" ] && cat "$f" > "/sys/devices/system/cpu/cpufreq/${f##*gov.}/scaling_governor"
done
