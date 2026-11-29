# OpenMap 0.8.14

[OpenMap](https://github.com/openmap-world/openmap) (MIT). The change applies to releases v0.8.14 and v0.8.15 (0.8.15
doesn't fix the bug).

## Ctrl-click drops an OpenMap pin again (bug fix)

In 0.8.14, Ctrl-click on the map (and a click while Blizzard's map pin button is on) places the game's own waypoint
instead of an OpenMap pin, so no pin card opens, and a plain click on that waypoint clears it. Reported upstream as
[#524](https://github.com/openmap-world/openmap/issues/524).

Cause: commit `2487508` moved OpenMap's canvas click handler from priority 1000 to -1, after Blizzard's handlers, for
Report AFK (#472). Blizzard's `WaypointLocationDataProvider` registers its canvas click handler at priority 90, and it
takes every Ctrl-click (and every click while the pin button is on), so OpenMap's handler never sees them.

[ctrl-click-pin.diff](ctrl-click-pin.diff) (`Map/WorldMap.lua`): keeps OpenMap's handler at -1 and adds a second one at
priority 100 that only takes a click that drops a pin (the same `Dropping` test OpenMap uses). Every other click returns
`false` at once and goes on to Blizzard's handlers as in 0.8.14. With "Ctrl-click drops a pin" off, Ctrl-click is still
the game's waypoint.

Tested in game on v0.8.14: Ctrl-click drops an OpenMap pin and opens its card, Shift-click puts its link in chat, and
a click with Blizzard's map pin button on drops an OpenMap pin.

Possible side effect, not tested: the new handler runs before Blizzard's on every map click. Blizzard calls each
handler through `securecallfunction`, so this shouldn't block Report AFK again, but if it does in a battleground,
remove the patch.

## Applying

In `<WoW install>\_forever_\Interface\AddOns\OpenMap\`, back up `Map\WorldMap.lua`, then:

```
git apply ctrl-click-pin.diff
```

`/reload` is enough. An OpenMap update overwrites the change; check #524 to see whether it's still needed.
