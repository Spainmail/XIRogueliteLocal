# Runs

A run takes one player and their companions through chapter 1, a fixed row of ten rooms. Everyone goes from level 1 to
about 30.

| Room | Kind | Enemies | Where |
| --- | --- | --- | --- |
| 1, 2, 4, 7 | Small room | Level 1 to 2, 3 to 5, 10 to 12, 18 to 20 | Four of the nine small zones |
| 3, 6, 9 | Open area | Level 6 to 10, 14 to 18, 23 to 28 | La Theine Plateau, Valkurm Dunes and Eastern Adoulin |
| 5, 8 | Mini-boss | Level 15, 23 | Two of five arenas |
| 10 | Boss of the chapter | Level 31 | Where this boss is on retail |

The small zones are Middle Delkfutt's Tower, Periqia, Leujaoam Sanctum, Nyzul Isle, Mamool Ja Training Grounds, Nashmau,
Everbloom Hollow, Ghoyu's Reverie and Outer Ra'Kaznar. Each has three places to start and at least five for enemies. A run
picks one start for each, and three places for enemies that are at least 40 yalms from it.

Rows of statues stand in open passages out of a small zone. They don't stop anyone, so whoever walks past them is put back.

La Theine Plateau has 170 enemies and Valkurm Dunes 120, about one every 70 and 60 yalms. All are placed on ground that
the player can walk to, not on the cliffs.

The order of the areas is random, and none comes twice in a run. Areas and mini-bosses that a player hasn't met yet come
first, over all runs of the server, and the last one never comes back right away. The server variables that begin with
`[Run]SeenArea` and `[Run]SeenBoss` keep them. They hold places in the lists, so after a change to a list one can come back early.
Later, with a large enough pool of mini-bosses, their draw is meant to be fully random.

A party of six should be all but required from the ninth room on. Practice runs without any upgrade from the launcher,
16 for each number:

| Won by a party of | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- |
| Room 9 | 0 | 4 | 4 | 11 |
| Room 10 | not tested | 2 | 6 | 11 |

The practice player attacks and uses weapon skills, but doesn't plan or retreat. No capture backs the numbers of the rooms.

## Playing

PLAY in the launcher goes straight into a run: it sets the character variable `[Run]Start` to 1, and the run starts
a few seconds after logging in. Without it, a menu offers to start one. The menu also comes after each run, and can
close the game. Only `!run start` opens it at other times.

| Command | Does |
| --- | --- |
| `!run start` | Opens the start menu. The party is made on the PLAY page of the launcher |
| `!run` | Tells what to do in this room, and where the nearest enemy is |
| `!run next` | Goes on once the room is cleared. The crystal that appears does the same |
| `!run gear` | Changes what companions wear of the gear you found. The crystal offers it too |
| `!run feed (companion id) (item id)` | Gives a companion one of the foods from your bag. They eat it at once, or when the food before wears off |
| `!run traits` | Tells the traits of the party with their ranks. Each bought bonus of a trait is a rank. The game itself can only list the names |
| `!run end` | Ends the run and shows the results. The crystal offers this too, with everything earned kept |
| `!run finish` | Leaves the results |

- A run sets the job that everyone has at that moment to level 1. That level is not given back.
- Whoever changes a job in the launcher while the game is open has it from the next run on. The launcher writes main job + 256 * support
  job into the character variable `[Run]Jobs` of the player or the companion, and the run deletes it.
- A support job is always at half the level of the main job. The player learns its spells too.
- The party is the player and two companions, plus one for each rank of the party size upgrade.
- Most EXP comes from enemies, which give two and a half times the usual amount, and from bonus objectives. Clearing a room gives
  some too, and raises whoever is knocked out. HP and MP stay as they are, so the party rests when it needs to. A new
  level still restores both, as in the original game. Whoever is below the lowest level for the next room is brought
  to it.
- Enemies of the small rooms after the first have more HP, so that a skillchain is possible, and hit less hard in return.
- Enemies attack first, by sight or sound, if their family does that in the original game (`aggressive` in `data/zones`).
  Nobody is too strong for them, however low their level is. Those of the first room never attack first.
- Each room has a time for the speed bonus: two minutes and 30 seconds for each enemy that has to fall in a small room,
  20 minutes in an open area, 5 for a mini-boss and 8 for the boss of the chapter. The clock starts when the enemies are
  there and stops when the main objective is done, so resting after that costs nothing. Each percent of the time that is
  left adds one percent to the job points of the room, 50 at most. Nothing is lost when the time is up. These
  numbers are a first guess (`xi.roguelite.zoneTime`), and nothing like them is in the original game.
