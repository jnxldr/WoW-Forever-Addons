# jnxldrNoCityNames

A small, dependency-free add-on for World of Warcraft: Forever. It **hides** friendly player names while you are **resting**
(capital cities and inns) or in an **extra area**, and **shows** them everywhere else: out in the world, in dungeons, raids,
battlegrounds and arenas.

Follower dungeons and delves are left to EllesmereUI, which hides friendly player plates there and restores them on exit.

Extra areas: the **Deeprun Tram** is built in (instance map 369). Add your own while standing in them with `/nocitynames add`;
the list is account-wide (SavedVariables `jnxldrNoCityNamesDB`). An area is a whole map: the zone's world map (its uiMapID), or for
places without one, the instance map. Continents can't be added.

It switches two settings together, to 0 there and 1 elsewhere:
| CVar | What it shows |
|---|---|
| `UnitNameFriendlyPlayerName` | The game's own name above the head (Options > Interface > Names > Friendly Players) |
| `nameplateShowFriendlyPlayers` | Friendly player nameplates. With EllesmereUI's *Show EUI Friendly Player Nameplates* on, these are EllesmereUI's styled names (class colour, font, guild). Older clients call it `nameplateShowFriends`; whichever exists is used |

Friendly player **minions** (pets, totems, guardians) are hidden in the same places. Outside, the add-on doesn't force them on: it
puts back the values they had before it hid them (kept in `jnxldrNoCityNamesDB`, so a logout in a city doesn't lose them).
`/nocitynames minions off` leaves minion names alone.
| CVar | What it shows |
|---|---|
| `UnitNameFriendlyMinionName` | The game's own minion name above the head (Options > Interface > Names > Friendly Players > Minions) |
| `nameplateShowFriendlyPlayerMinions` | Minion nameplates. Other clients call it `nameplateShowFriendlyMinions`; whichever exists is used |

A minion setting you change in the game options while you're in a city is replaced by the remembered value when you leave.

It checks on login, on every zone and sub-zone change, and when your resting state changes. Nameplate settings can't be changed
in combat, so a switch that comes up then waits until combat ends. It is silent unless the game refuses a change.

While it is enabled the add-on owns both settings: changing them in the game options lasts only until the next check.

Up to 2.0 it was called jnxldrCityNames (command `/citynames`); 2.1 is the same add-on under its new name, with its own saved
area list (`jnxldrNoCityNamesDB`), so areas added under the old name have to be added again.

Up to 1.3 the add-on did the opposite (names only in cities, dungeons and chosen areas). 2.0 clears the old area list once, since
an area added for "names on" would now hide them.

## Install
1. Copy the whole `jnxldrNoCityNames` folder into `<WoW install>\_forever_\Interface\AddOns\`, for example
   `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\jnxldrNoCityNames\`.
2. Restart the game after the first install, and after an update that changes the `.toc` (to be safe); a `.lua`-only update
   needs only `/reload`. Check that jnxldrNoCityNames is enabled in the AddOns list.

## Slash commands
| Command | What it does |
|---|---|
| `/nocitynames status` | Where you are (zone, map ID, instance ID, instance type), whether names are hidden and why, and each setting's current value (flagged if the last write was refused) |
| `/nocitynames add` | Adds the area you're in to the extra areas (names hidden there) |
| `/nocitynames remove` | Removes the area you're in from your list |
| `/nocitynames list` | Lists the extra areas |
| `/nocitynames minions off` | Leaves minion names alone (puts back their remembered values first); `on` switches them again (default) |
| `/nocitynames off` | Shows names and stops switching until `/nocitynames on` or the next login |
| `/nocitynames on` | Resumes switching |

To stop for good, disable the add-on in the AddOns list; names then stay as the add-on last left them, so set them in the
game options once.

## EllesmereUI
- EllesmereUI sets `UnitNameFriendlyPlayerName` to 1 at login when *Show EUI Friendly Player Nameplates* is on. That runs before
  jnxldrNoCityNames' first check, so jnxldrNoCityNames has the last word.
- EllesmereUI leaves friendly nameplate visibility to the player, except in follower dungeons, where it hides them and puts back
  what was there on exit. jnxldrNoCityNames doesn't touch either setting there.
- EllesmereUI's *Show Friendly Pet Nameplates* toggle writes the minion settings only when you click it. Click it outside a city:
  clicked in a city, jnxldrNoCityNames puts the old values back when you leave.

## License
MIT.
