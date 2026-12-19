# jnxldrForeverTweaks

A small, dependency-free add-on for World of Warcraft: Forever. It applies a set of graphics, camera and screenshot console variables (CVars) at
login, from a named profile chosen per character, and applies them again after the in-game graphics settings overwrite them. The Ground Clutter slider resets
`groundEffectDensity` and `groundEffectDist`, for example.

Built-in values (a new profile starts with these):

| CVar | Value | Effect |
|---|---|---|
| groundEffectDensity | 256 | Grass/flora density (engine max) |
| groundEffectDist | 500 | Grass draw distance (engine max) |
| groundEffectFade | 370 | Grass starts fading here, giving a soft edge before 500 |
| ResampleAlwaysSharpen | 0 | Sharpening at 100% render scale: off, as the game default (1 turns it on; it looked worse in game) |
| weatherDensity | 3 | Denser rain/snow |
| cameraDistanceMaxZoomFactor | 4 | Further camera zoom-out |
| cameraZoomSpeed | 35 | Faster mouse-wheel zoom (default 20, max 50) |
| screenshotFormat | png | Lossless screenshots (default jpeg). If `/ftweaks status` says the game rejected it, use `tga` (also lossless, larger files) |
| screenshotQuality | 10 | JPEG quality, 1-10 (default 3). Only matters if the format is jpeg |

The add-on touches no CVar outside this table, the Max table and the NPC names table below. With `/ftweaks clutter off`, the three `groundEffect*` CVars are set as low
as the game allows instead: the game ignores a value below its minimum (the old value stays), so the add-on tries 0 first, then
a few low values up to the engine defaults (density 16, distance and fade 70), and keeps the first one the game accepts.
`/ftweaks status` shows which value that was (*ok (lowest the game keeps)*), or *the game kept none of …*. The Ground Clutter
slider can't bring the grass back while this is on, because the add-on applies these values again.

## Past the game's graphics menu: the Max profile
Some CVars go further than the highest options in the game's graphics menu. They have **no built-in value**: Default and any
profile that doesn't set them leave them to the game (its View Distance, Environment Detail and Shadow settings write them).
The ready-made profile **Max** sets them all (Super sets most of them; see Profiles):

| CVar | Max | Highest in the game's menu | Effect | FPS cost (estimate) |
|---|---|---|---|---|
| lodObjectMinSize | 0 | 30 or less | Objects smaller than this aren't drawn | High |
| lodObjectCullSize | 8 | 14 | Small objects are culled at range below this size | High |
| shadowTextureSize | 4096 | 2048 | Sharper shadows | Medium–high |
| horizonStart | 6000 | 4000 | Full-detail terrain before the low-detail horizon | Medium |
| terrainLodDist | 1000 | 650 | Terrain stays detailed further out | Medium |
| wmoLodDist | 800 | 400 | Buildings stay detailed further out | Medium–low |
| doodadLodScale | 200 | 150 | Small objects (doodads) stay detailed further out | Low–medium |
| lodObjectFadeScale | 200 | 150 | Objects fade out further away | Low |

They are listed by estimated frame-rate cost, highest first (not measured; it depends on your PC and the area). The
first two add many more objects to draw, which WoW feels most in cities; the shadow map size costs the graphics card everywhere outdoors. The game may refuse or limit some of them: `/ftweaks status` shows
*clamped by the game* for those. Use Max with `/ftweaks profile use Max` or the panel's profile list; any profile can set one
of these with `/ftweaks set` or its slider. When the profile in use no longer sets one (another profile, **Reset**, `/ftweaks
unset`), the add-on puts back the value the game had before. If you change the game's graphics menu while a profile holds one
of these, the add-on applies its value again and gives back the menu's new value later.

## NPC names
The game's **NPC Names** list (Options > Interface > Names) only offers presets: Quest; Hostile and Quest; Hostile, Quest and
Interactive; All; None. Underneath, it writes four separate switches, and the game shows any mix of them, for example quest and
interactive NPCs (vendors) without hostile mobs. A profile can set each one:

| CVar | Panel row | Shows the names of |
|---|---|---|
| UnitNameFriendlySpecialNPCName | Quest NPCs | NPCs with a quest for you |
| UnitNameInteractiveNPC | Interactive NPCs (vendors etc.) | NPCs you can talk to |
| UnitNameHostleNPC | Hostile NPCs | Hostile mobs (the game spells it *Hostle*) |
| UnitNameNPC | All NPCs | Every NPC |

