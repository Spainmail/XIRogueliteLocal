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

-- Their ranged attacks matter
xi.roguelite.shooterJobs = { xi.job.RNG, xi.job.COR, xi.job.NIN }

-- What some boons give for a number of copies
local boonValues =
{
    -- Percent off the prices
    haggler = function(copies)
        return math.min(10 * copies, 50)
    end,

    -- TP for everyone
    endless_chain = function(copies)
        return 300 + 100 * (copies - 1)
    end,

    -- Percent of the MP, and off the recast
    mana_echo = function(copies)
        return math.min(50 * copies, 100), math.min(25 * copies, 50)
    end,

    -- Percent less damage taken for each enemy, and at most
    close_ranks = function(copies)
        return 3 + copies - 1, 15 + 5 * (copies - 1)
    end,

    -- Percent more attack for each defeated enemy, and at most
    bloodlust = function(copies)
        return 3 + copies - 1, 15 + 5 * (copies - 1)
    end,

    -- Percent
    volley = function(copies)
        return 20 + 10 * (copies - 1)
    end,

    -- Seconds
    economizer = function(copies)
        return 30 + 10 * (copies - 1)
    end,
}

---@param id string
---@param copies integer
---@return integer value
---@return integer? second
xi.roguelite.getBoonValue = function(id, copies)
    return boonValues[id](copies)
end

local getBoonValue = xi.roguelite.getBoonValue

