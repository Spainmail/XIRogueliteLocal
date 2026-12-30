-----------------------------------
-- Upgrade chests of roguelite runs
-- Each chest offers some of these, and the choice counts for the whole party until the run is over.
-- See docs/roguelite_runs.md
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

---@enum xi.roguelite.rarity
xi.roguelite.rarity =
{
    COMMON    = 1,
    RARE      = 2,
    LEGENDARY = 3,
}

local rarity   = xi.roguelite.rarity
local roomType = xi.roguelite.roomType

xi.roguelite.chestOptions    = 3 -- Without upgrades
xi.roguelite.maxChestOptions = 6

-- Chance of each option in percent, the rest is common
xi.roguelite.chestOdds =
{
    [roomType.SMALL]     = { rare = 10, legendary = 0 },
    [roomType.OPEN]      = { rare = 15, legendary = 1 },
    [roomType.MINI_BOSS] = { rare = 37, legendary = 8 },
    [roomType.BOSS]      = { rare = 37, legendary = 8 },
}

-- For side objectives of an open area
xi.roguelite.sideChestOdds = { rare = 24, legendary = 4 }

-- mods are for each copy. most is how many copies have an effect, and needsMP hides it from a party without MP.
-- The names are shown in a menu of the game, which has little space. text goes to the chat log.
xi.roguelite.chestUpgrades =
{
    { id = 'vigor',          name = 'Vigor',          rarity = rarity.COMMON,    text = 'Max HP +5%',                      mods = { [xi.mod.HPP] = 5 }                               },
    { id = 'clarity',        name = 'Clarity',        rarity = rarity.COMMON,    text = 'Max MP +5%',                      mods = { [xi.mod.MPP] = 5 },                needsMP = true },
    { id = 'might',          name = 'Might',          rarity = rarity.COMMON,    text = 'Attack and Ranged Attack +4%',    mods = { [xi.mod.ATTP] = 4, [xi.mod.RATTP] = 4 }          },
    { id = 'guard',          name = 'Guard',          rarity = rarity.COMMON,    text = 'Defense +5%',                     mods = { [xi.mod.DEFP] = 5 }                              },
    { id = 'precision',      name = 'Precision',      rarity = rarity.COMMON,    text = 'Accuracy and Ranged Accuracy +5', mods = { [xi.mod.ACC] = 5, [xi.mod.RACC] = 5 }            },
    { id = 'arcana',         name = 'Arcana',         rarity = rarity.COMMON,    text = 'Magic Attack +4',                 mods = { [xi.mod.MATT] = 4 },               needsMP = true },
    { id = 'insight',        name = 'Insight',        rarity = rarity.COMMON,    text = 'Magic Accuracy +5',               mods = { [xi.mod.MACC] = 5 },               needsMP = true },
    { id = 'footwork',       name = 'Footwork',       rarity = rarity.COMMON,    text = 'Evasion +5',                      mods = { [xi.mod.EVA] = 5 }                               },
    { id = 'momentum',       name = 'Momentum',       rarity = rarity.COMMON,    text = 'Store TP +4',                     mods = { [xi.mod.STORETP] = 4 }                           },
    { id = 'mending',        name = 'Mending',        rarity = rarity.COMMON,    text = 'Cure potency +4%',                mods = { [xi.mod.CURE_POTENCY] = 4 },       needsMP = true, most = 12 },
    { id = 'focus',          name = 'Focus',          rarity = rarity.COMMON,    text = 'Fast Cast +3%',                   mods = { [xi.mod.FASTCAST] = 3 },           needsMP = true, most = 16 },

    { id = 'quickening',     name = 'Quickening',     rarity = rarity.RARE,      text = 'Haste +4%',                       mods = { [xi.mod.HASTE_GEAR] = 400 },       most = 6  },
    { id = 'twin_strikes',   name = 'Twin Strikes',   rarity = rarity.RARE,      text = 'Double Attack +4%',               mods = { [xi.mod.DOUBLE_ATTACK] = 4 }                     },
    { id = 'keen_eye',       name = 'Keen Eye',       rarity = rarity.RARE,      text = 'Critical hit rate +4%',           mods = { [xi.mod.CRITHITRATE] = 4 }                       },
    { id = 'renewal',        name = 'Renewal',        rarity = rarity.RARE,      text = 'Restores 1% of max HP every 15 seconds'                                             },
    { id = 'wellspring',     name = 'Wellspring',     rarity = rarity.RARE,      text = 'Refresh +1',                      mods = { [xi.mod.REFRESH] = 1 },            needsMP = true },
    { id = 'chain_reaction', name = 'Chain Reaction', rarity = rarity.RARE,      text = 'Skillchain damage +10%',          mods = { [xi.mod.SKILLCHAINBONUS] = 10 }                  },
    { id = 'spellburst',     name = 'Spellburst',     rarity = rarity.RARE,      text = 'Magic burst damage +10%',         mods = { [xi.mod.MAGIC_BURST_BONUS_UNCAPPED] = 10 }, needsMP = true },
    { id = 'bulwark',        name = 'Bulwark',        rarity = rarity.RARE,      text = 'Damage taken -3%',                mods = { [xi.mod.DMG] = -300 },             most = 10 },

    { id = 'encore',         name = 'Encore',         rarity = rarity.LEGENDARY, text = 'Reset all ability timers immediately'                                                },
    { id = 'flying_start',   name = 'Flying Start',   rarity = rarity.LEGENDARY, text = 'Everyone enters each zone with 1,000 TP',                                 most = 3  },
    { id = 'treasure_sense', name = 'Treasure Sense', rarity = rarity.LEGENDARY, text = 'Every later chest shows one more option',                                 most = 3  },
}
