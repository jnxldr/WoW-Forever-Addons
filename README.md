# WoW-Forever-Addons

Small add-ons and patches for **World of Warcraft: Forever** (client 1.60.1, `## Interface: 16001`).
They aren't on CurseForge or Wago: download them from here. My published add-on, Gratuity, has its own repo:
[jnxldr/WoW-Gratuity](https://github.com/jnxldr/WoW-Gratuity).

## jnxldrTweaks

[jnxldrTweaks](jnxldrTweaks/) is one add-on with one settings window (`/jt`) for a set of small tweaks, each switchable
per character; `/jt <feature> on` / `off` switches one:

| Feature | What it does | Command |
|---|---|---|
| Best Bandage | One macro that always uses the best bandage in your bags your First Aid skill allows | `/jt bandage` |
| Hide Names in Cities | Hides friendly player names while resting in cities and inns (and in areas you add), shows them everywhere else | `/jt citynames` |
| No Names with Alt+Z | Alt+Z also hides every name above heads; your settings come back with the UI | `/jt cinematic` |
| Trash Button | When your bags are full (or nearly: you choose), a button for the cheapest grey item in them: Shift-click destroys it, right-click skips it | `/jt trash` |
| Spacebar Fishing | With a pole equipped: Space casts and reels in, Shift+Space jumps, music off so the splash stands out | `/jt fishing` |
| Plainsrunning Switch | Tauren: switch the racial's speed buff on or off | `/jt plainsrunning` |
| Mouseover Markers | Keys that mark the unit under the mouse (else your target); press again to remove. Works in combat | `/jt markers` |
| Graphics Profiles | Graphics, camera and screenshot CVars from a profile per character, kept after the game's settings reset them | `/jt graphics` |

Its [README](jnxldrTweaks/README.md) covers install, the settings window and every command.

These features used to be eight separate add-ons (jnxldrBandage, jnxldrNoCityNames, jnxldrCinematicNames, jnxldrTrash,
jnxldrQuietFishing, jnxldrPlainsrunning, jnxldrMouseoverMarkers, jnxldrForeverTweaks). If you use any of them, install
jnxldrTweaks next to them and log in on each character once: it takes their settings over and switches them off (see
[Moving from the separate add-ons](jnxldrTweaks/README.md#moving-from-the-separate-add-ons)). Their last versions are in
the history: [commit 68d3bb4](https://github.com/jnxldr/WoW-Forever-Addons/tree/68d3bb4).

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
under their authors' licences. Embedded libraries (jnxldrTweaks `Libs/`) keep their own licences, listed in `Libs/LICENSES.txt`.
