# WoW-Forever-Addons

Small add-ons and patches for **World of Warcraft: Forever** (client 1.60.1, `## Interface: 16001`).
They aren't on CurseForge or Wago: download them from here. My published add-on, Gratuity, has its own repo:
[jnxldr/WoW-Gratuity](https://github.com/jnxldr/WoW-Gratuity).

## Add-ons

| Add-on | What it does | Command |
|---|---|---|
| [jnxldrNoCityNames](jnxldrNoCityNames/) | Hides friendly player names (EllesmereUI nameplates included) while resting in cities and inns, and in chosen areas such as the Deeprun Tram; shows them everywhere else | `/nocitynames` |
| [jnxldrCinematicNames](jnxldrCinematicNames/) | Hiding the UI with Alt+Z (Toggle User Interface) also turns every name above heads off; showing it again puts your own name settings back | `/cinames` |
| [jnxldrQuietFishing](jnxldrQuietFishing/) | With a fishing pole in the main hand: Space casts and reels in, Shift+Space jumps, music off and effects up so the splash stands out. All undone when the pole comes off | `/qfish` |
| [jnxldrForeverTweaks](jnxldrForeverTweaks/) | Applies a set of graphics, camera and screenshot CVars (denser, longer grass, further zoom, PNG screenshots) at login, and again after the graphics settings reset them; named profiles per character, ready-made profiles (Max and Super past the game's graphics menu, MidRange with the game's own mid-range values), NPC names in any mix (e.g. quest and vendors without hostile mobs), a settings panel with sliders and a minimap button | `/ftweaks` |
| [jnxldrPlainsrunning](jnxldrPlainsrunning/) | Switch the Tauren racial Plainsrunning on or off: while off, its movement speed buff is removed as soon as it appears (outside combat). Minimap button, key binding, short status box | `/plains` |
| [jnxldrBandage](jnxldrBandage/) | One macro that always uses the best bandage in your bags that your First Aid skill allows; its icon and count follow your bags | `/bandage` |
| [jnxldrTrash](jnxldrTrash/) | One movable button showing the cheapest grey item in your bags (stack x vendor price): Shift-click destroys it, right-click skips it; tooltip lists the rest with their values | `/trash` |
| [jnxldrMouseoverMarkers](jnxldrMouseoverMarkers/) | Keys (F1-F6 by default, all eight markers bindable in its settings) put a target marker on the unit under the mouse, or on your target; press again to remove it. Works in combat | `/mmarkers` |

Each folder's README explains the details and what to edit.

### Install

1. **Code > Download ZIP** on this page (or clone the repo).
2. Copy the add-on folders you want (e.g. `jnxldrQuietFishing`) from the zip into `<WoW install>\_forever_\Interface\AddOns\`.
   The `.toc` must sit directly inside the copied folder: `AddOns\jnxldrQuietFishing\jnxldrQuietFishing.toc`.
3. Restart the game, then check the add-on is enabled in the AddOns list on the character screen.

To update, replace the folder the same way. Settings saved by the add-ons are kept.

## Patches for other add-ons

Fixes and tweaks for third-party add-ons, as diffs against a named release. Only diffs are published here, never the
patched files: the code belongs to each add-on's author. A patch stops applying when the add-on updates. Each folder
says what the patch changes and whether it is still needed.

| Add-on | Patch |
|---|---|
| [ForeverBlessings 3.0.0](patches/ForeverBlessings-3.0.0/) | Mini bar tooltip on the left of the slot; plus a link to ContiHan's Priority Mode fix |
| [OpenMap 0.8.14, 0.8.15](patches/OpenMap-0.8.14/) | Ctrl-click drops an OpenMap pin again instead of the game's waypoint (upstream #524) |

To apply one, open a terminal in the add-on's installed folder and run `git apply <file>.diff` (or `patch -p1 < <file>.diff`).
Make a copy of the file first.

## Tools

- `tools/lua_strcheck.py`: catches raw line breaks and invalid escapes in Lua strings, which some Lua syntax checkers miss.
- `tools/package_addon.ps1 -AddOn <name>`: zips one add-on from the last commit into `dist\`, e.g. to attach to a GitHub release.

## Transparency

These add-ons were made with [Claude Code](https://claude.com/claude-code). Claude worked out the client's behaviour, wrote
the code and the docs; I decided what to build, reviewed it and tested it in game.

## License

[MIT](LICENSE) for the add-ons and tools in this repo. Patches under `patches/` change other people's add-ons: those stay
under their authors' licences. Embedded libraries (jnxldrForeverTweaks `Libs/`) keep their own licences, listed in `Libs/LICENSES.txt`.
