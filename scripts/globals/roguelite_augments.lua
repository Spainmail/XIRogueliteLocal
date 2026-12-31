-----------------------------------
-- Random augments of armor, shields and weapons that are found in roguelite runs
-- Tuning happens here. The numbers belong to a single augment, and a basic one can be twice on the same piece.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_armor')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

local archetype = xi.roguelite.archetype

---@enum xi.roguelite.weaponType
xi.roguelite.weaponType =
{
    GREAT_AXE    = 1,
    AXE          = 2,
    SWORD        = 3,
    DAGGER       = 4,
    HAND_TO_HAND = 5,
    HAMMER       = 6,
    WAND         = 7, -- And rods
    STAFF        = 8,
    BOW          = 9,
    CROSSBOW     = 10,
    GUN          = 11,
    GREAT_SWORD  = 12,
    SCYTHE       = 13,
    POLEARM      = 14,
    KATANA       = 15,
    GREAT_KATANA = 16,
}

local weaponType = xi.roguelite.weaponType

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

-- By the level of a weapon
xi.roguelite.weaponAugmentRolls =
{
    { from = 1,  tier = 1, amount = 1, special = {}          },
    { from = 15, tier = 2, amount = 2, special = { 25 }      },
    { from = 34, tier = 3, amount = 2, special = { 50 }      },
    { from = 44, tier = 3, amount = 3, special = { 100 }     },
    { from = 54, tier = 4, amount = 3, special = { 100 }     },
    { from = 63, tier = 5, amount = 4, special = { 100, 50 } },
}

-- Of the second augment of a stand-out. They have one or two.
xi.roguelite.standOutSpecialChance = 50

xi.roguelite.hasteChance = 10 -- Of each special augment on a piece that can have it, in percent