- "Beat the clock" is a bonus objective of small rooms and bosses. It wants two thirds of that time.
- Every cleared room adds 3% to the EXP from enemies until the run ends.
- A larger party shares the EXP of ordinary enemies as in the original game: each member of a party of four gets 89% of
  what one of three gets, of five 82% and of six 78%. Objectives and bosses give everyone as much as in a party of three.
- Small rooms ask for a number of enemies, and have two more than that. Once enough fell, the others don't attack first.
- The zone is quiet during a run: its own enemies and everything that can be touched are gone, and come back once the
  player has left. Doors stay.
- A cleared room leaves an upgrade chest, a gear chest, a gear seller, a gear smith and a crystal beside the player.
  None of them opens by itself. After a boss they stand around the middle of the arena, each at its own place.
- In an open area the player starts at one entrance, and the main objective is near another. The objectives are notorious
  monsters. Each area has its own, in three lists: for the third, the sixth and the ninth room. Many come from zones
  nearby, and all take the level of the room. The ninth room adds harder ordinary enemies. The undead of Valkurm Dunes
  stay by day there, unlike in the original game.
- No enemy of an open area is placed within 40 yalms of the start, and none attacks first until the player is 20 yalms
  away from it.
- Fights in Nashmau and Eastern Adoulin have the battle music of the wilds nearby, because towns have none.
- In Valkurm Dunes only the 12 goblins attack first. Each is at a spot of its own, more than 80 yalms from the next goblin.
- Eastern Adoulin is a town. Red crabs, jagils and leeches have come ashore, and there are 30 in place of 50,
  because it is much smaller. Pets can be called there, unlike in the original game (`misc` in its `zone.yaml`).
- Small areas and Eastern Adoulin give the map of their zone.
- Everyone starts in the clothes of their race, with a weapon for their job. After the run they get it
  again, and everything else is deleted, see below. With Dual Wield, of the main or the support job, the weapon comes twice in place of a shield. A paladin keeps the
  shield. What they wore before comes off at the start.
- Armor has a defense that grows with the level of its wearer, see below.
- The party takes full damage. Enemies of open areas and bosses hit less hard than in the original game (`enemyDamage` in
  `xi.roguelite.rooms`). Enemies of later regions hit far harder in the original game, but all are alike in a run. Billy
  asked for ten points less of this after v0.1.31, and that is not measured yet.
- Bosses wait in the middle of the arena until someone attacks them. The first arena is never the last one of the run before.
- Companions who join the party after the start are sent away until the run is over.
- The run is lost once everyone is down, or when the player is sent home. Logging out also ends it.
- Exits are closed. Whoever falls through a hole that has no way back up is put back at the entrance of the room.
- Everyone is level 1 again as soon as they are home.

## Rewards

Each enemy pays 1 job point, and each cleared room pays job points and merits. Every job in the party
gets the full amount. Rewards are saved at once and are kept when the run is lost. An account that never
had merits is topped up to 10 at the end of its first run.

## Results

A run is over once the last room is left, the player ends it, or everyone is down. Then the state is `RESULTS`: the
player can't walk, no enemy is left, and the run window shows the results. Its button sends `!run finish`, which takes
back the gear and brings the player home. A completed run has its own music until then (`xi.roguelite.victoryMusic`). Without the window a menu does the same. After a defeat this happens at the
home point. Everything earned is already saved by then, so leaving the game loses nothing.

## Mini-bosses

Each arena has one mini-boss at random, never the same twice in a run. All of them can appear in any arena, except for the boss of the chapter. They wait
at the center until someone attacks. The list is `xi.roguelite.bosses` in `scripts/globals/roguelite_bosses.lua`.

| Mini-boss | Room | How it fights |
| --- | --- | --- |
| Maat | Any | Has the player's job with its two-hour ability, and gives up at 20% HP. Harder than the others. As a beastmaster, summoner, blue mage, corsair, puppetmaster, dancer or scholar he fights like the master of that job, with the same pet |
| Ifrit, Shiva, Garuda, Titan, Ramuh, Leviathan | Any | Use their big attack once at around half HP |
| Colo-colo and two Furies | 5 | All three heal themselves with Drain |
| The Waughroon Kid | 5 | Uses Blow and Blank Gaze twice in a row, and counters below 40% HP |
| Bitoso | 5 and 8 | Cures itself below 50% HP, and can't be silenced |
| A dragon and an ahriman | 8 | The pair of mission 2-3 that belongs to the arena, or any of the three in the other arenas |
| Snoll Tzar | 8 | Grows three times, then explodes for a third of everyone's HP and starts small again |
| Apis | 8 | Changes between a normal, a wild and a hard stance. The hard one takes half damage from weapons and double from magic |

