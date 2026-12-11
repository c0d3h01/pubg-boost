Flash in Magisk: Modules -> Install from storage -> pubg-boost-v1.3.zip -> reboot.

While BGMI / PUBG Mobile is in the foreground:
- Android game mode: performance
- Touch sample-rate boost (Oppo/Realme/OnePlus, Xiaomi)
- CPU + GPU (Adreno, Mali, MediaTek) performance governors
- Foreground scheduler boost (uclamp / schedtune)
- Background apps limited to little cores
- Kernel, VM and storage I/O tuning
- Refresh rate pinned to panel peak
- RAM reclaim daemon: am kill-all + memory compaction when free RAM < 15%

Everything is restored when you leave the game, on boot and on uninstall. Game files are not touched.

Warnings: runs hotter and uses more battery while gaming. Root/Magisk can be detected by BGMI anti-cheat; add the game to DenyList and use at your own risk.

Log: /data/adb/modules/pubg_boost/boost.log
