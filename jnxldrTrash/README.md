# jnxldrTrash

One button for bag space. It shows the **cheapest grey item** in your bags (stack size x vendor price, so a whole stack
is weighed) with its value under it. When your bags are full and you just looted something better, Shift-click it and
the least valuable junk is gone.

- **Shift+left-click**: destroys that item. Grey items go without a confirmation popup, so this is one click. Nothing
  happens in combat or while your cursor holds something. A chat line says what was deleted and what it was worth.
- **Right-click**: skips that item on this character (it isn't offered again); the next cheapest one takes its place.
- **Ctrl+right-click**: clears every skip on this character.
- **Drag** to move the button; the place is kept for all characters.
- **Tooltip**: the item, then the next ones (up to 15) with their values, and the total of all grey items.

Only grey (poor quality) items are ever offered. An item whose price the game hasn't loaded yet is left out until it has
one, so an item of unknown value is never the one offered. With no grey items the button shows a greyed bag.

## Commands

| Command | |
|---|---|
| `/trash` | how many grey stacks you carry, their value, and the next one to go |
| `/trash show` / `hide` | show or hide the button |
| `/trash reset` | button back to its default place (the centre of the screen) |
| `/trash skips` | the items skipped on this character, with their item IDs |
| `/trash unskip <id>` / `unskip all` | stop skipping one item, or all |

## Install

Copy the `jnxldrTrash` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game.

## License

MIT, see [LICENSE](../LICENSE).
