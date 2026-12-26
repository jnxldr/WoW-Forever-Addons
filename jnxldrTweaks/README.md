# jnxldrTweaks

Small tweaks for **World of Warcraft: Forever** in one add-on, with one settings window. Each tweak is a **feature** you
can switch on or off per character. They used to be separate `jnxldr*` add-ons.

| Feature | What it does | Command | Was |
|---|---|---|---|
| Best Bandage | One macro (`jnxldrBandage`) that always uses the best bandage in your bags your First Aid skill and level allow; it follows your bags, and changes made in combat wait until it ends | `/jt bandage` | [jnxldrBandage](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrBandage) |
| Hide Names in Cities | Hides friendly player names (EllesmereUI nameplates and pet names included) while resting in cities and inns and in areas you add, such as the Deeprun Tram; shows them everywhere else | `/jt citynames` | [jnxldrNoCityNames](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrNoCityNames) |
| No Names with Alt+Z | Hiding the UI with Alt+Z also turns every name above heads off; showing it again puts your own name settings back | `/jt cinematic` | [jnxldrCinematicNames](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrCinematicNames) |
| Trash Button | A movable button showing the cheapest grey item in your bags (stack x vendor price), by default only while your bags are full (`/jt trash free <n>` shows it from n free slots, `/jt trash always` all the time): Shift-click destroys it, right-click skips it; the tooltip lists the rest | `/jt trash` | [jnxldrTrash](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrTrash) |
| Spacebar Fishing | With a fishing pole in the main hand: Space casts and reels in, Shift+Space jumps, music off and effects up so the splash stands out. All undone when the pole comes off | `/jt fishing` | [jnxldrQuietFishing](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrQuietFishing) |
| Plainsrunning Switch | Tauren only: switch the racial Plainsrunning on or off; while off, its speed buff is removed as soon as it appears (outside combat) and left out of EllesmereUI's player buff bar, so the bar stays still. Key binding and a short status box | `/jt plainsrunning` | [jnxldrPlainsrunning](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrPlainsrunning) |
| Mouseover Markers | Keys (F1-F6 by default, all eight markers and *remove* bindable on its page) put a target marker on the unit under the mouse, else on your target; press again to remove it. Works in combat | `/jt markers` | [jnxldrMouseoverMarkers](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrMouseoverMarkers) |
| Graphics Profiles | Graphics, camera and screenshot CVars from a named profile per character, applied again after the game's settings reset them: denser grass, further zoom, PNG screenshots, values past the graphics menu (profiles Max, Super), the game's mid-range look (MidRange), NPC names in any mix | `/jt graphics` | [jnxldrForeverTweaks](https://github.com/jnxldr/jnxldrTweaks/tree/68d3bb4/jnxldrForeverTweaks) |
| Load Times | Times each loading screen and each `/reload`, with the number of add-ons loaded (and whether EllesmereUI was), and shows averages, so you can compare the same trips with more or fewer add-ons. Also measures add-on memory on request. Off: `/jt loadtimes off` | `/jt loadtimes` | new |

Every command goes through `/jt <feature>`; the old add-ons' own commands (`/bandage`, `/nocitynames`, `/cinames`,
`/trash`, `/qfish`, `/plains`, `/mmarkers`, `/ftweaks`) are gone since 1.1.0: put `/jt <feature>` in front of what you
used to type, e.g. `/ftweaks status` is now `/jt graphics status`. The *Was* links go to each old add-on's README, which
explains its feature in detail (CVar tables, profiles, how each part works); settings that README puts in the old
add-on's own panel are now on the feature's page here.

## Settings window

`/jt` (or the wrench on the minimap, or the add-on compartment entry, or Options > AddOns > jnxldrTweaks) opens the
window. The sidebar lists the features with a dot: green = running, grey = off, orange = waiting for a `/reload` or for
combat to end. Each feature's page starts with:

- **On for <character>**: your choice for this character.
- **On for characters that haven't chosen**: the account-wide default.
- **Follow the default**: forget this character's own choice.

Right-click the minimap button for a quick on/off list.

## Commands

| Command | |
|---|---|
| `/jt` | opens or closes the window |
| `/jt list` | every feature and its state on this character |
| `/jt unlock` / `lock` | Unlock mode: features' frames (Trash Button, Plainsrunning status box) show green and can be dragged; a bar at the top has a Lock button. Also in the minimap button's right-click menu. Every session starts locked |
| `/jt <feature> on` / `off` | switches a feature for this character |
| `/jt <feature> <command>` | a feature's own command, e.g. `/jt bandage create` |
| `/rl` | reloads the UI. Only if no other add-on has `/rl` already (EllesmereUI has its own): then that one runs and this one is never set |

`on` / `off` always switch the feature itself. Plainsrunning's own switch is therefore `/jt plainsrunning keep` /
`remove` (keep the speed buff or remove it), or `/jt plainsrunning toggle`; `/jt plainsrunning` alone opens its page.

Key binding: Key Bindings > AddOns > jnxldrTweaks > *Switch Plainsrunning on/off*.

`/jt citynames off` switches Hide Names in Cities off for this character until you switch it on again (the old
`/nocitynames off` lasted until the next login); names are shown while it's off.

## Moving from the separate add-ons

Install jnxldrTweaks and leave the old add-ons enabled. At the next login on each character jnxldrTweaks copies the old
add-on's settings, switches the old add-on off for that character, and asks you to reload. Until the reload the old
add-on keeps running and the feature waits. A character where the old add-on was already off starts with the feature
off too. A key bound in jnxldrPlainsrunning moves to jnxldrTweaks by itself. When every character has logged in once,
delete the old folders. A character that never logs in with the old add-on still there starts from the defaults
(only Graphics' profile choice, the trash skip list and the on/off switch are per character).

## Install

**With WowUp** (updates come by themselves):

1. In WowUp, pick the World of Warcraft Forever client, then **Get Addons > Install from URL**.
2. Paste `https://github.com/jnxldr/jnxldrTweaks` and install. WowUp takes the zip marked for Forever from the
   latest [release](https://github.com/jnxldr/jnxldrTweaks/releases) and offers each new one as an update.

**By hand:**

1. Download `jnxldrTweaks-<version>.zip` from the latest [release](https://github.com/jnxldr/jnxldrTweaks/releases).
2. Unzip it into `<WoW install>\_forever_\Interface\AddOns\`. The `.toc` must sit directly inside the folder:
   `AddOns\jnxldrTweaks\jnxldrTweaks.toc`.
3. Restart the game, then check jnxldrTweaks is enabled in the AddOns list on the character screen.

To update by hand, replace the folder the same way. Either way your settings are kept: they live in the game's `WTF`
folder, not in the add-on folder.

## License

MIT, see [LICENSE](../LICENSE). `Libs/` keep their own licences, listed in `Libs/LICENSES.txt`.
