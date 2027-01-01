# Companions

Companions are party members that a player makes, levels and dresses. Each one is a character like the
player's own, with its own inventory, that the server logs in and plays. They keep a level and experience
for every job and a set of gear for every main job. "Companion" is a working name.

## The party

The party is made on the PLAY page of the launcher, which saves it in `roguelite_party` for the whole
account. Nobody needs a command to play. Whenever the player logs in or enters a zone, the server:

- makes a character for each companion that doesn't have one yet,
- changes the job and support job of those that got others,
- calls everyone who is in the party and missing, in order, and sends the others home.

It calls 2 companions, and one more for each rank of the party size upgrade. It doesn't call anyone in a mog
house, in a battlefield, in an alliance or in another player's party, and tries again in the next zone.

Companions can take any job their player has unlocked. A new character has the six starter jobs. They
have no enmity bonus: a warrior gets an enemy's attention with Provoke, from level 5.

Called companions follow the player into every zone, towns too, a few seconds later. They keep their HP,
MP, TP, status effects and ability recasts. One that was dismissed or left the party comes back in the next
zone. After a warp inside a zone they appear next to the player. A gained level counts at once. They always
have the highest skills and every scroll spell of their jobs and level.

They take part in the game as players do:

- They count toward the player limit of a battlefield.
- They earn experience like any party member, but gil and unclaimed loot go to the player.
- `isCompanion()` tells them apart in Lua. `isPC()` is true and `isTrust()` is false for them. A script that
  pays everyone in the party should skip them.
- They are a new entity after each zone change, so scripts shouldn't keep a reference to one.

## Commands

These are for testing, and for gear until there is a window for it. If the launcher has saved a party, it wins
over `call` and `dismiss` in the next zone. Without one, `dismiss` lasts until the next `call`.

| Command | What it does |
| --- | --- |
| `!companion list` | Shows everyone the player has |
| `!companion new (name) (race) (job) {face}` | Makes one at level 1. Races: `humem humef elvaanm elvaanf tarum taruf mithra galka` |
| `!companion call (name or all)` | Calls them into the party |
| `!companion dismiss (name or all)` | Sends them away |
| `!companion job (name) (main)` | Changes the job, while dismissed |
| `!companion gear (name)` | Shows jobs and gear |
| `!companion equip (name) (slot) (item)` | Gives an item from the player's inventory, or puts on one it carries, while called |
| `!companion unequip (name) (slot or all)` | Takes it back, while called. `all` also returns the gear of its other jobs |
| `!companion delete (name)` | Removes them for good. They can't hold gear |
| `!companion level (name) (level)` | GM only |

## Roles

Each companion has a role from its job. `!order (name) role` gives it another one that suits the job.

| Role | Who has it | Where it stands and what it does |
| --- | --- | --- |
| Tank | The first of: an ordered tank, PLD, RUN, NIN, an ordered off-tank, WAR, another fighter with a support WAR | Nearest to the enemy, so that Decoy Shot gives it the enmity. The only one with Provoke and Flash on the main enemy |
| Off-tank | Other PLD, RUN and NIN | At the enemy's side. Takes other enemies that attack the party, and becomes the tank when the tank is down |
| Fighter | The other jobs that fight up close | At the enemy's sides, a step farther away than the tank |
| Shooter | RNG, or COR by order | At the sweet spot of the weapon |
| Healer | WHM, SCH, or RDM by order | Farther back. Does not fight up close |
| Caster | BLM, SMN, GEO, SCH with another healer, or RDM and BRD by order | Farther back. Does not fight up close |

- A player with a tank job can be the tank too, before companions with the same job. Another companion is the tank then
  only by order.
- Fighters with Sneak Attack stand behind the enemy. While Trick Attack is ready they line up behind the tank.
  They use each only from the place where it works.
- With Decoy Shot up, a ranger stands behind the tank at the sweet spot, or as far away as it can shoot if the enemy is a
  boss or a notorious monster.