local attributes   = { { 1, 1 }, { 1, 2 }, { 2, 3 },  { 3, 4 },  { 4, 6 }  }
local accuracies   = { { 1, 2 }, { 2, 4 }, { 3, 6 },  { 4, 8 },  { 6, 10 } }
local attacks      = { { 1, 3 }, { 2, 5 }, { 4, 8 },  { 6, 10 }, { 8, 14 } }
local small        = { nil,      { 1, 1 }, { 1, 2 },  { 2, 2 },  { 2, 3 }  }
local medium       = { nil,      { 1, 2 }, { 2, 3 },  { 3, 4 },  { 3, 5 }  }
local large        = { nil,      { 1, 2 }, { 2, 4 },  { 3, 5 },  { 4, 6 }  }
local largest      = { nil,      { 2, 4 }, { 3, 6 },  { 5, 8 },  { 6, 10 } }
local heavyDamage  = { { 1, 2 }, { 2, 4 }, { 3, 6 },  { 4, 8 },  { 6, 10 } }
local normalDamage = { { 1, 1 }, { 1, 2 }, { 2, 3 },  { 2, 4 },  { 3, 6 }  }
local lightDamage  = { { 1, 1 }, { 1, 1 }, { 1, 2 },  { 1, 3 },  { 2, 4 }  }
local magicDamage  = { { 1, 2 }, { 2, 4 }, { 4, 7 },  { 6, 10 }, { 8, 14 } }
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
    CHR                 = { id = 518, text = 'CHR+%d',                        worth = 3,   values = attributes, jobs = { [xi.job.BRD] = true }                },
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
        valuesOf =
        {
            [archetype.HEAVY  ] = { { 2, 4 }, { 4, 8 },  { 7, 14 },  { 10, 18 }, { 14, 24 } },
            [archetype.MARTIAL] = { { 2, 4 }, { 4, 8 },  { 7, 14 },  { 10, 18 }, { 14, 24 } },
            [archetype.SCOUT  ] = { { 2, 4 }, { 4, 8 },  { 7, 14 },  { 10, 18 }, { 14, 24 } },
            [archetype.HEALER ] = { { 4, 7 }, { 7, 13 }, { 12, 22 }, { 17, 28 }, { 22, 36 } },
            [archetype.CASTER ] = { { 4, 8 }, { 8, 16 }, { 14, 26 }, { 20, 32 }, { 28, 45 } },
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

    -- Only on weapons
    DAMAGE =
    {
        id       = 45,
        text     = 'DMG:+%d',
        worth    = 10,
        valuesOfType =
        {
            [weaponType.GREAT_AXE   ] = heavyDamage,
            [weaponType.AXE         ] = normalDamage,
            [weaponType.SWORD       ] = normalDamage,
            [weaponType.DAGGER      ] = lightDamage,
            [weaponType.HAND_TO_HAND] = lightDamage,
            [weaponType.HAMMER      ] = normalDamage,
            [weaponType.GREAT_SWORD ] = heavyDamage,
            [weaponType.SCYTHE      ] = heavyDamage,
            [weaponType.POLEARM     ] = heavyDamage,
            [weaponType.KATANA      ] = lightDamage,
            [weaponType.GREAT_KATANA] = heavyDamage,
        },
    },

    RANGED_DAMAGE =
    {
        id       = 746,
        text     = 'DMG:+%d',
        worth    = 10,
        valuesOfType =
        {
            [weaponType.BOW     ] = heavyDamage,
            [weaponType.CROSSBOW] = normalDamage,
            [weaponType.GUN     ] = normalDamage,
        },
    },

    -- perStep is for augments that the game stores in larger steps
    MAGIC_DAMAGE        = { id = 362, text = 'Magic Damage+%d',               worth = 2,   valuesOfType = { [weaponType.WAND] = magicDamage, [weaponType.STAFF] = magicDamage } },
    DELAY               = { id = 48,  text = 'Delay-%d%%',                    worth = 2,   values = { nil, { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 6 } }           },
    TP_BONUS            = { id = 353, text = 'TP Bonus+%d',                   worth = 0.1, values = { nil, { 1, 1 }, { 1, 2 }, { 2, 3 }, { 2, 4 } }, perStep = 50 },
    ENSPELL_DAMAGE      = { id = 896, text = 'Enspell damage+%d',             worth = 2,   values = { nil, { 1, 1 }, { 1, 2 }, { 2, 3 }, { 3, 5 } }           },
}

-- Any piece can roll any of these, whoever wears it, so that the best gear is different in each run. The jobs of an augment
-- only tell who has a use for it.
xi.roguelite.plainStats =
{
    'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR', 'HP', 'MP', 'ACCURACY', 'ATTACK', 'RANGED_ACCURACY', 'RANGED_ATTACK',
    'MAGIC_ACCURACY', 'MAGIC_ATTACK', 'EVASION', 'MAGIC_EVASION',
}

local isPlain = {}
for _, name in ipairs(xi.roguelite.plainStats) do
    isPlain[name] = true
end

-- Weapons have more damage in place of a plain stat at times, in percent for each
xi.roguelite.weaponDamageChance = 20

local damageStats = { 'DAMAGE', 'RANGED_DAMAGE', 'MAGIC_DAMAGE' }

-- special is what armor can roll for each archetype. Haste comes on top. basic are the plain stats that companions of it
-- have a use for.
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

