# Changelog

## 1.3

- Gems from random melding at the Melding Pot now count like quest rewards, since you give up other gems for a random one. They are counted and swapped by the same rules, with no quest needed.
- Gems you pick yourself at the Melding Pot are never counted or swapped, even right after a quest.
- New setting "Count melded gems", on by default.
- The menu shows whether the Melding Pot is open, and whether you are on random melding or picking a gem.
- The watch now also starts from the quest's clear state, not only its clear music, so field surveys (the hunts that start when you attack a monster in the field) are covered even if one ends without that music. The menu shows which of the two clear hooks is active.

## 1.2

- Gems you had before a quest are never changed. A swap only takes back the copies the reward just added and adds the new gem in their place. Before, a gem kept in two box entries could end up with the wrong count.
- The replacement is now a gem you do not own, or own the fewest of, chosen from every valid gem of the same slot level and type. The "Pick from all decorations" option is gone.
- A reward is also swapped when you already own many of that gem (new setting, default 10, 0 turns it off).
- The "Watch all the time" option is gone, and the watch window now closes one minute after the rewards arrive, so gems you craft, meld or buy are not swapped.
- Many gems arriving at once, such as when the box reloads, are no longer counted or swapped. Before, one such burst could count every gem in it many times over, so later gains of any of them were swapped.

## 1.1

- Taking a gem off your gear no longer counts as a drop. The script only watched the decoration box, so a gem taken off a weapon or armor (during the watch window, or any time with "Watch all the time" on) looked like a new copy, got logged, and could be swapped once the count was reached.
- The script now counts the gems on your gear too, so moving gems between the box and your gear changes nothing.
- Your history is cleared once when you update, because it may hold gems that were only taken off gear.
- The menu now shows whether the gems on your gear can be read. If a game update stops that, nothing is counted until the script is updated.

## 1.0

- First release.
