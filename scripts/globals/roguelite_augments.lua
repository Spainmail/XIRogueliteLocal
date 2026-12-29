-----------------------------------
-- Random augments of armor that is found in roguelite runs
-- Tuning happens here. The numbers belong to a single augment, and a basic one can be twice on the same piece.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_armor')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

local archetype = xi.roguelite.archetype

-- By the first level of a set. special has the chance of each special augment in percent, and the others are basic ones.
-- The values below have one column for each number of tier.
xi.roguelite.augmentRolls =
{
    { from = 7,  tier = 1, amount = 1, special = {}          },
    { from = 15, tier = 2, amount = 2, special = { 25 }      },
    { from = 35, tier = 3, amount = 2, special = { 50 }      },
    { from = 45, tier = 3, amount = 3, special = { 100 }     },
    { from = 55, tier = 4, amount = 3, special = { 100 }     },
    { from = 68, tier = 5, amount = 4, special = { 100, 50 } },
}

xi.roguelite.hasteChance = 10 -- Of each special augment on a piece that can have it, in percent

local attributes   = { { 1, 1 }, { 1, 2 }, { 2, 3 },  { 3, 4 },  { 4, 6 }  }
local accuracies   = { { 1, 2 }, { 2, 4 }, { 3, 6 },  { 4, 8 },  { 6, 10 } }
local attacks      = { { 1, 3 }, { 2, 5 }, { 4, 8 },  { 6, 10 }, { 8, 14 } }
local small        = { nil,      { 1, 1 }, { 1, 2 },  { 2, 2 },  { 2, 3 }  }
local medium       = { nil,      { 1, 2 }, { 2, 3 },  { 3, 4 },  { 3, 5 }  }
local large        = { nil,      { 1, 2 }, { 2, 4 },  { 3, 5 },  { 4, 6 }  }
local largest      = { nil,      { 2, 4 }, { 3, 6 },  { 5, 8 },  { 6, 10 } }
local rangedJobs   = { [xi.job.RNG] = true, [xi.job.COR] = true }
local handJobs     = { [xi.job.MNK] = true, [xi.job.PUP] = true }

