# jnxldrMouseoverMarkers

A small, dependency-free add-on for World of Warcraft: Forever. Keys put a target marker on the unit under your mouse (in the
world or on a unit frame); with nothing under the mouse they mark your target. Pressing the same key again on a unit that already
has that marker removes it, like the game's own marker keys.

## Choosing keys
`/mmarkers` (or Options > AddOns > jnxldrMouseoverMarkers, or the add-on compartment) opens the key settings: one row for each of
the eight markers, plus *Remove marker* (the unit's marker) and *Remove all markers*. Click a row's box and press a key. Shift, Ctrl
and Alt combinations work, as do mouse buttons 3-5 (click the box with them) and the mouse wheel over the box. Escape cancels;
right-clicking a box unbinds it. A key already used by another row moves to the new one. Each row also shows which of your own
bindings the key covers, or warns in orange when another add-on's override binding on that key wins. The keys are saved
account-wide. *Reset to F1-F6* goes back to the defaults:

| Key | Marker |
|---|---|
| F1 | Skull |
| F2 | Cross |
| F3 | Square |
| F4 | Moon |
| F5 | Triangle |
| F6 | Diamond |

Circle, Star and the two remove actions start unbound.

## How it works
Each key clicks a hidden secure button of Blizzard's `raidtarget` type. Its `toggle` action clears the marker if the unit already
has it, otherwise it sets it; the remove rows use its `clear` and `clear-all` actions.
A secure pre-click snippet points the button at the mouseover, or the target if there is none, at the moment of the press, so it works in combat too. Add-on code may not call `SetRaidTarget` itself on Forever (1.1.0 tried and got
`ADDON_ACTION_FORBIDDEN`); 1.0.0 used `/tm`, which can only set. The keys are **override bindings**: they sit on
top of your own key bindings without changing them. Unbinding a key here, or disabling the add-on, brings your own binding back.

Bindings can't change in combat; if the add-on loads mid-fight (a `/reload` in combat), it sets them up when combat ends.

## Install
Copy the `jnxldrMouseoverMarkers` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game (a new add-on, or
new saved settings in 2.0.0, isn't picked up by `/reload`).

## Slash command
- `/mmarkers`: open the key settings.
- `/mmarkers status`: each marker, its key and whether the key is bound to the add-on (*ok*), plus the "cast on key down" setting.
- `/mmarkers reset`: keys back to F1-F6.

## License
MIT.