- Nobody goes to another place while the enemy is after them.

## Orders

`!order (name or all) (what)` works in macros, at any time.

| Order | What it does |
| --- | --- |
| `role auto`, `tank`, `offtank`, `fighter`, `shooter`, `healer`, `caster` | Gives a role |
| `ws auto`, `ws hold` | Chooses weapon skills by itself, or never uses them |
| `ws (name or id)` | Only uses this one, as long as the weapon has it |
| `ws now` | Uses one at once, also while holding. Needs 1000 TP |
| `2hr` | Uses the two-hour ability. Companions never do so by themselves |
| `chain open (name)`, `chain close (name)` | Opens skillchains for that party member, or closes theirs |
| `chain off` | Uses weapon skills without a partner |

`!order` alone tells what everyone does. Orders last until they are changed, also after a zone change.
An opener waits until the partner has 1000 TP, or until its own TP is full, and then uses the weapon skill that gives the best skillchain
with what the partner has. A closer waits for the partner's weapon skill, at any TP. With a weapon skill chosen by `ws`
they only use that one. The others don't use a weapon skill in between. Between two companions, one gets the other part by
itself. While the partner is down or fights something else, they act as without one.

Summoners also use the strongest pact of their avatar while Astral Flow is up.

## Going into a fight

Companions attack as soon as the player does. They don't wait for the player's first swing, as trusts do.

On retail, nobody can engage again until some time after a fight. Here the player draws the weapon at once, and that time
is added to the first swing. A first swing takes 3 seconds, as on retail.

## Tanks, support jobs and enemies that join in

- The tank uses Provoke whenever it is ready, with WAR as main or support job.
- A paladin who tanks also uses Shield Bash (from 15, with a shield) and Flash (from 37), and cures party members
  below 80% HP while the enemy is after someone else, because cures draw enemies too.
- Support jobs also bring their abilities, as far as their level has them: sambas and waltzes, rolls, and Light Arts, or
  Dark Arts for black mages and dark knights. Pets and blue magic are only for main jobs.
- Aggressive enemies leave companions alone, until an enemy has them on its hate list. From then on other
  enemies nearby can notice them too, by the rules that apply to the player. Enemies in a run don't link by family.

## Dancers

Dancers choose their dances one after another: first those with the main job, you included, and then the support dancers.

- Only one of them dances a samba. An enemy only keeps the samba of whoever hit it last, so a second one would be
  wasted TP. The others take over if nobody has started one after about 14 seconds.
- They use a waltz if nobody before them has helped within about 2 seconds, or at once below 25% HP.
- Each uses another step: Quickstep, Box Step (from 30) or Stutter Step (from 40).

## Rangers

- They shoot from the sweet spot of their weapon, where the distance costs no attack. It is closest for guns and
  farthest for longbows. A ranger that an enemy is after
  stays where it is, and moves back once the enemy turns to someone else.
- Wide Scan of a companion in the same zone also works for the player, with the longer range of the two. The list is
  centered on the player. In a run the companion's job needs its own purchase.

## Pets, rolls, blue magic and arts

These come from the job's level, without the quests, scrolls, dice or fights that a player has them from:

- Beastmasters call a jug pet from level 1, send it at the enemy, use its own moves once they have Ready and heal
  it with Reward. They don't charm. The pets are a hare, a sheep from 6, a mandragora from 11, a funguar from 17,
  and stronger ones from 23.
- Dragoons call their wyvern at once and heal it with Spirit Link.
- Summoners have all avatars from level 1. In a fight they call the one whose element the enemy resists least, or
  Carbuncle if someone is hurt and nobody else cures. Below level 20 they only call Carbuncle, to save MP.
  They use Blood Pacts for cures, enhancements and damage, and release the avatar afterwards, because it costs MP.