-- id is the one in sql/augments.sql. next is for values above 32, which start over there.
-- worth is what a companion thinks of one point, where a point of defense is 1.
-- jobs, slots and needsMP limit who can roll it, and where.
xi.roguelite.augments =
{
    STR                 = { id = 512, text = 'STR+%d',                        worth = 3,   values = attributes                                                },
    DEX                 = { id = 513, text = 'DEX+%d',                        worth = 3,   values = attributes                                                },
    VIT                 = { id = 514, text = 'VIT+%d',                        worth = 3,   values = attributes                                                },
    AGI                 = { id = 515, text = 'AGI+%d',                        worth = 2,   values = attributes                                                },
    INT                 = { id = 516, text = 'INT+%d',                        worth = 3,   values = attributes                                                },
    MND                 = { id = 517, text = 'MND+%d',                        worth = 3,   values = attributes                                                },
    ACCURACY            = { id = 23,  text = 'Accuracy+%d',                   worth = 1.5, values = accuracies                                                },
    RANGED_ACCURACY     = { id = 27,  text = 'Ranged Accuracy+%d',            worth = 1.5, values = accuracies, jobs = rangedJobs                             },
    EVASION             = { id = 31,  text = 'Evasion+%d',                    worth = 1,   values = accuracies                                                },
    MAGIC_EVASION       = { id = 37,  text = 'Magic Evasion+%d',              worth = 1,   values = accuracies                                                },
    ATTACK              = { id = 25,  text = 'Attack+%d',                     worth = 1,   values = attacks                                                   },
    RANGED_ATTACK       = { id = 29,  text = 'Ranged Attack+%d',              worth = 1,   values = attacks, jobs = rangedJobs                                },
    MAGIC_ACCURACY      = { id = 35,  text = 'Magic Accuracy+%d',             worth = 2,   values = { { 1, 2 }, { 1, 3 }, { 2, 4 }, { 3, 6 }, { 4, 8 } }      },
    MAGIC_ATTACK        = { id = 133, text = 'Magic Attack+%d',               worth = 3,   values = { { 1, 1 }, { 1, 2 }, { 2, 4 }, { 3, 5 }, { 4, 7 } }      },

    HP =
    {
        id       = 1,
        next     = 2,
        text     = 'HP+%d',
        worth    = 0.4,
        valuesOf =
        {
            [archetype.HEAVY  ] = { { 4, 8 }, { 8, 16 }, { 14, 26 }, { 20, 32 }, { 28, 45 } },
            [archetype.MARTIAL] = { { 4, 7 }, { 7, 13 }, { 12, 22 }, { 17, 28 }, { 22, 36 } },
            [archetype.SCOUT  ] = { { 3, 5 }, { 5, 10 }, { 9, 17 },  { 13, 22 }, { 18, 28 } },
            [archetype.HEALER ] = { { 2, 4 }, { 4, 8 },  { 7, 14 },  { 10, 18 }, { 14, 24 } },
            [archetype.CASTER ] = { { 1, 3 }, { 3, 6 },  { 5, 10 },  { 8, 14 },  { 10, 18 } },
        },
    },

    MP =
    {
        id       = 9,
        next     = 10,
        text     = 'MP+%d',
        worth    = 0.4,
        needsMP  = true,
        valuesOf =
        {
            [archetype.HEALER] = { { 4, 7 }, { 7, 13 }, { 12, 22 }, { 17, 28 }, { 22, 36 } },
            [archetype.CASTER] = { { 4, 8 }, { 8, 16 }, { 14, 26 }, { 20, 32 }, { 28, 45 } },
        },
    },

    DOUBLE_ATTACK       = { id = 143, text = 'Double Attack+%d%%',            worth = 5,   values = small                                                     },
    TRIPLE_ATTACK       = { id = 144, text = 'Triple Attack+%d%%',            worth = 8,   values = { nil, { 1, 1 }, { 1, 1 }, { 1, 2 }, { 1, 2 } }           },
    CRITICAL_HIT_RATE   = { id = 41,  text = 'Critical hit rate+%d%%',        worth = 4,   values = small                                                     },
    CRITICAL_HIT_DAMAGE = { id = 328, text = 'Critical hit damage+%d%%',      worth = 2,   values = medium                                                    },
    WEAPON_SKILL_DAMAGE = { id = 327, text = 'Weapon skill damage+%d%%',      worth = 3,   values = medium                                                    },
    DUAL_WIELD          = { id = 146, text = 'Dual Wield+%d',                 worth = 4,   values = small, jobs = { [xi.job.NIN] = true, [xi.job.DNC] = true } },
    COUNTER             = { id = 145, text = 'Counter+%d',                    worth = 4,   values = small, jobs = handJobs                                    },
    KICK_ATTACKS        = { id = 194, text = 'Kick Attacks+%d',               worth = 3,   values = medium, jobs = { [xi.job.MNK] = true }                    },
    MARTIAL_ARTS        = { id = 151, text = 'Martial Arts+%d',               worth = 1.5, values = largest, jobs = handJobs                                  },
    STORE_TP            = { id = 142, text = 'Store TP+%d',                   worth = 2,   values = medium                                                    },
    SUBTLE_BLOW         = { id = 195, text = 'Subtle Blow+%d',                worth = 1,   values = large                                                     },
    PHYSICAL_DAMAGE     = { id = 54,  text = 'Physical damage taken-%d%%',    worth = 5,   values = small                                                     },
    ENMITY_UP           = { id = 39,  text = 'Enmity+%d',                     worth = 1.5, values = medium                                                    },
    ENMITY_DOWN         = { id = 40,  text = 'Enmity-%d',                     worth = 1.5, values = medium                                                    },
    SNAPSHOT            = { id = 211, text = 'Snapshot+%d',                   worth = 3,   values = medium, jobs = rangedJobs                                 },
    RAPID_SHOT          = { id = 139, text = 'Rapid Shot+%d',                 worth = 2,   values = medium, jobs = rangedJobs                                 },
    BARRAGE             = { id = 338, text = 'Barrage+%d',                    worth = 10,  values = { nil, nil, nil, { 1, 1 }, { 1, 1 } }, jobs = { [xi.job.RNG] = true }, slots = { [xi.slot.HANDS] = true } },
    CURE_POTENCY        = { id = 329, text = 'Cure potency+%d%%',             worth = 3,   values = medium, jobs = { [xi.job.WHM] = true }                    },
    CURE_CASTING_TIME   = { id = 323, text = 'Cure casting time-%d%%',        worth = 2,   values = medium, jobs = { [xi.job.WHM] = true }                    },
    FAST_CAST           = { id = 140, text = 'Fast Cast+%d%%',                worth = 4,   values = { nil, { 1, 1 }, { 1, 2 }, { 2, 3 }, { 2, 4 } }           },
    CONSERVE_MP         = { id = 141, text = 'Conserve MP+%d',                worth = 1.5, values = large                                                     },
    REFRESH             = { id = 138, text = 'Refresh+%d',                    worth = 12,  values = { nil, nil, nil, { 1, 1 }, { 1, 1 } }, needsMP = true, slots = { [xi.slot.HEAD] = true, [xi.slot.BODY] = true } },
    MAGIC_BURST_DAMAGE  = { id = 334, text = 'Magic burst damage+%d%%',       worth = 2,   values = medium                                                    },
    DRAIN_POTENCY       = { id = 343, text = 'Drain and Aspir potency+%d',    worth = 0.5, values = largest, jobs = { [xi.job.BLM] = true }                   },
    HASTE               = { id = 49,  text = 'Haste+%d%%',                    worth = 8,   values = { nil, nil, nil, { 1, 1 }, { 1, 2 } }, slots = { [xi.slot.BODY] = true } },
}

