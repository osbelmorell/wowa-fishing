# WoWA Fishing

One-key fishing for **World of Warcraft: Forever**. Press your fishing key to cast; press the same key again when the bobber splashes to pull. Auto loot takes the fish, and the next press casts again.

One press = one action. The addon never casts, watches for the bite or pulls by itself: you see the splash and you press.

## Install (Windows)

1. Download **Install-WoWA-Fishing.cmd** from the [latest release](../../releases/latest).
2. Double-click it. It finds your WoW: Forever folder (or asks once), downloads the newest version and puts one folder, `WoWAFishing`, into `Interface\AddOns`. Windows may warn about a downloaded file: choose "More info" > "Run anyway". The file is plain text; open it in Notepad to read every step.
3. Start WoW (quit first if it was running), check **WoWA Fishing** is on in the AddOns list, log in and type `/wfish`.

**Update:** double-click the installer again. Your old version is kept in `%LOCALAPPDATA%\WoWA-Fishing\backup`.

**By hand (or on a Mac):** download `WoWAFishing-<version>.zip` from the release and unzip it into `World of Warcraft/_forever_/Interface/AddOns`.

## Use

| What | How |
|---|---|
| Fishing mode on / off | `/wfish` |
| Settings (your key, loud splash, auto loot, bobber marker, sound in background) | `/wfish setup` |
| Which Fishing spell the key casts | `/wfish spells` |
| All commands | `/wfish help` |

The fishing key is Mouse 4 unless you pick another in `/wfish setup`. It only does fishing while Fishing mode is on; your own key bindings and sound settings come back when you turn it off (and at every login).

## Notes

- Free, no ads, all code readable here (Blizzard UI Add-On Development Policy). Every cast and every pull is your own key press.
- Other players' bobbers make the same splash sound. Watch the bobber with the marker over it: that one is yours.
- The addon cannot use the internet. Updates come only through the installer or a new zip.
