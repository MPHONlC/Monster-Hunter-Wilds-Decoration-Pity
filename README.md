# Decoration Pity

A REFramework script for Monster Hunter Wilds that stops the same decoration (gem) from dropping over and over. When a reward gives you a gem you already got many times recently, the script trades the new copies for a different gem of the same slot level and type.

Quest clear opens a watch window, so it works on any quest, field surveys included. The script reads your box, not the reward screen. Random melding at the Melding Pot counts too, since you trade other gems for a random one.

> [!WARNING]
> Back up your save before using it. The script writes straight into the loaded save data. Use at your own risk.

## Key features

- Compares the gems you own, in your decoration box and on your gear, before and after a quest or a random meld, and logs every gem you gain with a timestamp.
- When a quest reward gives you a gem you have received a set number of times inside your time window, or one you already own many of, the new copies are taken back. Gems you had before the quest are never changed.
- Adds the same number of a different gem in their place, using the game's own add call.
- Keeps the tier intact. The replacement always has the same slot level and the same type (weapon or armor), so a level 1 gem never turns into a level 4 one.
- Picks a gem you do not own yet. If you own them all, it picks the one you own the fewest of, and among those the one you received least in the window.
- Checks the box after each swap. If the new gem does not land, the reward is put back.
- Ignores many gems arriving at once, such as when the box reloads.

## Requirements

- Monster Hunter Wilds (PC, Steam)
- [REFramework](https://github.com/praydog/REFramework) for Monster Hunter Wilds

## Installation

1. Install REFramework if you do not have it.
2. Copy `decoration_pity.lua` into `reframework/autorun/` in your game folder.
3. Start the game. Open the REFramework menu (Insert by default) and find **Decoration Pity**.

To uninstall, delete `decoration_pity.lua`. Your history and settings are in `reframework/data/decoration_pity.json`. Delete that file too for a clean start.

## Settings

- **Enable**: turns the script on or off.
- **Swap after this many copies in window** (default 3): how many of one gem you must already have received inside the window before new copies are swapped.
- **Window in hours** (default 24): how far back the script looks. Set it to 0 to use "since midnight" instead.
- **Watch seconds after quest clear** (default 600): how long the script waits for rewards after a clear. Once rewards arrive, it keeps watching for one more minute, then stops.
- **Also swap when you already own this many** (default 10, 0 turns it off): a reward is also swapped when you already own at least this many of that gem.
- **Count melded gems** (on by default): gems from random melding at the Melding Pot count and can be swapped. Gems you pick yourself there are never touched.
- **Replacement keeps the slot level** and **keeps the type**: both on by default. Turn them off to allow any tier or type.
- **Clear history**: forgets everything received so far.

## Compatibility

- The script counts the gems in your decoration box and on your gear, so taking a gem out of your gear does not count as a reward. Gems added by other mods while the script waits for rewards still count, such as the bonus gems from Bonus Quest Rewards. Gems you buy, or pick yourself at the Melding Pot, do not.
- It is meant for single-player use. Do not use it in online or multiplayer sessions.

## Known issues

- The decoration box may not refresh on screen right away. If a swapped gem does not show, change area to refresh it.
- The replacement can be any valid gem of the matching slot level and type, including ones that rarely drop.
- The script tells random melding from picking a gem by which Melding Pot screen is open. That was worked out from the game files and has not been checked in game yet; the menu shows which one it sees.
- A meld that uses up copies of the same gem it makes may not show a gain, so that gem is not counted.

## Troubleshooting

- **Menu missing**: check that `decoration_pity.lua` sits in `reframework/autorun/` and that REFramework shows no script errors.
- **"Quest clear hooks: NOT found"**: a game update changed both quest clear calls. Nothing is swapped until the script is updated. "1 of 2 active" means quest rewards are still watched.
- **"Melding Pot: screens NOT readable"**: a game update changed the Melding Pot screens. Melded gems are not counted until the script is updated.
- **"Gems on your gear: NOT readable"**: a game update changed where your gear keeps its gems. Nothing is counted until the script is updated.
- **Swap failed, the reward was kept**: the game did not accept the replacement gem, so you keep the reward.
- **Nothing gets swapped**: you may not have reached the copy count yet, or you own every other gem of that slot level and type at least as often. Lower the count, or turn off one of the "Replacement keeps" options.

## Credits

- [praydog](https://www.nexusmods.com/profile/praydog?gameId=6993), for REFramework.
- [Paradyse19](https://www.nexusmods.com/profile/Paradyse19?gameId=6993), for [Bonus Quest Rewards](https://www.nexusmods.com/monsterhunterwilds/mods/921), whose quest clear hook this script builds on.
- Craft All Decorations, whose decoration box access this script builds on.

## Support

If you'd like to support my work, you can buy me a coffee.

[![Buy me a coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-aph0nlc-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)