-- In place of the lists of the archetype, for jobs that it doesn't quite fit. Without an entry here, a job rolls the shared ones.
xi.roguelite.jobAugments =
{
    [xi.job.DRK] =
    {
        basic   = { 'STR', 'VIT', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'PHYSICAL_DAMAGE' },
    },

    [xi.job.DRG] =
    {
        basic   = { 'STR', 'VIT', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'PHYSICAL_DAMAGE' },
    },

    [xi.job.SAM] =
    {
        basic   = { 'STR', 'DEX', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'SUBTLE_BLOW' },
    },

    [xi.job.NIN] =
    {
        basic   = { 'DEX', 'AGI', 'HP', 'ACCURACY', 'ATTACK', 'EVASION' },
        special = { 'DUAL_WIELD', 'CRITICAL_HIT_RATE', 'STORE_TP', 'SUBTLE_BLOW' },
    },

    [xi.job.BST] =
    {
        basic   = { 'STR', 'DEX', 'HP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'PHYSICAL_DAMAGE' },
    },

    [xi.job.RNG] =
    {
        basic   = { 'STR', 'AGI', 'HP', 'RANGED_ACCURACY', 'RANGED_ATTACK' },
        special = { 'SNAPSHOT', 'RAPID_SHOT', 'BARRAGE', 'CRITICAL_HIT_RATE', 'STORE_TP', 'ENMITY_DOWN' },
    },

    [xi.job.COR] =
    {
        basic   = { 'STR', 'AGI', 'HP', 'RANGED_ACCURACY', 'RANGED_ATTACK' },
        special = { 'SNAPSHOT', 'RAPID_SHOT', 'CRITICAL_HIT_RATE', 'STORE_TP', 'ENMITY_DOWN' },
    },

    [xi.job.BRD] =
    {
        basic   = { 'CHR', 'HP', 'EVASION', 'MAGIC_EVASION' },
        special = { 'FAST_CAST', 'ENMITY_DOWN' },
    },

    [xi.job.SMN] =
    {
        basic   = { 'HP', 'MP', 'EVASION', 'MAGIC_EVASION' },
        special = { 'FAST_CAST', 'CONSERVE_MP', 'REFRESH', 'ENMITY_DOWN' },
    },

    [xi.job.SCH] =
    {
        basic   = { 'INT', 'MND', 'HP', 'MP', 'MAGIC_ACCURACY', 'MAGIC_ATTACK' },
        special = { 'FAST_CAST', 'CONSERVE_MP', 'REFRESH', 'MAGIC_BURST_DAMAGE' },
    },

    [xi.job.RDM] =
    {
        basic   = { 'INT', 'MND', 'HP', 'MP', 'MAGIC_ACCURACY', 'MAGIC_ATTACK' },
        special = { 'FAST_CAST', 'CONSERVE_MP', 'REFRESH', 'MAGIC_BURST_DAMAGE' },
    },

    [xi.job.BLU] =
    {
        basic   = { 'STR', 'DEX', 'HP', 'MP', 'ACCURACY', 'ATTACK' },
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'STORE_TP', 'FAST_CAST', 'REFRESH' },
    },
}

local shooting =
{
    special = { 'SNAPSHOT', 'RAPID_SHOT', 'CRITICAL_HIT_RATE', 'STORE_TP', 'WEAPON_SKILL_DAMAGE', 'ENMITY_DOWN' },
}

local casting =
{
    special = { 'FAST_CAST', 'CONSERVE_MP', 'ENMITY_DOWN', 'MAGIC_BURST_DAMAGE' },
}

local summoning =
{
    special = { 'FAST_CAST', 'CONSERVE_MP', 'ENMITY_DOWN' },
}

local singing =
{
    special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'FAST_CAST', 'ENMITY_DOWN', 'DELAY' },
}

-- For a dagger that is only held while shooting
local besideShooting =
{
    special = { 'SNAPSHOT', 'RAPID_SHOT', 'CRITICAL_HIT_RATE', 'STORE_TP', 'ENMITY_DOWN' },
}

local curing =
{
    special = { 'FAST_CAST', 'CONSERVE_MP', 'ENMITY_DOWN', 'CURE_POTENCY' },
}

