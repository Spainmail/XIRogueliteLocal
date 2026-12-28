# Companions

Companions are party members that a player makes, levels and dresses. They keep a level and
experience for every job and a set of gear for every main job, and they fight through the trust
system. "Companion" is a working name.

## Commands

| Command | What it does |
| --- | --- |
| `!companion list` | Shows everyone the player has |
| `!companion new (name) (race) (job) {face}` | Makes one at level 1. Races: `humem humef elvaanm elvaanf tarum taruf mithra galka` |
| `!companion call (name or all)` | Calls them into the party |
| `!companion dismiss (name or all)` | Sends them away |
| `!companion job (name) (main)` | Changes the job, while dismissed |
| `!companion gear (name)` | Shows jobs and gear |
| `!companion equip (name) (slot) (item)` | Gives an item from the player's inventory, while dismissed |
| `!companion unequip (name) (slot or all)` | Takes it back, while dismissed |
| `!companion delete (name)` | Removes them for good. They can't hold gear |
| `!companion level (name) (level)` | GM only |

Companions can take any job their player has unlocked. A new character has the six starter jobs. They
have no enmity bonus: a warrior gets an enemy's attention with Provoke, from level 5.

Called companions follow the player to the next zone and keep their HP, MP, TP, status effects and
ability recasts. Where they can't be called, such as in a town, they wait for a zone where they can.
They stop following when they are dismissed, or when the player returns to the home point. After a
warp inside a zone they appear next to the player. A gained level counts at once.

## Knockouts

- When the player is knocked out, companions fight on. They finish the enemy, turn on others that attack
  the party, and then wait beside the player.
- A companion that is knocked out stays where it fell, also after a zone change, until someone raises it.
  It earns nothing meanwhile.
- White mages (level 25), red mages (38) and paladins (50) cast Raise on the player and on companions.
  In a fight they first heal anyone below half HP, and they don't start while the enemy is on them.
  After a fight they walk up to the fallen.
- A battlefield counts as lost once the player and all companions are down.
- Nobody earns experience from an enemy that dies while the player is down.

`settings/default/map.lua` has the rules for the player: `DEATH_TIME_LIMIT` (minutes until the return to
the home point), `RAISE_WEAKNESS` (also for companions) and `EXP_RETAIN`. They differ from retail.

Settings are in `settings/default/main.lua`: `ENABLE_COMPANIONS`, `COMPANION_ROSTER_LIMIT`,
`COMPANION_PARTY_LIMIT`, `COMPANION_SUPPORT_JOBS` (off) and `COMPANION_EXP_RATE`.

## Where things are

- `src/map/utils/companionutils.*`: saving, gear moves, stats and spawning
- `scripts/globals/companion.lua`: names, messages, call rules and experience
- `scripts/actions/spells/trust/companion.lua`: how each job fights
- `scripts/commands/companion.lua`: the command
- `sql/companion*.sql`: the tables. `python tools/dbtool.py update full` adds them to an existing database
- `scripts/tests/systems/companions/`: the tests

## Known limits

- No pets, blue magic, scholar addendum spells or merit abilities.
- Latent effects, gear set bonuses and scripts that run on equip don't apply.
- Ammunition isn't used up.

## Credits

The feature follows the squad system of XI: Forever Offline (XIFO), a GPL v3 fork of LandSandBoat.
The entity update layout for renamed characters in `src/map/packets/entity_update.cpp` comes from
it. The rest was written for this project.