-- What each archetype can roll. Haste comes on top.
xi.roguelite.augmentsOf =
{
    [archetype.HEAVY] =
    {
        basic   = { 'STR', 'VIT', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'ENMITY_UP', 'PHYSICAL_DAMAGE' },
    },

    [archetype.MARTIAL] =
    {
        basic   = { 'STR', 'DEX', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'MARTIAL_ARTS', 'KICK_ATTACKS', 'COUNTER', 'STORE_TP', 'SUBTLE_BLOW' },
    },

    [archetype.SCOUT] =
    {
        basic   = { 'DEX', 'AGI', 'HP', 'ACCURACY', 'ATTACK', 'EVASION', 'RANGED_ACCURACY', 'RANGED_ATTACK' },
        special = { 'TRIPLE_ATTACK', 'DUAL_WIELD', 'CRITICAL_HIT_DAMAGE', 'SNAPSHOT', 'RAPID_SHOT', 'BARRAGE' },
    },

    [archetype.HEALER] =
    {
        basic   = { 'MND', 'HP', 'MP', 'EVASION', 'MAGIC_EVASION' },
        special = { 'CURE_POTENCY', 'CURE_CASTING_TIME', 'FAST_CAST', 'REFRESH', 'ENMITY_DOWN' },
    },

    [archetype.CASTER] =
    {
        basic   = { 'INT', 'HP', 'MP', 'MAGIC_ACCURACY', 'MAGIC_ATTACK' },
        special = { 'FAST_CAST', 'CONSERVE_MP', 'REFRESH', 'MAGIC_BURST_DAMAGE', 'DRAIN_POTENCY' },
    },
}