-- mods are for each copy. most is how many copies have an effect, and needsMP hides it from a party without MP.
-- needsShooter does the same without someone of xi.roguelite.shooterJobs. Those whose further copies add less than the first one have getText.
-- The names are shown in a menu of the game, which has little space. text goes to the chat log.
xi.roguelite.chestUpgrades =
{
    { id = 'vigor',          name = 'Vigor',          icon = xi.effect.MAX_HP_BOOST,    rarity = rarity.COMMON,    text = 'Max HP +5%',                      mods = { [xi.mod.HPP] = 5 }                               },
    { id = 'clarity',        name = 'Clarity',        icon = xi.effect.MAX_MP_BOOST,    rarity = rarity.COMMON,    text = 'Max MP +5%',                      mods = { [xi.mod.MPP] = 5 },                needsMP = true },
    { id = 'might',          name = 'Might',          icon = xi.effect.ATTACK_BOOST,    rarity = rarity.COMMON,    text = 'Attack and Ranged Attack +4%',    mods = { [xi.mod.ATTP] = 4, [xi.mod.RATTP] = 4 }          },
    { id = 'guard',          name = 'Guard',          icon = xi.effect.DEFENSE_BOOST,   rarity = rarity.COMMON,    text = 'Defense +5%',                     mods = { [xi.mod.DEFP] = 5 }                              },
    { id = 'precision',      name = 'Precision',      icon = xi.effect.ACCURACY_BOOST,  rarity = rarity.COMMON,    text = 'Accuracy and Ranged Accuracy +5', mods = { [xi.mod.ACC] = 5, [xi.mod.RACC] = 5 }            },
    { id = 'arcana',         name = 'Arcana',         icon = xi.effect.MAGIC_ATK_BOOST, rarity = rarity.COMMON,    text = 'Magic Attack +4',                 mods = { [xi.mod.MATT] = 4 },               needsMP = true },
    { id = 'insight',        name = 'Insight',        icon = xi.effect.ELEMENTAL_SEAL,  rarity = rarity.COMMON,    text = 'Magic Accuracy +5',               mods = { [xi.mod.MACC] = 5 },               needsMP = true },
    { id = 'footwork',       name = 'Footwork',       icon = xi.effect.EVASION_BOOST,   rarity = rarity.COMMON,    text = 'Evasion +5',                      mods = { [xi.mod.EVA] = 5 }                               },
    { id = 'momentum',       name = 'Momentum',       icon = xi.effect.SAMURAI_ROLL,    rarity = rarity.COMMON,    text = 'Store TP +4',                     mods = { [xi.mod.STORETP] = 4 }                           },
    { id = 'mending',        name = 'Mending',        icon = xi.effect.DIVINE_SEAL,     rarity = rarity.COMMON,    text = 'Cure potency +4%',                mods = { [xi.mod.CURE_POTENCY] = 4 },       needsMP = true, most = 12 },
    { id = 'focus',          name = 'Focus',          icon = xi.effect.CHAINSPELL,      rarity = rarity.COMMON,    text = 'Fast Cast +3%',                   mods = { [xi.mod.FASTCAST] = 3 },           needsMP = true, most = 16 },

    { id = 'quickening',     name = 'Quickening',     icon = xi.effect.HASTE,           rarity = rarity.RARE,      text = 'Haste +4%',                       mods = { [xi.mod.HASTE_GEAR] = 400 },       most = 6  },
    { id = 'twin_strikes',   name = 'Twin Strikes',   icon = xi.effect.FIGHTERS_ROLL,   rarity = rarity.RARE,      text = 'Double Attack +4%',               mods = { [xi.mod.DOUBLE_ATTACK] = 4 }                     },
    { id = 'keen_eye',       name = 'Keen Eye',       icon = xi.effect.ROGUES_ROLL,     rarity = rarity.RARE,      text = 'Critical hit rate +4%',           mods = { [xi.mod.CRITHITRATE] = 4 }                       },
    { id = 'renewal',        name = 'Renewal',        icon = xi.effect.REGEN,           rarity = rarity.RARE,      text = 'Restores 1% of max HP every 15 seconds'                                             },
    { id = 'wellspring',     name = 'Wellspring',     icon = xi.effect.REFRESH,         rarity = rarity.RARE,      text = 'Refresh +1',                      mods = { [xi.mod.REFRESH] = 1 },            needsMP = true },
    { id = 'chain_reaction', name = 'Chain Reaction', icon = xi.effect.SEKKANOKI,       rarity = rarity.RARE,      text = 'Skillchain damage +10%',          mods = { [xi.mod.SKILLCHAINBONUS] = 10 }                  },
    { id = 'spellburst',     name = 'Spellburst',     icon = xi.effect.MANAFONT,        rarity = rarity.RARE,      text = 'Magic burst damage +10%',         mods = { [xi.mod.MAGIC_BURST_BONUS_UNCAPPED] = 10 }, needsMP = true },
    { id = 'bulwark',        name = 'Bulwark',        icon = xi.effect.PHALANX,         rarity = rarity.RARE,      text = 'Damage taken -3%',                mods = { [xi.mod.DMG] = -300 },             most = 10 },
    { id = 'haggler',        name = 'Haggler',        icon = xi.effect.MISERS_ROLL,     rarity = rarity.RARE,      text = 'Shop prices -10%',                                                        most = 5  },

    { id = 'encore',         name = 'Encore',         icon = xi.effect.TROUBADOUR,      rarity = rarity.LEGENDARY, text = 'Reset all ability timers immediately'                                                },
    { id = 'flying_start',   name = 'Flying Start',   icon = xi.effect.MEIKYO_SHISUI,   rarity = rarity.LEGENDARY, text = 'Everyone enters each zone with 1,000 TP',                                 most = 3  },
    { id = 'treasure_sense', name = 'Treasure Sense', icon = xi.effect.CORSAIRS_ROLL,   rarity = rarity.LEGENDARY, text = 'Every later chest shows one more option',                                 most = 3  },

    {
        id      = 'second_wind',
        name    = 'Second Wind',
        icon    = xi.effect.RERAISE,
        rarity  = rarity.LEGENDARY,
        most    = 6,
        getText = function(copies)
            return string.format('In each zone, the first %s up at once with half HP', copies == 1 and 'member to fall gets' or string.format('%d members to fall get', copies))
        end,
    },

    {
        id      = 'endless_chain',
        name    = 'Endless Chain',
        icon    = xi.effect.CHAIN_AFFINITY,
        rarity  = rarity.LEGENDARY,
        getText = function(copies)
            return string.format('Every skillchain gives everyone %d TP', getBoonValue('endless_chain', copies))
        end,
    },

    {
        id      = 'mana_echo',
        name    = 'Mana Echo',
        icon    = xi.effect.MANAWELL,
        rarity  = rarity.LEGENDARY,
        needsMP = true,
        most    = 2,
        getText = function(copies)
            return string.format('A magic burst gives back %d%% of its MP, and its recast is %d%% shorter', getBoonValue('mana_echo', copies))
        end,
    },

    {
        id      = 'close_ranks',
        name    = 'Close Ranks',
        icon    = xi.effect.SENTINEL,
        rarity  = rarity.LEGENDARY,
        most    = 8, -- The game allows no more than 50%
        getText = function(copies)
            return string.format('Damage taken -%d%% for each enemy that fights you, up to %d%%', getBoonValue('close_ranks', copies))
        end,
    },

    {
        id      = 'bloodlust',
        name    = 'Bloodlust',
        icon    = xi.effect.BERSERK,
        rarity  = rarity.LEGENDARY,
        getText = function(copies)
            return string.format('Attack and Magic Attack +%d%% for each enemy defeated in this zone, up to %d%%', getBoonValue('bloodlust', copies))
        end,
    },

    {
        id           = 'volley',
        name         = 'Volley',
        icon         = xi.effect.DOUBLE_SHOT,
        rarity       = rarity.LEGENDARY,
        needsShooter = true,
        most         = 9,
        getText      = function(copies)
            return string.format('Ranged attacks have a %d%% chance to fire twice', getBoonValue('volley', copies))
        end,
    },

    {
        id      = 'economizer',
        name    = 'Economizer',
        icon    = xi.effect.MANAFONT,
        rarity  = rarity.LEGENDARY,
        needsMP = true,
        getText = function(copies)
            return string.format('Spells cost no MP in the first %d seconds of each fight', getBoonValue('economizer', copies))
        end,
    },
}

-- What the party would have after taking it
---@param run table
---@param upgrade table From xi.roguelite.chestUpgrades
---@return string
xi.roguelite.describeUpgrade = function(run, upgrade)
    return upgrade.getText and upgrade.getText((run.copies[upgrade.id] or 0) + 1) or upgrade.text
end
