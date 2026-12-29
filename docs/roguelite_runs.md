# Runs

A run takes one player and their companions through a fixed row of rooms. This is the first part of
chapter 1: five rooms.

## Playing

A menu offers to start a run a few seconds after logging in, and again after each run. Only `!run start`
opens it at other times.

| Command | Does |
| --- | --- |
| `!run start` | Opens the start menu. The party is made on the PARTY page of the launcher |
| `!run` | Tells what to do in this room, and where the nearest enemy is |
| `!run next` | Goes on once the room is cleared. The crystal that appears does the same |
| `!run end` | Ends the run. The crystal offers this too, with everything earned kept |

- A run sets the job that everyone has at that moment to level 1. That level is not given back.
- The party is the player and two companions, plus one for each rank of the party size upgrade.
- Clearing a room gets everyone up, heals them and brings them to the level that the next room is made for.
- Every cleared room adds 3% to the EXP from enemies until the run ends.
- A cleared room leaves an upgrade chest and a crystal beside the player. Neither opens by itself.
- Small areas give the map of their zone.
- Everyone starts in the clothes of their race, with a weapon for their job. This gear is taken back when the run
  ends. What they wore before comes off at the start, and stays in the bag.
- Armor has a defense that grows with the level of its wearer, see below.
- Runs give no other gear yet, so everyone takes less damage in its place (`xi.roguelite.gearMods`).
- Companions who join the party after the start are sent away until the run is over.
- The run is lost once everyone is down, or when the player is sent home. Logging out also ends it.
- Exits are closed.

## Rewards

Each enemy pays 1 job point, and each cleared room pays job points and merits. Every job in the party
gets the full amount. Rewards are saved at once and are kept when the run is lost. An account that never
had merits is topped up to 10 at the end of its first run.

## Upgrade chests

A chest offers three different upgrades, up to five with merits, and the player picks one. It counts for the
whole party until the run is over, and copies stack. `!run` lists what the party has. There is one chest for
each cleared room, one more for finishing every side objective of an open area, and one before the first room
with the early chest upgrade. Chests don't stay when the player leaves the room.

Not built yet: the choice of gil in place of an upgrade, Haggler, and the legendary upgrades Second Wind,
Endless Chain, Mana Echo, Close Ranks, Bloodlust, Volley and Free Casting.

## Purchased upgrades

They are read when the run starts. These work: party size, max HP, max MP, the seven attributes,
critical hit rate, enemy critical hit rate, spell interruption rate, EXP, chest options, and the reraise and
early chest for the next run.
The others, and everything bought for a job, do nothing yet. Next-run upgrades that do nothing yet are
kept.

## Armor

Each armor set has its best levels. Its defense grows quickly there, and the full set gains only 1 for every 5 levels
after them. Each piece has the same share of the set as in FFXI. Sets that several kinds of jobs share go by the job of
the wearer. Gear that isn't in the list, which includes everything from level 72, keeps the defense it has. All of this
only counts during a run.

The sets and their numbers are in `scripts/globals/roguelite_armor.lua`. The launcher writes the lowest and highest
defense of each piece into the item descriptions of the game, from `launcher/item_text.txt`. After a change to the
numbers, run the tests of `roguelite.run`: they rewrite that file and fail once. Commit it with the change.

## The run window

The launcher loads an Ashita add-on with the game, which shows the room, its objectives, upgrade chests and what
is in effect. Its buttons send the commands above, `!run pick` for a chest, and it works beside the menus of the
crystal and the chest. It can be made small with its button or `/roguelite`, but not closed or moved off the screen.

The server sends the state in packets with the unused id `0x1F0`, once a second at most and only when something changed.
It only does so after the add-on said `!run ui 1` in this zone, so a game without it never gets one. The add-on
keeps the packets from the game. When you change what is sent, change `scripts/globals/roguelite_ui.lua` and
`launcher/addons/roguelite/protocol.lua` together.

## Files

| File | Holds |
| --- | --- |
| `scripts/globals/roguelite_rooms.lua` | Rooms, places, enemies, rewards. Tuning happens here |
| `scripts/globals/roguelite_chests.lua` | What upgrade chests offer, and their odds |
| `scripts/globals/roguelite_gear.lua` | Starting gear |
| `scripts/globals/roguelite_armor.lua` | Armor sets and their defense |
| `scripts/globals/roguelite.lua` | The run |
| `scripts/globals/roguelite_ui.lua` | What the run window is told |
| `scripts/commands/run.lua` | The command |
| `launcher/addons/roguelite/` | The run window |
| `scripts/tests/systems/roguelite/run.lua` | Tests |

Enemies are made for the run and disappear with it. The zone's own enemies are removed while the player
is in a room, and come back later.