- Several enemies share the HP of the room, and whoever attacks one fights all of them. The arena is cleared once all
  have fallen.
- Their long ailments are cut to between 8 and 45 seconds (`longestEffects`).

The numbers are tuned with practice fights of a party of three, so that each boss is won about as often as an avatar
(60 to 70%). They are not from retail.

### Masters

In half of the mini-boss arenas a master waits in place of a mini-boss (`xi.roguelite.masterChance`). Only masters whose
job can't be the support job of everyone yet are drawn, so none are left once all are won. A run has each at most once.

| Master | Job | How they fight |
| --- | --- | --- |
| Zeid | Dark Knight | Abyssal Drain heals him, and Blood Weapon once |
| Trion | Paladin | Sword skills, and moves that stun |
| Tenzen | Samurai | Three moves in a row with Meikyo Shisui, once |
| Prishe | Monk | Hundred Fists once, Banish, and cures below 40% HP |
| Gessho | Ninja | Ninjutsu and moves that stun |
| Volker | Warrior | Sword skills that hit harder after his war cry, and Mighty Strikes once |
| Kupipi | White Mage | Banish, Banishga, Slow and Paralyze, and cures below 40% HP |
| Shantotto | Black Mage | Can't be silenced, and Manafont once |
| Nanaa Mihgo | Thief | King Cobra Clamp stuns, and Perfect Dodge once |
| Semih Lafihna | Ranger | Shoots, and Eagle Eye Shot once |
| Rainemard | Red Mage | Weakens the party with spells, and Chainspell once |
| Lewenhart | Bard | Strengthens himself with songs, and Soul Voice once |
| Raubahn | Blue Mage | Blue magic of low levels, can't be silenced, and Azure Lore once |
| Qultada | Corsair | Shots of fire, ice and thunder, and Wild Card once, which fills his TP |
| Lilisette | Dancer | Dagger skills, and heals 15% of her HP once at 50%. The server lacks her own moves |
| Brutus | Beastmaster | With a hare, which gets half of its HP back when he uses Familiar |
| Shikaree Z | Dragoon | With a wyvern that breathes, and jumps every 45 seconds |
| Karaha-Baruha | Summoner | With Carbuncle, who uses Searing Light at his Astral Flow, and cures below 40% HP |
| Shamarhaan | Puppetmaster | With Valkeng, who weakens the party and attacks faster after Overdrive |
| Adelheid | Scholar | Spells of all elements, more often after Tabula Rasa, and cures below 40% HP |

Pets (`isPet`) don't have to be defeated. They leave with their master.

- A master gives up at 20% HP, stays in the camp, and gives the job to one member of the party as a support job. That can
  be the player, but nobody whose main job it is. It lasts until the end of the run, and replaces the support job from the launcher.
