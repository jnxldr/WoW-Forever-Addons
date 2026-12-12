# jnxldrCinematicNames

For screenshots and cinematic runs: when you hide the UI with **Toggle User Interface** (Alt+Z by default), every name
above heads goes off too: players, NPCs, mobs, pets, totems and your own. Show the UI again (Alt+Z or Escape) and your
own name settings come back exactly as they were.

- Only Alt+Z (the game's *Toggle User Interface* key, whatever you bound it to) triggers it. Cinematics and full-screen
  windows that hide the UI their own way leave your names alone.
- The values are saved, so a `/reload`, logout or crash with the UI hidden gives them back at the next login.
- Other add-ons that turn names back on while the UI is hidden (e.g. [jnxldrNoCityNames](../jnxldrNoCityNames/) when
  you cross a zone) are overruled until the UI returns.
- Nameplates need nothing: the game hides them with the UI.

## Commands

| Command | |
|---|---|
| `/cinames status` | on/off, and each name setting (with the saved value while names are off) |
| `/cinames off` | Alt+Z leaves names alone (saved) |
| `/cinames on` | back on |

## Install

Copy the `jnxldrCinematicNames` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game.

## License

MIT, see [LICENSE](../LICENSE).