-- The special augments of each type of weapon
xi.roguelite.weaponAugmentsOf =
{
    [weaponType.GREAT_AXE] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'TP_BONUS', 'DELAY' },
    },

    [weaponType.AXE] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'DELAY' },
    },

    [weaponType.SWORD] =
    {
        special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'DELAY' },
    },

    [weaponType.DAGGER] =
    {
        special = { 'TRIPLE_ATTACK', 'CRITICAL_HIT_RATE', 'CRITICAL_HIT_DAMAGE', 'TP_BONUS', 'DELAY' },
    },

    [weaponType.HAND_TO_HAND] =
    {
        special = { 'COUNTER', 'KICK_ATTACKS', 'STORE_TP', 'TP_BONUS', 'DELAY' },
    },

    [weaponType.HAMMER] =
    {
        special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'CURE_POTENCY', 'DELAY' },
    },

    [weaponType.WAND    ] = casting,
    [weaponType.STAFF   ] = casting,
    [weaponType.BOW     ] = shooting,
    [weaponType.CROSSBOW] = shooting,
    [weaponType.GUN     ] = shooting,

    [weaponType.GREAT_SWORD] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'TP_BONUS', 'DELAY' },
    },

    [weaponType.SCYTHE] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'DELAY' },
    },

    [weaponType.POLEARM] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'DELAY' },
    },

    [weaponType.KATANA] =
    {
        special = { 'DOUBLE_ATTACK', 'CRITICAL_HIT_RATE', 'CRITICAL_HIT_DAMAGE', 'STORE_TP', 'DELAY' },
    },

    [weaponType.GREAT_KATANA] =
    {
        special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'TP_BONUS', 'DELAY' },
    },
}

-- Where the job changes what a type can roll
xi.roguelite.jobWeaponAugments =
{
    [xi.job.WHM] = { [weaponType.WAND] = curing, [weaponType.STAFF] = curing },

    [xi.job.RDM] =
    {
        [weaponType.SWORD] =
        {
            special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'DELAY', 'FAST_CAST', 'ENSPELL_DAMAGE' },
        },
    },

    [xi.job.BLU] =
    {
        [weaponType.SWORD] =
        {
            special = { 'DOUBLE_ATTACK', 'WEAPON_SKILL_DAMAGE', 'STORE_TP', 'DELAY' },
        },
    },

    [xi.job.BRD] =
    {
        [weaponType.SWORD ] = singing,
        [weaponType.DAGGER] = singing,
    },

    [xi.job.RNG] = { [weaponType.DAGGER] = besideShooting },
    [xi.job.COR] = { [weaponType.DAGGER] = besideShooting },
    [xi.job.SMN] = { [weaponType.WAND] = summoning, [weaponType.STAFF] = summoning },
}

-- The lists of a job for armor
---@param job xi.job
---@return { basic: string[], special: string[] }
xi.roguelite.getArmorAugments = function(job)
    return xi.roguelite.jobAugments[job] or xi.roguelite.augmentsOf[xi.roguelite.archetypeOfJob[job]]
end

-- Special augments count for whoever has them
---@param name string A key of xi.roguelite.augments
---@return boolean
xi.roguelite.isPlainStat = function(name)
    return isPlain[name] or false
end

-- Only those that suit the job. Accessories have some that armor doesn't roll for it.
---@param job xi.job
---@return table<string, boolean>
xi.roguelite.getUsefulAugments = function(job)
    local shared = xi.roguelite.augmentsOf[xi.roguelite.archetypeOfJob[job]]
    local own    = xi.roguelite.getArmorAugments(job)
    local useful = {}
    for _, names in ipairs({ shared.basic, shared.special, own.basic, own.special, { 'HASTE' } }) do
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
---@param kind integer? The type of a weapon
---@return integer[]? range The lowest and the highest value, nil if it can't be on this piece
xi.roguelite.getAugmentRange = function(name, member, slot, tier, kind)
    local augment = xi.roguelite.augments[name]
    if
        (augment.jobs and not isPlain[name] and not augment.jobs[member:getMainJob()]) or
        (augment.slots and not augment.slots[slot]) or
        (augment.needsMP and member:getMaxMP() == 0)
    then
        return nil
    end

    local values = augment.values
    if augment.valuesOf then
        values = augment.valuesOf[xi.roguelite.archetypeOfJob[member:getMainJob()]]
    elseif augment.valuesOfType then
        values = augment.valuesOfType[kind]
    end

    return values and values[tier]
