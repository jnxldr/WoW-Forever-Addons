# jnxldrBandage

One action bar button for bandages. The add-on keeps a macro, **jnxldrBandage**, pointed at the best bandage in your bags
that your **First Aid skill** (and level) lets you use. When you run out of Heavy Silk, it moves on to Silk; when you
learn Mageweave and buy some, it switches up. The button shows that bandage's icon and how many you have.

- On WoW Forever bandages need First Aid skill, not a character level (only Dense Runecloth also needs level 50).
  A bandage your skill is too low for is skipped, so the macro never tries one that fails.
- With none in your bags the button shows the best bandage you *could* use, greyed with 0.
- Who gets the bandage is up to the game: your friendly target, else you. With the game's mouseover cast option on, the
  unit under the mouse.
- Battleground bandages (Warsong Gulch, Arathi Basin, Alterac, Darkspear Islands) are not used: they only work inside
  their battleground.
- The macro is a General (account-wide) macro. Each character rewrites it for its own skill when it logs in.
- In combat the game doesn't let add-ons edit macros: a change waits until the fight ends.

Bandages, best first: Dense Runecloth (skill 300, level 50), Heavy Runecloth (225), Crystal Infused (225), Runecloth
(200), Heavy Mageweave (175), Mageweave (150), Heavy Silk (125), Silk (100), Heavy Wool (75), Wool (50),
Heavy Linen (20), Linen (1).

## Commands

| Command | |
|---|---|
| `/bandage create` | makes the macro (or finds it) and puts it on your cursor: drop it on an action bar |
| `/bandage status` | your First Aid skill, the bandage it uses, the bandages in your bags and why any is skipped, the macro text |

Deleting the macro in `/macro` is fine: the add-on then does nothing until `/bandage create`.

## Install

Copy the `jnxldrBandage` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game.

## License

MIT, see [LICENSE](../LICENSE).