Like the Max CVars they have **no built-in value**: a profile that doesn't set them leaves the game's own setting alone, and
when the profile in use stops setting one, the game's value from before comes back. Tick or untick a box to set it in the
profile, or click **Save current to profile** to store all four as the game shows them now. With a mix the game's list has no
entry for, it shows its nearest preset; picking an entry there changes the names until the settings close, then the
profile's values come back. `/ftweaks set UnitNameHostleNPC 0` works too.

While the UI is hidden (Alt+Z) the add-on doesn't reapply anything, so an add-on that turns names off for screenshots
(e.g. [jnxldrCinematicNames](../jnxldrCinematicNames/)) isn't undone.

## Install
1. Close the game, or plan to `/reload` after copying.
2. Copy the whole `jnxldrForeverTweaks` folder into `<WoW install>\_forever_\Interface\AddOns\`, for example
   `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\jnxldrForeverTweaks\`. The `.toc` must end up directly inside that folder.
3. On the character screen, open **AddOns** and check that jnxldrForeverTweaks is enabled. If it shows "out of date", see *Interface version*.
4. Log in. The chat shows one line: `jnxldrForeverTweaks: profile Default: 9/9 applied`.

## Settings panel
**Options > AddOns > jnxldrForeverTweaks**, `/ftweaks options`, or click the **minimap button** (a gear) or the add-on's entry in
the add-on compartment (the list under the minimap's add-on button). A second click closes the settings again. The tooltip shows
the profile this character uses. Drag the minimap button to move it; hide it with the panel's *Show minimap button* check box or
`/ftweaks minimap off` (the compartment entry stays).
- **Show minimap button:** see above.
- **Profile:** which profile this character uses, **New** (a copy of the current one, then switches to it), **Delete** (this
  character and any that used it go back to Default; Default itself can't be deleted), **Copy values from** another profile.
- **No ground clutter:** the same as `/ftweaks clutter off`. While it is ticked the three grass sliders are greyed out and their
  note shows the value the game kept.
- **A slider per value** (a check box for sharpening, a list for the screenshot format). Changes are saved in the profile and
  applied at once. A changed value is marked `*`; its **Reset** button puts it back to the built-in value. A note under the name
  says when the game holds something else (e.g. a value it refused).

Slider ranges: grass density 16-256, distance 70-500 (the game ignores lower values; *No ground clutter* goes lower), fade
0-500, weather 0-3, camera distance 1-4, zoom speed 1-50, JPEG quality 1-10. `/ftweaks set` takes values outside them.

**NPC names** has a check box per switch and a **Save current to profile** button (see *NPC names* above).

**Past the game's graphics menu** has a row for each Max CVar. A row the profile doesn't set shows the game's own value
(note *game's own value*); moving its slider makes the profile set it, and **Reset** gives it back to the game.

The game's own **Ground Clutter** slider (Graphics) still moves the grass while the settings are open; your values come back
when the settings close.

## Slash commands
| Command | What it does |
|---|---|
| `/ftweaks` | Applies all values again (and turns auto-reapply back on after a reset) |
| `/ftweaks options` | Opens the settings panel |
| `/ftweaks minimap [on\|off]` | Shows or hides the minimap button (no argument: switches it) |
| `/ftweaks status` | Each CVar: requested / current / default, flagged *ok*, *clamped by the game*, *changed since last apply* or *does not exist* |
| `/ftweaks reset` | Sets each built-in CVar back to the game default (Max CVars back to the game's own value) and turns auto-reapply off until `/ftweaks` or the next login |
| `/ftweaks clutter off` | Ground clutter as low as the game allows (0 where it accepts it): `groundEffectDensity`, `groundEffectDist` and `groundEffectFade` instead of the profile's values. Saved in the profile |
| `/ftweaks clutter on` | Back to the profile's values for those three |
| `/ftweaks clutter` | Shows whether ground clutter is off in this profile |
| `/ftweaks set <cvar> <value>` | Changes one value in this character's profile and applies it, e.g. `/ftweaks set weatherDensity 2`. Only CVars in the tables above |
| `/ftweaks unset <cvar>` | Back to the built-in value in this profile (for a Max CVar: back to the game's own value) |
| `/ftweaks profile` | Lists the profiles: which one this character uses, how many own values each has, clutter off or not |
| `/ftweaks profile use <name>` | This character uses that profile (remembered per character) |
| `/ftweaks profile new <name>` | Creates a profile as a copy of the current one and switches this character to it |
| `/ftweaks profile copy <name>` | Copies that profile's values into this character's profile |
| `/ftweaks profile delete <name>` | Deletes a profile (not Default, not the one in use). Characters that used it get Default |

During combat, changes are queued until combat ends.

## Profiles
Profiles are stored for the whole account (SavedVariables `jnxldrForeverTweaksDB`); each character remembers which one it uses
(`jnxldrForeverTweaksCharDB`). Every character starts on **Default**. A profile keeps only the values you changed with
`/ftweaks set` and its ground clutter switch; the rest comes from the built-in values, so a later version's new defaults reach
your profiles too. `/ftweaks status` marks a value set in the profile with `*`.

Besides Default, the add-on creates three ready-made profiles, once each (one you delete stays deleted):

| Profile | What it is |
|---|---|
| **Default** | The built-in values; past-the-menu CVars and NPC names left to the game |
| **Max** | Default + every past-the-menu CVar at its highest (see above) |
| **Super** | Default + Max's values, except the two costliest: lodObjectMinSize 30 and lodObjectCullSize 16 (the menu's level); NPC names for quest and interactive NPCs (vendors), not hostile mobs or all NPCs |
| **MidRange** | The game's own look for the built-in CVars on a mid-range setup (table below); the rest left to the game |

**MidRange** gives back the values the game has before this add-on, with the Ground Clutter slider at 4:

| CVar | MidRange | Built-in |
|---|---|---|
| groundEffectDensity | 32 | 256 |
| groundEffectDist | 160 | 500 |
| groundEffectFade | 70 | 370 |
| weatherDensity | 1 | 3 |
| ResampleAlwaysSharpen | 0 | 0 |
| cameraDistanceMaxZoomFactor | 2 (the menu's highest) | 4 |
| cameraZoomSpeed | 20 (game default) | 35 |
| screenshotFormat | jpeg (game default) | png |
| screenshotQuality | 3 (game default) | 10 |

The grass values are what the game's Ground Clutter slider at 4 writes. MidRange leaves the past-the-menu CVars and NPC
names to the game. Use it as is, or start a new profile from it and change from there: `/ftweaks profile use MidRange`, then
`/ftweaks profile new <name>` (or *New* in the panel).

The game itself saves graphics CVars once for the whole installation (`WTF\Config.wtf`), not per character. That's fine: the
add-on applies the profile of whichever character you log in with, at every login.

Up to 1.2 the clutter switch was one setting for the account. 2.0 drops it: Default starts with ground clutter on (the built-in
values). To keep a no-clutter setup, make a profile for it: `/ftweaks profile new NoClutter`, then `/ftweaks clutter off`.

## Editing the built-in values
Open `jnxldrForeverTweaks.lua` and edit the `TWEAKS` table at the top. One line per CVar: `name = value,`. To add a CVar, add a line;
to stop managing one, delete its line. Then `/reload`. Values outside the game's range are clamped silently:
`/ftweaks status` shows what the game actually accepted.

## Automatic reapply
After login the add-on watches for graphics changes in two ways:
- the `CVAR_UPDATE` event, for one of the CVars in the table or any `graphics*` setting such as the Ground Clutter slider or a quality preset;
- the Settings window closing.

One second later it checks whether any of your CVars differs from what it last set and, if so, applies the table again without
writing to chat. Its own changes never trigger it again, so it can't loop.

## Uninstall / revert
- **Revert values but keep the add-on:** `/ftweaks reset`. This lasts until the next login, when the add-on applies your values again.
- **Revert for good:** run `/ftweaks reset`, then disable the add-on in the AddOns list or delete the
  `Interface\AddOns\jnxldrForeverTweaks` folder. If you delete it first, the values stay in `WTF\Config.wtf`. In that case, set them back
  by hand with `/console <name> <default>`; `/ftweaks status` lists the defaults.
- Afterwards, move the **Ground Clutter** slider once so the game sets the grass density and distance to match the slider again.

## Interface version
The `.toc` says `## Interface: 16001`, the Forever interface number on 2026-11-06 (client 1.60.1). After a client patch, check it
in game with `/dump select(4, GetBuildInfo())` and update the line. You can list several versions, e.g. `## Interface: 16001, 16002`.

## License
MIT. The libraries in `Libs\` (LibStub, CallbackHandler-1.0, LibDataBroker-1.1, LibDBIcon-1.0) keep their own licences:
`Libs\LICENSES.txt`.
