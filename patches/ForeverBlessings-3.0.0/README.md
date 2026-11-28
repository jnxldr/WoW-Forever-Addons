# ForeverBlessings 3.0.0

*Forever: Pally Blessings Assignment* by raemas ([CurseForge](https://www.curseforge.com/wow/addons/forever-blessings),
project 1711019). Both changes apply to release 3.0.0.

## Priority Mode: your own blessing isn't counted (bug fix, not mine)

In Priority Mode, as the only paladin, the mini bar keeps asking you to bless players who already have your blessing.
A Warlock with your Kings is offered Wisdom, and clicking would replace your Kings. `FB:PickTarget` (`Cast.lua`)
picks the first blessing on the list the player lacks from anyone, and only remembers mini bar clicks of the current
session (lost on `/reload`).

The fix is ContiHan's: [ForeverBlessings-prio-fix.diff](https://gist.github.com/ContiHan/9195fbedb9218d9a4ad41c6b39f9c487).
It applies cleanly to 3.0.0 and works for me. It isn't copied here, so get it from the gist.

## Mini bar tooltip on the left (tweak)

[tooltip-left.diff](tooltip-left.diff) (`UI.lua`): the tooltip of a mini bar slot opens to the left of the slot with its
top edge level with it, instead of below the slot where it covers the bar. Other tooltips are unchanged.

## Applying

In `<WoW install>\_forever_\Interface\AddOns\ForeverBlessings\`, back up `Cast.lua` and `UI.lua`, then:

```
git apply ForeverBlessings-prio-fix.diff
git apply tooltip-left.diff
```

`/reload` is enough. An update of ForeverBlessings overwrites both changes.
