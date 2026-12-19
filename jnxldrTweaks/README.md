# jnxldrTweaks

**In development (0.7.0).** One add-on for the small `jnxldr*` add-ons in this repo, with one settings window. Each
add-on becomes a **feature** of jnxldrTweaks that you can switch on or off per character. Features are moved in one at a
time; until a feature is here, keep using its separate add-on.

| Feature | Was | Command |
|---|---|---|
| Bandage macro | jnxldrBandage | `/bandage` or `/jt bandage` |
| City names | jnxldrNoCityNames | `/nocitynames` or `/jt citynames` |
| Cinematic names | jnxldrCinematicNames | `/cinames` or `/jt cinematic` |
| Trash button | jnxldrTrash | `/trash` or `/jt trash` |
| Quiet fishing | jnxldrQuietFishing | `/qfish` or `/jt fishing` |
| Plainsrunning | jnxldrPlainsrunning | `/plains` or `/jt plainsrunning` |
| Markers | jnxldrMouseoverMarkers | `/mmarkers` or `/jt markers` |
| Graphics | jnxldrForeverTweaks | `/ftweaks` or `/jt graphics` |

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
| `/jt <feature> on` / `off` | switches a feature for this character |
| `/jt <feature> <command>` | a feature's own command, e.g. `/jt bandage create` |

The old add-ons' commands still work as before. `/plains on` / `off` still switch Plainsrunning itself (keep or remove
the speed buff); `/jt plainsrunning on` / `off` switch the feature, as for every feature.

Key binding: Key Bindings > AddOns > jnxldrTweaks > *Switch Plainsrunning on/off*. A key bound in jnxldrPlainsrunning
moves there by itself when jnxldrTweaks takes over.

`/nocitynames off` now switches City names off for this character until you switch it on again (it used to last
until the next login); names are shown while it's off.

## Moving from the separate add-ons

Install jnxldrTweaks and leave the old add-on enabled. At the next login on each character jnxldrTweaks copies the old
add-on's settings, switches the old add-on off for that character, and asks you to reload. Until the reload the old
add-on keeps running and the feature waits. A character where the old add-on was already off starts with the feature
off too. When every character has logged in once, delete the old folder.

## Install

Copy the `jnxldrTweaks` folder into `<WoW install>\_forever_\Interface\AddOns\` and restart the game.

## License

MIT, see [LICENSE](../LICENSE). `Libs/` keep their own licences, listed in `Libs/LICENSES.txt`.
