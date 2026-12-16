# jnxldrPlainsrunning

Switch the Tauren racial **Plainsrunning** on or off. On WoW: Forever it builds up +2% movement speed for every 5 seconds
you keep moving, up to 60%. Handy most of the time, but not when you want to keep pace with a group, an escort or a
friend. While Plainsrunning is **off**, its speed buff is removed as soon as it appears. Switch it back **on** and it builds
up again as you move.

- The game doesn't let add-ons remove buffs in combat, so a buff that appears during a fight goes when the fight ends.
- Only the speed buff (spell 1299038) is removed, never the racial itself or any other buff.
- On characters that aren't Tauren the add-on does nothing: no minimap button, no status box.
- If the game ever blocks the removal, the add-on tries the other way once, then stops and says so in chat instead of
  filling your error log (`/reload` to try again).

## Switching

- **Minimap button** (the Barrens icon, grey while Plainsrunning is off): click to switch, right-click to change the
  status box. The tooltip shows the current speed bonus and how many buffs were removed this session. Also in the
  add-on compartment (the list under the minimap's add-on button).
- **Key binding**: Options > Key Bindings > AddOns > *Switch Plainsrunning on/off*.
- `/plains`

A short **status box** ("Plainsrunning ON" / "OFF") shows in the middle of the screen when you switch; drag it to move it.

## Commands

| Command | |
|---|---|
| `/plains` | switch on/off |
| `/plains on` / `off` | keep Plainsrunning / remove it whenever it appears |
| `/plains status` | state, current speed bonus, buffs removed this session |
| `/plains box brief` | status box shows for a moment when you switch (default) |
| `/plains box always` | status box stays up while Plainsrunning is off, as a reminder |
| `/plains box off` / `reset` | no status box / back to its default place |
| `/plains minimap on` / `off` | show / hide the minimap button (the compartment entry stays) |

Settings are saved for the whole account. A new install starts with Plainsrunning **off**.

## Install

Copy the `jnxldrPlainsrunning` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game.

## License

MIT, see [LICENSE](../LICENSE). The bundled libraries in `Libs\` keep their own licences (`Libs\LICENSES.txt`).