-- Only those that suit the job
---@param job xi.job
---@return table<string, boolean>
xi.roguelite.getUsefulAugments = function(job)
    local lists  = xi.roguelite.augmentsOf[xi.roguelite.archetypeOfJob[job]]
    local useful = {}
    for _, names in ipairs({ lists.basic, lists.special, { 'HASTE' } }) do
        for _, name in ipairs(names) do
            local jobs   = xi.roguelite.augments[name].jobs
            useful[name] = not jobs or jobs[job] or false
        end
    end

    return useful
end

local mostInOneStep = 32 -- The game stores 1 to 32 for each augment

---@param name string A key of xi.roguelite.augments
---@param member CBaseEntity
---@param slot xi.slot
---@param tier integer
---@return integer[]? range The lowest and the highest value, nil if it can't be on this piece
xi.roguelite.getAugmentRange = function(name, member, slot, tier)
    local augment = xi.roguelite.augments[name]
    if
        (augment.jobs and not augment.jobs[member:getMainJob()]) or
        (augment.slots and not augment.slots[slot]) or
        (augment.needsMP and member:getMaxMP() == 0)
    then
        return nil
    end

    local values = augment.values or augment.valuesOf[xi.roguelite.archetypeOfJob[member:getMainJob()]]

    return values and values[tier]
end

-- Augments for a piece that suits this member
---@param member CBaseEntity
---@param slot xi.slot
---@param setLevel integer The first level of its set
---@return { name: string, value: integer }[]
xi.roguelite.rollAugments = function(member, slot, setLevel)
    local rolls
    for _, entry in ipairs(xi.roguelite.augmentRolls) do
        if setLevel >= entry.from then
            rolls = entry
        end
    end

    local found = {}
    if not rolls then
        return found
    end

    -- Those that can be on it, with how often each may still appear
    local function getPool(names, times)
        local pool = {}
        for _, name in ipairs(names) do
            if xi.roguelite.getAugmentRange(name, member, slot, rolls.tier) then
                for _ = 1, times do
                    table.insert(pool, name)
                end
            end
        end

        return pool
    end

    local lists   = xi.roguelite.augmentsOf[xi.roguelite.archetypeOfJob[member:getMainJob()]]
    local special = getPool(lists.special, 1)
    local basic   = getPool(lists.basic, 2)
    local rare    = getPool({ 'HASTE' }, 1)

    for i = 1, rolls.amount do
        local pool = basic
        if #special > 0 and math.randomInt(1, 100) <= (rolls.special[i] or 0) then
            pool = special
            if #rare > 0 and math.randomInt(1, 100) <= xi.roguelite.hasteChance then
                pool = rare
            end
        end

        local name  = table.remove(pool, math.randomInt(1, #pool))
        local range = xi.roguelite.getAugmentRange(name, member, slot, rolls.tier)
        table.insert(found, { name = name, value = math.randomInt(range[1], range[2]) })
    end

    return found
end

-- As the game stores them
---@param augments { name: string, value: integer }[]
---@return table exdata
xi.roguelite.packAugments = function(augments)
    local packed = {}
    for _, entry in ipairs(augments) do
        local augment = xi.roguelite.augments[entry.name]
        if entry.value > mostInOneStep then
            table.insert(packed, { id = augment.next, value = entry.value - mostInOneStep - 1 })
        else
            table.insert(packed, { id = augment.id, value = entry.value - 1 })
        end
    end

    return
    {
        augmentKind    = xi.augment.kind.HAS_AUGMENTS,
        augmentSubKind = xi.augment.subKind.STANDARD,
        augments       = packed,
    }
end

---@param augments { name: string, value: integer }[]
---@return string
xi.roguelite.describeAugments = function(augments)
    local texts = {}
    for _, entry in ipairs(augments) do
        table.insert(texts, string.format(xi.roguelite.augments[entry.name].text, entry.value))
    end

    return table.concat(texts, ', ')
end
