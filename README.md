# PUBG/BGMI Boost 🎮

My bro plays BGMI and kept crying about sensitivity feeling off and the game lagging mid-fight. Gyro felt floaty, touch felt late, frames dropped right when it mattered. So we made this Magisk module to squeeze the phone hard **only while the game is open**.

## What it does

When BGMI / PUBG Mobile (any version: BGMI, Global, KR, VN, TW, CN) is on screen:

- 🔥 **CPU + GPU go full send**: max clocks, no lazy ramp-up
- 👆 **Touch goes faster**: higher touch sample rate (Oppo/Realme/OnePlus + Xiaomi phones)
- 🧠 **Game gets the big cores**: background apps get pushed to the small cores
- 🧹 **RAM cleaner**: kills idle background junk when RAM gets low, so the game doesn't stutter or reload
- 📺 **Refresh rate locked at max**: no random drop to 60Hz mid-match
- ⚙️ **Kernel + storage tweaks**: less background overhead, faster map/texture loading

Close the game and **everything goes back to normal**. Game files aren't touched at all.

## Install

Magisk → Modules → Install from storage → pick the zip → reboot. That's it.

## Heads up ⚠️

- Phone gets **hotter** and battery drains faster while gaming. That's the trade.
- BGMI anti-cheat can detect root/Magisk. Put the game in Magisk **DenyList**. Your account, your risk.
- It won't magically fix gyro hardware. Still tune your in-game sensitivity. This just makes it feel smooth and consistent.

Check if it's working: `/data/adb/modules/pubg_boost/boost.log`

GG 🍗