end

-- Rolls from these lists, with the chance of a special augment for each roll
local function roll(member, slot, kind, tier, amount, specialChances, lists)
    -- Those that can be on it, with how often each may still appear
    local function getPool(names, times)
        local pool = {}
        for _, name in ipairs(names) do
            if xi.roguelite.getAugmentRange(name, member, slot, tier, kind) then
                for _ = 1, times do
                    table.insert(pool, name)
                end
            end
        end

        return pool
    end

    local found   = {}
    local special = getPool(lists.special, 1)
    local basic   = getPool(xi.roguelite.plainStats, 2)
    local damage  = getPool(damageStats, 2)
    local rare    = getPool({ 'HASTE' }, 1)

    for i = 1, amount do
        local pool = #damage > 0 and math.randomInt(1, 100) <= xi.roguelite.weaponDamageChance and damage or basic
        if #special > 0 and math.randomInt(1, 100) <= (specialChances[i] or 0) then
            pool = special
            if #rare > 0 and math.randomInt(1, 100) <= xi.roguelite.hasteChance then
                pool = rare
            end
        end

        local name    = table.remove(pool, math.randomInt(1, #pool))
        local range   = xi.roguelite.getAugmentRange(name, member, slot, tier, kind)
        local perStep = xi.roguelite.augments[name].perStep or 1
        table.insert(found, { name = name, value = math.randomInt(range[1], range[2]) * perStep })
    end

    return found
end

local function findRolls(list, level)
    local rolls
    for _, entry in ipairs(list) do
        if level >= entry.from then
            rolls = entry
        end
    end

    return rolls
end

-- Augments for a weapon that suits this member
---@param member CBaseEntity
---@param entry table From run.found
---@return { name: string, value: integer }[]
xi.roguelite.rollWeaponAugments = function(member, entry)
    local rolls  = findRolls(xi.roguelite.weaponAugmentRolls, entry.level)
    local ofJob  = xi.roguelite.jobWeaponAugments[member:getMainJob()] or {}
    local lists  = ofJob[entry.kind] or xi.roguelite.weaponAugmentsOf[entry.kind]
    local amount = rolls.amount
    local chance = rolls.special
    if entry.isStandOut then
        amount = math.randomInt(1, 2)
        chance = { 0, xi.roguelite.standOutSpecialChance }
    end

    return roll(member, entry.slot, entry.kind, rolls.tier, amount, chance, lists)
end

-- Augments for a piece that suits this member
---@param member CBaseEntity
---@param slot xi.slot
---@param setLevel integer The first level of its set
---@return { name: string, value: integer }[]
xi.roguelite.rollAugments = function(member, slot, setLevel)
    local rolls = findRolls(xi.roguelite.augmentRolls, setLevel)
    if not rolls then
        return {}
    end

    local lists = xi.roguelite.getArmorAugments(member:getMainJob())

    return roll(member, slot, nil, rolls.tier, rolls.amount, rolls.special, lists)
end

-- The one augment of starting gear, which is always a plain stat that their job has a use for
---@param member CBaseEntity
---@param slot xi.slot
---@return { name: string, value: integer }
xi.roguelite.rollStartingAugment = function(member, slot)
    local names = xi.roguelite.getArmorAugments(member:getMainJob()).basic
    local name  = names[math.randomInt(1, #names)]
    local range = xi.roguelite.getAugmentRange(name, member, slot, 1)

    return { name = name, value = math.randomInt(range[1], range[2]) }
end

-- As the game stores them
---@param augments { name: string, value: integer }[]
---@return table exdata
xi.roguelite.packAugments = function(augments)
    local packed = {}
    for _, entry in ipairs(augments) do
        local augment = xi.roguelite.augments[entry.name]
        if augment.perStep then
            table.insert(packed, { id = augment.id, value = entry.value / augment.perStep - 1 })
        elseif entry.value > mostInOneStep then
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
