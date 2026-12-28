# Companions as real characters (prototype)

Today a companion is a trust with player combat rules. This branch tries the other way, which XI: Forever
Offline (GPL v3) uses for its squad: a companion is an ordinary character with its own account row, logged
in by the server without a game client.

`player:callCompanionCharacter(name, race, face, job, level)` logs one in. Only the six starting jobs work.

## What works, with tests

`scripts/tests/systems/companions/character.lua` covers:

- joins the party as a member, with the player as leader
- follows on foot, attacks what the player attacks, uses weapon skills
- keeps fighting when the player falls, stays down when it falls, takes a raise
- follows through zone changes, also five at once, and into Nashmau, which does not allow trusts
- enters a battlefield as a participant with the level cap, and leaves with the player
- wears gear from its own inventory and keeps it through a zone change

Not tried: a real game client, a Windows build, a real battle with five companions, spells, and logging out
in a normal game session.

## What a full switch takes

| Part | Work |
| --- | --- |
| Sessions, zoning, party | In the prototype. Left: saving under load, home points, events that ask a question |
| Fighting | The largest part. The gambit engine and the trust controller only know trusts. Both need a layer that also works for characters. XI: Forever Offline did this, its character controller has about 1,400 lines |
| Raising, healing, fighting on | The rules exist. They move over with the gambits |
| Creating, levels, jobs, commands | The commands and their checks stay. The code behind them and the saved data change |
| Job upgrades | Little extra. A character runs the same code as the player |
| Tests | The scenarios stay, their setup changes |

## Gear

- **Changing a member's equipment.** The server's own equip code works on a companion as it is. Neither
  approach gives the game client a window for it, so a screen has to be made either way.
- **Shared finds.** One run gear list, with the augments per entry. Each member that wears an entry gets its
  own copy, which is how several can wear the same one. With trusts the same list needs its own handling of
  slots, augments, latents and set bonuses, because trusts have none of that.
- **Companions choosing by themselves.** A find is rated once against what the companion wears, and worn if
  it is better. What the player puts on afterwards stays until a later find rates higher. That needs a
  rating per job and item, plus a note on each slot of the last choice. It costs the same in both approaches.
- **Defense by archetype and level** also costs the same in both.

## What changes for the worse

- EXP is split between everyone in the party, as in a retail party. Trusts don't take a share.
- Loot goes to a random member if nobody lots, so it can end up with a companion. The shared list fixes this.
- Battlefields count companions towards their player limit. Fights for three players allow two companions.
- Companions use up ammo unless the rule that ammo is never consumed covers all characters.
- Five more characters are saved and updated, so the server does more work. Not measured.
- The server treats companions as players everywhere, so scripts that count or reward players need a check.

## What gets better

- Traits, merits, latent effects and set bonuses work as for the player. Pets and blue magic become possible.
- Zones that don't allow trusts need no exception.
- Companions stay when the player falls or enters a battlefield, without special rules.
