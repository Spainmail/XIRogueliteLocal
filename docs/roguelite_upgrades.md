# Upgrades and currencies

Merits and job points here borrow only FFXI's names. They have nothing to do with FFXI's own merit and
job point systems, or with the tables of those systems.

The launcher shows and sells the upgrades on its UPGRADES page. Runs pay the currency and read some of the
merit upgrades and everything bought for jobs, see [roguelite_runs.md](roguelite_runs.md).

## Data

Prices and lists are JSON in `data/roguelite`, so tuning them needs no code. The server package brings
them, and the launcher reads them from the installed server.

`rules.json` holds the prices, the highest level for support job versions, and the merit upgrades in
groups. The number of `prices` is the number of ranks. Everything can be bought to its last rank.
`effect`, `perRank`, `unit` and `start` (the value without any rank) make the description. A
group with `nextRun` holds buffs for one run. The server has to delete their rows from
`roguelite_upgrades` when a run starts, and then the launcher sells them again.

`jobs/<job>.json` holds one job. `bonuses` needs one entry for each level from 1 to 75, in order:

| Field | Meaning |
| --- | --- |
| `level` | The level that activates it. Purchases are saved by job and level |
| `effects` | Numbers that add up: `name`, `value` and an optional `unit` |
| `ability` | A new ability |
| `trait` | Something without a number |
| `rank` | The trait this is one more rank of, such as Wide Scan |
| `needs` | The level of the entry that must be bought first |
| `support` | `false` if it does nothing on a support job, so it isn't sold for one |

`skills` lists the skills the job can improve, with the starting rank and up to three `steps`, bought
in order. `abilities` lists what the job learns for free, with `steps` to learn it sooner. A job has no
traits for free during a run, only the ones in `bonuses`. `about` explains a bonus whose text starts with that name.

The skill, ability and merit prices are drafts and will change.

## Tables

Everything belongs to an account, so all characters and companions share it. Updates keep these tables.

| Table | Holds |
| --- | --- |
| `roguelite_merits` | `accid`, `merits` |
| `roguelite_jobs` | `accid`, `job`, `points`, `unlocked` |
| `roguelite_bonuses` | One row per purchase: `accid`, `job`, `level`, `support` (1 for the support job version) |
| `roguelite_skills` | `accid`, `job`, `skill` (its name in the job file), `steps` bought |
| `roguelite_abilities` | `accid`, `job`, `ability` (its name in the job file), `support`, `steps` bought |
| `roguelite_upgrades` | `accid`, `upgrade` (the id in `rules.json`), `rank` |
| `roguelite_party` | One row per companion: `accid`, `name`, `race`, `face`, `job`, `subjob` (0 is none), `position` (0 waits for a place), `charid` (0 until the server has made the character) |

- The launcher's **Reset progress** empties every `roguelite_*` table with an `accid` column for the account, except
  `roguelite_party`. A new table for lasting progress only needs that name and column.
- A missing row means nothing owned. Jobs with `"starter": true` are unlocked without a row.
- A bonus or ability bought for the support job has two rows, one with `support` 0 and one with 1.

## Party

The launcher's PLAY page writes `roguelite_party`, only while the world is stopped. The party holds the
player and 2 companions, and 1 more for each rank of `party_size`. The server makes the missing characters
and calls everyone with a `position` when the player logs in. Rows stay, so the launcher can show and change
them. A companion with a new name or race gets a new character, so the launcher deletes the old one.

The player's own character is not in this table. The launcher makes it anew before every start of the game, with the
same `charid`, because the client keeps macros in a folder named after it. The character variable `[Run]Character`
marks it, and the account's other characters are never touched. Nothing that should last may be kept on it.

The launcher only gives support jobs to the player with the upgrade `support_job`, and to companions with
`companion_support_jobs`. Jobs won from a master in a run (see [roguelite_runs.md](roguelite_runs.md#masters)) can be the
support job of anyone without either of them. The server saves each as the upgrade `support_job_<job id>`. They don't
unlock the job as a main job.

## Paying rewards

The launcher can sell something at the same moment, so always add to the stored amount. Never write
back a total that was read earlier:

```sql
INSERT INTO roguelite_jobs (accid, job, points) VALUES (?, ?, ?)
    ON DUPLICATE KEY UPDATE points = points + VALUES(points);

INSERT INTO roguelite_merits (accid, merits) VALUES (?, ?)
    ON DUPLICATE KEY UPDATE merits = merits + VALUES(merits);
```

The launcher also sells while the world runs, so the server should read purchases when a run starts and
keep them for that run.

## Trying it

OPTIONS has buttons to add test points and to reset all upgrades. They go away once runs pay rewards.
`RogueliteLauncher.exe --cli` lists the same actions as commands.
