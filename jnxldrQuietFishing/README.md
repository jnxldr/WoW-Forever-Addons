# jnxldrQuietFishing

While a fishing pole is in the main hand:

- **Space** casts Fishing. Once the line is out and the game's soft interact targets the bobber, Space reels in;
  if the bobber isn't targeted, Space casts again. When a fish gets away, the next cast waits for a new press of
  Space (time for a lure); letting go of the reeling press doesn't cast.
- **Shift+Space** jumps.
- **Sound**: music, ambience and speech off, sound effects on and at least 90 %, so the splash stands out.

Everything is undone when the pole comes off. Soft interact is widened while fishing (on, arc at least 2, range at
least 30) so it can find the bobber, and put back afterwards.

No window, bar or catch messages: the UI stays as EllesmereUI draws it.

Up to 1.0 it was called jnxldrFishing (command `/jfish`); 1.1 is the same add-on under its new name.

## Details

- Keys are temporary override bindings; your own key bindings are never edited. They can't change in combat, so they
  are dropped as combat starts (Space jumps in a fight) and come back when it ends.
- A changed setting is put back only if it still has the value jnxldrQuietFishing set, so a change you make while fishing
  stays. Whatever a crash or logout left changed is settled at the next login.
- Don't run it together with Forever Fishing (both bind Space and change the sound); it warns at login if both load.
  EllesmereUI's double-right-click cast works alongside.

## Install

Copy the `jnxldrQuietFishing` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game (a new add-on isn't
picked up by `/reload`).

## Command

`/qfish`: pole, Fishing rank, what Space and Shift+Space do now, and the changed settings with their values before.

## License

MIT.