- Puppetmasters get the Valoredge frame at level 10, the Sharpshot frame at 20 if a warrior or paladin is there, and the
  Stormwaker frame at 30 if nobody else cures. They need an animator for maneuvers.
- Blue mages set one cure, Cocoon, Refueling and the strongest attacks that their slots and points allow.
- Corsairs keep two rolls up and double up while it is safe. They use Quick Draw with a gun and bullets.
- Scholars use Light Arts, or Dark Arts if a white mage, red mage or other scholar is there, each with its addendum.

A pet goes along to the next zone. `scripts/globals/companion_jobs.lua` has all of this.

`CONSUME_JOB_ITEMS` in `settings/default/map.lua` is off. Nobody needs or uses up ninja tools, Quick Draw cards, pet
food, automaton oil or angons, players included. Food or oil that is equipped still decides how much is healed. Without
any it is the best for the level.

Call Beast needs a jug in the ammunition slot, which decides the pet and is never used up. The hare, sheep, mandragora
and funguar come earlier than in FFXI: their jugs need level 1, 6, 11 and 17.

## Knockouts

- When the player is knocked out, companions fight on. They finish the enemy, turn on others that attack
  the party, and then wait beside the player.
- A companion that is knocked out stays where it fell, also after a zone change, until someone raises it.
  It earns nothing meanwhile.
- White mages (level 25), red mages (38) and paladins (50) cast Raise on the player and on companions.
  In a fight they first heal anyone below half HP, and they don't start while the enemy is on them.
  After a fight they walk up to the fallen.
- After a fight, white mages, red mages, scholars and paladins remove status effects and then cure everyone below the
  HP where they cure in a fight, as far as they know the spells. They do it while the player stands still. Then they
  rest. Those who rest only get up to heal again with half of their MP back.
- A battlefield counts as lost once the player and all companions are down.
- They take a raise at once, and stand up with full HP when the player returns to the home point.
- Nobody earns experience from an enemy that dies while the player is down.

`settings/default/map.lua` has the rules for the player: `DEATH_TIME_LIMIT` (minutes until the return to
the home point), `RAISE_WEAKNESS` (also for companions) and `EXP_RETAIN`. `CONSUME_AMMO` decides whether shots and throws
use up ammunition, and `KEEP_TP_THROUGH_ZONING` whether TP lasts through a zone change, for everyone. They differ from retail.

Settings are in `settings/default/main.lua`: `ENABLE_COMPANIONS`, `COMPANION_ROSTER_LIMIT`,
`COMPANION_PARTY_LIMIT` and `COMPANION_SUPPORT_JOBS` (off).

## Where things are

- `src/map/utils/companionutils.*`: making, saving, logging in and out, gear, skills and spells
- `src/map/ai/controllers/companion_controller.*`: following, fighting, raising and resting
- `src/map/ai/helpers/gambits_container.*`: the rules for abilities and spells, shared with trusts
- `scripts/globals/companion.lua`: names, messages and call rules
- `scripts/globals/companion_tactics.lua`: how each job fights, as gambits
- `scripts/globals/companion_roles.lua`: who has which role, and where it stands
- `scripts/globals/companion_orders.lua`: orders from the player
- `scripts/globals/companion_jobs.lua`: pets, rolls, blue magic and arts
- `scripts/commands/companion.lua`, `scripts/commands/order.lua`: the commands
- `sql/char_companions.sql`: which characters are companions, and whose. The rest is in the `char_*` tables,
  under an account of its own that nobody can log in to
- `tools/migrations/093_companion_characters.py`: converts the companions of older versions.
  `python tools/dbtool.py update full` runs it
- `scripts/tests/systems/companions/`: the tests

## Known limits

- No charmed pets or ancient magic.

## Credits

The feature follows the squad system of XI: Forever Offline (XIFO), a GPL v3 fork of LandSandBoat.
Making them real characters that the server logs in is its idea too. The code was written for this
project.
