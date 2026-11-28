# jnxldrMouseoverMarkers

A small, dependency-free add-on for World of Warcraft: Forever. F1–F6 put a target marker on the unit under your mouse (in the
world or on a unit frame); with nothing under the mouse they mark your target. Pressing the same key again on a unit that already
has that marker removes it, like the game's own marker keys.

| Key | Marker |
|---|---|
| F1 | Skull |
| F2 | Cross |
| F3 | Square |
| F4 | Moon |
| F5 | Triangle |
| F6 | Diamond |

Each key clicks a hidden secure button of Blizzard's `raidtarget` type, whose default action toggles: the same marker clears it,
any other sets it. A secure pre-click snippet points the button at the mouseover, or the target if there is none, at the moment
of the press, so it works in combat too. Add-on code may not call `SetRaidTarget` itself on Forever (1.1.0 tried and got
`ADDON_ACTION_FORBIDDEN`); 1.0.0 used `/tm`, which can only set. The keys are **override bindings**: they sit on
top of your own key bindings without changing them, so disabling the add-on brings your old F1–F6 back. To change the keys or
markers, edit the `KEYS` table at the top of `jnxldrMouseoverMarkers.lua` and `/reload`.

Bindings can't change in combat; if the add-on loads mid-fight (a `/reload` in combat), it sets them up when combat ends.

## Install
Copy the `jnxldrMouseoverMarkers` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game (a new add-on isn't
picked up by `/reload`).

## Slash command
`/mmarkers`: each key, its marker and whether it is bound to the add-on (*ok*), plus the "cast on key down" setting.

## License
MIT.