- The win is saved at once. From then on the launcher offers the job as a support job for anyone, see
  [roguelite_upgrades.md](roguelite_upgrades.md#party). A master who defeats the party can come again in a later run.
- `scripts/globals/roguelite_masters.lua` has everything but the fights.

## Bosses of the chapter

One of six waits in the last room, each in an arena of its own (`boss` in `xi.roguelite.areas`): the Shadow Lord in the
Throne Room, Genbu, Suzaku, Seiryu and Byakko on their islands in Ru'Aun Gardens, and Kirin in the Shrine of Ru'Avitau.
Those that a player hasn't met yet come first.

- Nobody gets farther than 63 yalms from a god (`radius`), so the portals can't be reached. Whoever does is put back.
- The spells of the gods are two tiers lower than on retail. They have their moves, except for breaths, which take a part of
  a boss's HP, and Seiryu's Wind Wall. Like the Shadow Lord they wait 15 seconds after each move.
- At around half of their HP, Genbu uses Invincible, Suzaku Chainspell, Seiryu Hundred Fists and Byakko Perfect Dodge.
- Kirin comes without the other gods, and without Astral Flow.
- In practice fights with six at level 30 and basic gear, all gods were won more often than the Shadow Lord. The numbers are not from retail.

## The Shadow Lord

He waits in the Throne Room. The numbers are not from retail, except where it says so.

- Below half of his HP he ignores either magic or weapons. He changes after losing 10% of his HP or after 30 seconds.
  On retail it is 1000 HP or five minutes, which a party without mages could not wait for.
- While he ignores magic he casts, and blinds whoever hits him.
- His spells are one tier lower than on retail, which has him at level 60, and he casts about half as often.
- After each special move he waits 15 seconds before the next one. A large party would give him the TP for far more.
- His HP is the same for every party size (`hpPerExtra`). Other bosses have 15% more for each member beyond three
  (`xi.roguelite.bossHPPerExtra`). Most of his attacks hit everyone, so a large party already pays for its size.
- Once he falls he comes back in a second form with 28% of the HP. As on retail it only uses Implosion, every 9 seconds,
  and takes 12 seconds to fall after its last HP.
- The first win of an account pays 50 merits more. It is saved as the upgrade `chapter_1`, so a reset of the progress in the
  launcher takes it back too.

## Bonus objectives

An open area has three side objectives. One is always a notorious monster, and the other two are drawn from another notorious
monster, a captive and an outpost. All pay the same job points, EXP and gil. None of this is from retail. The numbers are in
`xi.roguelite.sides` in `scripts/globals/roguelite_sides.lua`.

| Objective | What to do | Leaves |
| --- | --- | --- |
| Notorious monster | Defeat it | The key of a coffer |
| Coffer | Find the locked coffer that the key opens. It is an objective of its own, at least 60 yalms away, with half the job points, the gil, and no EXP | Two pieces of gear of different kinds, and a boon chest 30% of the time |
| Captive | Defeat the three guards, who fight together. The objective tells from the start who it is and which job they teach | The support job for one member |
| Outpost | Touch the banner. Four enemies attack at once, five if the party has five members or more | A gear chest, and a boon chest 15% of the time |

- A captive is one of the [masters](#masters), but not one whom the run has in an arena. Jobs that were won before can come
  too, because this one is only for the run. It isn't unlocked in the launcher, which takes a win in an arena.
- Guards and attackers are ordinary enemies of the area (`raiders` in `xi.roguelite.areas`): orcs, goblins or Sahagin.
- The attackers of an outpost do 90%, 75% and 55% of the damage of other enemies in the third, sixth and ninth room
  (`outpostDamage` in `xi.roguelite.rooms`). Practice fights with a simple player, each in full health and without upgrades:

| Room, size of the party | Notorious monster | Captive | Outpost |
| --- | --- | --- | --- |
| 3, party of 3 | 8 of 8 won | 8 of 8 | 8 of 9 |
| 6, party of 4 | 8 of 8 | 8 of 8 | 7 of 9 |
| 9, party of 6 | 6 of 6 | 6 of 7 | 6 of 7 |

- The arrow and the distances of the run window show a banner, a coffer or a captive's guards like any enemy.
- Keys and captives can wait until the player leaves the area. The crystal tells what is still there.

Each small room and boss arena has one bonus objective at random, never the same twice in a row. It pays a quarter of
the job points of the room and adds one option to its chest. Most can be finished until the player leaves. They are in `scripts/globals/roguelite_bonus.lua`.

| Objective | Done when |
| --- | --- |
| Nobody falls | Nobody was down until the room was cleared |
| Find the Hidden Coffer | The player is next to it. It is a chest with boons, which is the whole reward. Small rooms only |
| Perform a skillchain | The party made the one that is named. From the second room, if the player and a companion can make one. How to make it is never shown |
| Land a magic burst | Anyone bursts a nuke on a skillchain. From the fourth room, if the party can make a skillchain and someone knows a spell for it |
| Defeat the bounty | The enemy with a name fell. It is two levels above the others, with twice the HP, and doesn't attack first. Small rooms from the second on |
| Leave none standing | Every enemy fell, also the ones that weren't asked for. Small rooms only |
| Hit the boss with its weakness | The player hit the avatar three times with the element it is weak to, if they know a spell for it |
| Finish the boss with a weapon skill or a skillchain | The last hit was a weapon skill or the damage of a skillchain, on the last enemy if there are several. Not for Maat and the masters, who give up before that |

## Mijin Gakure

Mijin Gakure deals twice the ninja's maximum HP, at least half of it through any resistance, and still knocks the ninja
out. If it completes the main objective of the zone, everyone who fell gets up, as after
any completed zone. The numbers are guesses to be tested, not from retail.

## Upgrade chests

A chest offers three different upgrades, up to five with merits, and the player picks one. It counts for the
whole party until the run is over, and copies stack. `!run` lists what the party has. There is one chest for
each cleared room, a chance of one more for a coffer or an outpost of an open area, and one before the first room
with the early chest upgrade. Chests don't stay when the player leaves the room.

These need more than a modifier (`scripts/globals/roguelite_boons.lua`, numbers in `roguelite_chests.lua`). Further copies
of the legendary ones add less than the first:

| Boon | First copy | Each further copy |
|---|---|---|
| Haggler | Prices of the shops -10%. Sold gear pays the same | -10%, down to half |
| Second Wind | The first member to fall in each room gets up within a second with half HP, without weakness | One more member |
| Endless Chain | Every skillchain gives everyone 300 TP | 100 more |
| Mana Echo | A magic burst gives back half of the spell's MP, and its recast is 25% shorter | The same again, twice in all |
| Close Ranks | Damage taken -3% for each enemy that fights the party, 15% at most | 1% more, and 5% more at most |
| Bloodlust | Attack, Ranged Attack and Magic Attack +3% for each enemy defeated in the room, 15% at most | 1% more, and 5% more at most |
| Volley | A ranged attack has a 20% chance to fire twice. Only for a party with a RNG, COR or NIN | 10% more |
| Economizer | Spells cost no MP in the first 30 seconds of each fight, from the first enemy that fights back | 10 seconds more |

None of these are in the original game like this. The name Economizer is from Final Fantasy VI.

## Gear from before a run

When a run ends, however it ends, everything in the bag, the satchel, the sack, the case and the wardrobes is deleted, for the
player and the companions. Then everyone gets their starting gear again, with the merit upgrade for it (`xi.roguelite.startOver`).
If the player left during the results, it happens at the next login. Key items and the storage in the Mog House stay. The launcher
makes the player's character anew for every PLAY anyway, and everything in storage is gone then too.

Equipment that the player gets between two runs, or takes out of storage, can't be put on during the next run. The server refuses
it (`xi.roguelite.refuseGear`), and the run window doesn't list it. Gear of the same kind that the run gives is fine.

## Cities

Nobody prepares for a run in town, so the player finds these closed, with a message that tells to type `!run start`:

- Talking and trading to anybody in a city (the zones of the type `city`). This includes shops, the auction house, delivery,
  home points and doors.
- The Mog Houses. The way out of one stays open.
- The ways out of Jeuno, but not those between its four areas. Other places keep theirs, so nobody gets stuck there. A run
  still takes the player out of Jeuno.

This is only for the character that the launcher makes (`[Run]Character`), so other characters can use the towns as in the
original game. During a run nobody is refused, because some rooms are in cities, and the people who live there are hidden then.

## Purchased upgrades

They are read when the run starts. These work: party size, max HP, max MP, the seven attributes,
critical hit rate, enemy critical hit rate, spell interruption rate, EXP, gil, chest options, two-hour recast, starting
gear, the quested weapon skills, and the reraise and early chest for the next run.

- **Two-hour recast** takes 10 minutes off for each rank, from 60 down to 30.
- **Starting gear** has three ranks. The first gives the first weapon and shield as +1 (there is none for dark knights and
  samurai), the second an augment on the weapon, and the third one on each piece of clothing. Each augment is a plain
  stat that the job of the wearer has a use for. A piece that somebody owned before comes back after the run.
- **Quested weapon skills** are known to everyone during a run. The game still asks for their skill and job.

The others do nothing yet. Next-run upgrades that do nothing yet are kept.

## Job purchases

Jobs have no traits of their own during a run. They have what the launcher sold for their level bonuses, once their
level is reached, and the trait list of the game shows just those. This goes for the player and companions, and for
main and support jobs, where a support job needs its own purchase. Values add up.

`scripts/globals/roguelite_job_bonuses.lua` says what each name in `data/roguelite/jobs` does. A test fails when a name
there is missing. An entry can add modifiers and a trait, teach an ability, shorten a recast, give a value that the
game otherwise takes from merit points, or set a local variable that the script of an ability reads.

- **Wide Scan** only works once bought. Its range is 100 plus 50 for each purchase.
- **Skill ranks** count for the main job. They add points to the cap of the job, and every rank is worth at least one
  more than the last. S-, S and S+ don't exist in FFXI. They add up to 7, 14 and 24 points to an A+ skill at level 75.
- **Earlier abilities** are known from the bought level.
- **Tomahawk** needs no Throwing Tomahawk, and **Despoil** weakens enemies that carry nothing too.

No capture of the original game backs these:

- Decoy Shot sends 20% of the volatile and 5% of the cumulative enmity of a shot to a party member in front, plus what
  its upgrades add.
- Hover Shot lasts 3 minutes. Each stack gives 4 ranged accuracy, 4% damage and 2 less enmity, up to 25 stacks.

Companions use the abilities that suit them, apart from the two-hour ones. How is in
`scripts/globals/companion_tactics.lua`.

## Armor

Each armor set has its best levels. Its defense grows quickly there, and the full set gains only 1 for every 5 levels
after them. Each piece has the same share of the set as in FFXI. Sets that several kinds of jobs share go by the job of
the wearer. Gear that isn't in the list, which includes everything from level 72, keeps the defense it has. All of this
only counts during a run.

The sets and their numbers are in `scripts/globals/roguelite_armor.lua`. The launcher writes the lowest and highest
defense of each piece into the item descriptions of the game, from `launcher/item_text.txt`. After a change to the
numbers, run the tests of `roguelite.run`: they rewrite that file and fail once. Commit it with the change.

## Found gear

The gear chest of a cleared room holds a weapon, a piece of armor and an accessory. It appears once someone can wear the
first sets, at level 7, and not after the last room. An outpost of an open area leaves one with a single
piece: a weapon, armor or an accessory, a third each. Armor comes from the best set that each member can wear, and those
that the party doesn't have yet come first.

Each piece of armor rolls plain stats and special augments. Their numbers, and how many a set has, are in
`scripts/globals/roguelite_augments.lua`. A plain stat can appear twice on a piece, a special augment once.
Any piece can roll any plain stat (`plainStats`), such as Attack or INT, whoever wears it. This makes other gear worth
wearing in each run. Special augments, such as Double Attack, suit the wearer: jobs of a kind share a list (`augmentsOf`),
and `jobAugments` has one for each job that it doesn't fit. Companions don't count plain stats that they have no use for.

A piece belongs to the whole party until the run ends, and several members can wear it.

- **The player** gets a copy of each piece that their job can wear, and puts it on with the menu of the game or the run window. It waits
  while the bag is full, or while they have the same Rare piece. All copies are taken back when the run ends, or at the
  next login if the server stopped.
- **Companions** get a copy when they put it on, and give it back for another one. They have two earrings and two
  rings. Each looks at a new piece once, and puts it on when it is worth more to them (`getWorth`) than what they
  wear. What the player chooses for them later stays on. They can't change during a fight.

### Weapons and shields

The lists are in `scripts/globals/roguelite_weapons.lua`. They cover all jobs up to Scholar, by type of weapon.

- A chest picks the member with the oldest weapon first, as long as there is something newer for them. Three times in
  four it gives the type that they use, and otherwise another type of their job (`weaponTypesOfJob`).
- It gives the newest weapon of the type for their level. It can come again with other augments.
- Weapons roll plain stats and damage, and special augments by their type. The job can change that list (`jobWeaponAugments`).
- **Stand-outs** take the place of one in ten weapons. Each skill has four, at about level 20, 35, 50 and 65, and only
  the newest one for the level can appear, once in a run. They have one or two augments. The shops never have them.
- A companion only changes to another weapon of the same type by itself. The player can give them any type.
- A shield can take the place of the armor. A weapon for both hands takes it off until the next one for one hand.
- **Ammunition** never runs out. Whoever shoots always has the plain kind for their level and weapon. Companions put it on.
  The player gets it in the bag with a message, and puts it on themself. The same goes for jugs. Special kinds
  have to be found, one time in three in place of a weapon. Each is found once. Companions don't put on the kinds that
  put enemies to sleep by themselves.
- **Jugs** are worn like ammunition by a beastmaster, and decide the pet. Everyone starts with Carrot Broth. In place of a
  weapon a beastmaster finds another one as often as an archer finds special arrows. Once the pet of a jug stops growing
  below the level of its owner, the first jug that still keeps up is put on. An enemy of the same family as a pet leaves
  its jug 10% of the time (`xi.roguelite.jugChance`), if the party has a beastmaster who can use it. This is not from retail.
- A ninja always has the newest shuriken for their level, and a bard has every instrument in the list for theirs.

### What the player knows

`scripts/globals/roguelite_learning.lua` teaches the player what the level of the main and the support job allows, at the
start and at every level: spells, songs, ninjutsu, blue magic, avatars, Corsair rolls and automaton parts. New blue magic
is also set at once if there is room.
Ninja tools, cards, pet food and automaton oil are never needed (`CONSUME_JOB_ITEMS`). Jugs are needed, but never
used up.

### The automaton

`scripts/globals/roguelite_automaton.lua` has the parts of a puppetmaster's automaton, the chances and the texts. The
player sets it up in the menu of the game, under Equipment, Automaton. That menu only works while the automaton is away.

- Each run starts over, with the Harlequin frame and head, and with Strobe, Tension Spring and Auto-Repair Kit equipped.
- **Frames** come with their head and one attachment: Valoredge with Shock Absorber at level 5, Sharpshot with Scope at
  level 10, and Stormwaker with Loudspeaker at level 15. This is not from retail.
- **Deactivate** outside a fight makes Activate ready at once, also when the automaton is hurt. It comes back with the
  same share of its HP and MP. During a fight the rules of retail stay.
- An automaton that is out gains levels with its owner, and is healed by that.
- **Attachments** are ready as soon as they are found, and never go into the bag. They come from ordinary enemies (2%),
  side objectives (50%), a chest with three to choose from after each mini-boss, and the gear seller, who has one
  under Supplies after each zone (300 gil). Half of them suit the frame in use, the others can be anything.
  Nothing comes twice in a run. There are 62, the basic one of each kind without the Percolator.
- All this needs puppetmaster as the main or support job of the player. Companions keep the sets in
  `scripts/globals/companion_jobs.lua`.

### Accessories

They are ordinary pieces of the game for the neck, waist, back, ears and fingers, with their own stats and no augments.
The list is in `scripts/globals/roguelite_accessories.lua`.

- One can appear if it is of use to the main job of a member now, or within five levels. Pieces for a slot that is
  still empty on someone come first.
- Each is found once in a run. A quarter are the HQ version if there is one. After the normal version the HQ one can
  still appear, but not the other way round. In the list, an HQ version always comes with its normal version.
- Each ordinary enemy has a small chance to drop one (`enemyAccessoryChance`), straight into the gear of the party.
- `lastLevel` is the highest level in the party at which a piece is still found, so that weak ones don't come up late.
  Pieces that stay good leave it out. What was found before can still be worn.
- They have no augments to tell them from what somebody owned before, so a character variable remembers each that was
  given. Nobody gets a second one of what they own.

## Gil

Runs use the player's own gil. A run starts with 0 and leaves none, whatever the player had before. All numbers are in one table, `xi.roguelite.gil` in
`scripts/globals/roguelite_shop.lua`.

- Cleared rooms, bonus objectives and every enemy pay. The merit upgrade `gil` adds 3% for each rank, and `extra_gil`
  starts the run with 1,000. The last room pays nothing, because there is no shop after it.
- Gilfinder raises the gil from enemies, and Mug takes a little from each enemy once.
- The chat tells what every enemy and objective pays.
- Each boon chest offers gil in place of a boon, with the bonus already in the number, except after the last room.
- **The gear seller** has new stock after every room: weapons, armor, accessories, and under "Supplies" a Potion, an Ether,
  and new ammunition or a jug for each member who can use one.
  The seller buys found gear back for a tenth of its price, from everyone who has it.
- **The gear smith** rolls all augments of a weapon or a piece of armor again, for twice as much each time for the same piece. An
  accessory can become its HQ version. Everyone who wears the piece gets the new one. A weapon can be traded for a
  random one of a type that someone in the party uses.
- With the run window, both open a shop window of their own, because the menus of the game can't show the pieces
  (`xi.roguelite.showShop`). `xi.roguelite.shopLists` has what both offer, for the window and for the menus.
- Ordinary enemies drop food at times, for the player only. Food and potions that are left are taken back after the run.

## The run window

The launcher loads an Ashita add-on with the game, which shows the zone, its objectives, chests and boons.
Boons are the upgrades from chests. The window calls rooms zones, small areas missions, open areas adventures,
mini-bosses bosses, and the last one of a chapter its chapter boss. Its buttons send the commands above, `!run pick` and `!run open` for chests, `!run wear` for the
gear of companions, `!run track` for the map and `!run finish` after the results. It works beside the menus of the crystal and the chest. It can be made small with its button
or `/rlxi`, but not closed or moved off the screen.

Each chest has a window of its own for its boons. It opens by itself, and again when the player touches the chest
(`xi.roguelite.showChest`). Several can be open at once, and each can be made small to choose later. Chests that are left behind are lost, and the window warns about them before it leaves the zone. "Permanent
boons" are the merit upgrades from the launcher.

"Party Equipment" opens a window with what the player and each companion wear, laid out like the equipment menu of the game and with
its icons. A click on a slot lists what was found for it and fits, and a click on a piece puts it on. For the
player it lists what is in the bag and fits, and sends what the equipment menu of the game sends, so both always show
the same. Below is what was bought for the job in the launcher and is active at the
current level (`xi.roguelite.describeJobBonuses`). "Found armor" in the run window only has the pieces from this zone.

"Show" beside an objective puts an arrow above its nearest enemy, or at the edge of the screen when the enemy isn't on
it. The server also sends the marker of the wide scan, for the map and the compass of the game. Only one objective is
shown at a time. Where the screen position of the enemy isn't known, the arrow is at the top, and up is where the player
looks. `/rlxi arrow` tells how the arrow is drawn. At the end, the results take the place of the window until the player clicks "Finish".

For testing, `/rlxi nextboss` lists all mini-bosses and masters. The one that is clicked waits in the next room with a
mini-boss, once. It can be chosen before a run too. `!run nextboss` does the same in the chat.

All commands of the add-on begin with `/rlxi`, and `/roguelite` works too.

Boons are shown as the icons that the game has for effects (`icon` in `xi.roguelite.chestUpgrades`), with the name and the
effect behind the mouse. `/rlxi size 75` sets how big all windows are, from 50 to 150 percent. It is kept.

"Party Orders" opens a window with a line for the orders of each companion (`!order`, see [companions](companions.md)):
role, weapon skill, and whether they open or close skillchains for someone in the party. "Auto (Tank)" is the role that
auto gives them now. A click on the icon of the two-hour ability uses it. The server says when it is ready again, and the
window counts down. The button in its corner makes the window small, with only the names and two-hour abilities. Its
size and place are kept.

The window for gear has buttons that give the food of the player to a companion (`!run feed`).

The game refuses abilities below their usual level, even if the server allows them. In a run the add-on sends Quick Draw
below level 40 and the moves of Ready below level 25 to the server itself (`abilities.lua`). That only works for commands
and macros such as `/ja "Fire Shot" <t>`, and the menu of the game stays gray.

Ctrl and F12, or `/rlxi note`, opens a window for a note. It goes to the LOG page of the launcher with the time of the
key press, through `log.txt` in the folder of the add-on. The add-on also writes a line there when the game stands still
for more than 150 ms, with how long the add-on itself worked and which message came last (`freezes.lua`). The times are
those of the computer, so they can be compared with the logs of the server.

Big words appear above the player at the start of a run, for each objective, for a boss, and once the last zone is
completed (`xi.roguelite.showBanner`). They use a slanted M PLUS 1p, with its lines closer
together.

`skin.lua` draws all windows in the manner of the game: dark blue panels with fine lines, light edges at the top and the
bottom with the title on them, letters with a dark edge, and round buttons that turn orange under the mouse. The arrow
above an enemy has the shape of the arrow of the game for a target, in red. Nothing is taken from the files of the game:
`launcher/fonts/make_addon_skin.py` makes `skin.png` and the fonts, from Arimo and Zilla Slab. All fonts are under the SIL
Open Font License.

The server sends the state in packets with the unused id `0x1F0`, once a second at most and only when something changed.
It goes out in parts (`describeRun`), and only those that changed, followed by a list of all parts with their versions.
The server can only answer the client with about 1300 bytes at a time, so a big message holds up everything else, such as
the answer to a change of equipment. The window changes once the list is there, and asks for everything with `!run ui 1`
if a part of it was lost. After a zone it asks with `!run ui 2`, and only gets what is new.
How far away the objectives are is a small message of its own, twice a second (`xi.roguelite.updateDistances`).
What changes with every kill and fight is another one, so that the big message doesn't come each time: the gil, what was
earned, how many enemies are left, and who can change their equipment (`sendLive`).
The time for the speed bonus is in it too (`clock`), every 30 seconds. The window counts on by itself, and never back.
The names of enemies with more than 15 letters go in another one, because the packets of the game have no room for
them. The add-on writes them into the game, which keeps up to 23 (`launcher/addons/roguelite/names.lua`).
It only does so after the add-on said `!run ui 1` in this zone, so a game without it never gets one. The add-on
keeps the packets from the game. When you change what is sent, change `scripts/globals/roguelite_ui.lua` and
`launcher/addons/roguelite/protocol.lua` together.

## Files

| File | Holds |
| --- | --- |
| `scripts/globals/roguelite_rooms.lua` | Rooms, places, enemies, rewards. Tuning happens here |
| `scripts/globals/roguelite_bosses.lua` | Mini-bosses and masters, and how each of them fights |
| `scripts/globals/roguelite_masters.lua` | Which masters can appear, and the support jobs they give |
| `scripts/globals/roguelite_chests.lua` | What upgrade chests offer, and their odds |
| `scripts/globals/roguelite_gear.lua` | Starting gear, and who wears what of the found gear |
| `scripts/globals/roguelite_shop.lua` | Gil, prices and the shopkeepers |
| `scripts/globals/roguelite_weapons.lua` | Weapons, shields and ammunition, and how they are found |
| `scripts/globals/roguelite_accessories.lua` | Accessories, and how they are found |
| `scripts/globals/roguelite_augments.lua` | Random augments, their numbers and odds |
| `scripts/globals/roguelite_armor.lua` | Armor sets and their defense |
| `scripts/globals/roguelite.lua` | The run |
| `scripts/globals/roguelite_bonus.lua` | Bonus objectives |
| `scripts/globals/roguelite_sides.lua` | Side objectives of open areas: captives, outposts and coffers |
| `scripts/globals/roguelite_ui.lua` | What the run window is told |
| `scripts/commands/run.lua` | The command |
| `launcher/addons/roguelite/` | The run window |
| `scripts/tests/systems/roguelite/` | Tests |

Enemies are made for the run and disappear with it. The zone's own enemies are removed while the player
is in a room, and come back later.
