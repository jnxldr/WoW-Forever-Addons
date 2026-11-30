# jnxldrForeverTweaks

A small, dependency-free add-on for World of Warcraft: Forever. It applies a fixed set of graphics, camera and screenshot console variables (CVars) at
login and applies them again after the in-game graphics settings overwrite them. The Ground Clutter slider resets
`groundEffectDensity` and `groundEffectDist`, for example.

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

The add-on touches no CVar outside this table. With `/ftweaks clutter off`, the three `groundEffect*` CVars are set as low
as the game allows instead: the game ignores a value below its minimum (the old value stays), so the add-on tries 0 first, then
a few low values up to the engine defaults (density 16, distance and fade 70), and keeps the first one the game accepts.
`/ftweaks status` shows which value that was (*ok (lowest the game keeps)*), or *the game kept none of …*. The Ground Clutter
slider can't bring the grass back while this is on, because the add-on applies these values again.

## Install
1. Close the game, or plan to `/reload` after copying.
2. Copy the whole `jnxldrForeverTweaks` folder into `<WoW install>\_forever_\Interface\AddOns\`, for example
   `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\jnxldrForeverTweaks\`. The `.toc` must end up directly inside that folder.
3. On the character screen, open **AddOns** and check that jnxldrForeverTweaks is enabled. If it shows "out of date", see *Interface version*.
4. Log in. The chat shows one line: `jnxldrForeverTweaks: 9/9 applied`.

## Slash commands
| Command | What it does |
|---|---|
| `/ftweaks` | Applies all values again (and turns auto-reapply back on after a reset) |
| `/ftweaks status` | Each CVar: requested / current / default, flagged *ok*, *clamped by the game*, *changed since last apply* or *does not exist* |
| `/ftweaks reset` | Sets each CVar in the table back to the game default and turns auto-reapply off until `/ftweaks` or the next login |
| `/ftweaks clutter off` | Ground clutter as low as the game allows (0 where it accepts it): `groundEffectDensity`, `groundEffectDist` and `groundEffectFade` instead of the table values. Saved for the account, so it stays off after logout |
| `/ftweaks clutter on` | Back to the table values for those three |
| `/ftweaks clutter` | Shows whether ground clutter is off |

During combat, changes are queued until combat ends.

## Editing values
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
MIT.
