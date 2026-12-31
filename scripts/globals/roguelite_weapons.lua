-----------------------------------
-- Weapons, shields and ammunition that are found in roguelite runs
-- Ordinary items of the game. Weapons and shields have random augments. Tuning happens here.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_augments')
require('scripts/globals/roguelite_accessories')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

xi.roguelite.jugChance      = 10 -- That an enemy leaves a beastmaster a jug for a pet of its family, in percent
xi.roguelite.sideWeaponOdds = 33 -- Of a weapon in place of armor from a side objective, in percent
xi.roguelite.sameTypeOdds   = 75 -- Of the type that they use now, in percent
xi.roguelite.ammoOdds       = 33 -- Of special ammunition in place of a weapon for those who shoot, in percent
xi.roguelite.standOutChance = 10 -- Of a stand-out in place of an ordinary weapon, in percent

local weaponType = xi.roguelite.weaponType

-- What each job finds. The first one is the type it starts with.
xi.roguelite.weaponTypesOfJob =
{
    [xi.job.WAR] = { weaponType.AXE, weaponType.GREAT_AXE, weaponType.SWORD                          },
    [xi.job.MNK] = { weaponType.HAND_TO_HAND                                                         },
    [xi.job.WHM] = { weaponType.WAND, weaponType.HAMMER, weaponType.STAFF                            },
    [xi.job.BLM] = { weaponType.STAFF, weaponType.WAND                                               },
    [xi.job.RDM] = { weaponType.SWORD, weaponType.WAND                                               },
    [xi.job.THF] = { weaponType.DAGGER                                                               },
    [xi.job.PLD] = { weaponType.SWORD, weaponType.GREAT_SWORD                                        },
    [xi.job.DRK] = { weaponType.GREAT_SWORD, weaponType.SCYTHE                                       },
    [xi.job.BST] = { weaponType.AXE, weaponType.SCYTHE                                               },
    [xi.job.BRD] = { weaponType.DAGGER, weaponType.SWORD                                             },
    [xi.job.RNG] = { weaponType.BOW, weaponType.CROSSBOW, weaponType.GUN, weaponType.DAGGER          },
    [xi.job.SAM] = { weaponType.GREAT_KATANA, weaponType.POLEARM                                     },
    [xi.job.NIN] = { weaponType.KATANA                                                               },
    [xi.job.DRG] = { weaponType.POLEARM                                                              },
    [xi.job.SMN] = { weaponType.STAFF, weaponType.WAND                                               },
    [xi.job.BLU] = { weaponType.SWORD                                                                },
    [xi.job.COR] = { weaponType.GUN, weaponType.DAGGER                                               },
    [xi.job.PUP] = { weaponType.HAND_TO_HAND                                                         },
    [xi.job.DNC] = { weaponType.DAGGER                                                               },
    [xi.job.SCH] = { weaponType.STAFF, weaponType.WAND                                               },
}

local skillOfType =
{
    [weaponType.GREAT_AXE   ] = xi.skill.GREAT_AXE,
    [weaponType.AXE         ] = xi.skill.AXE,
    [weaponType.SWORD       ] = xi.skill.SWORD,
    [weaponType.DAGGER      ] = xi.skill.DAGGER,
    [weaponType.HAND_TO_HAND] = xi.skill.HAND_TO_HAND,
    [weaponType.HAMMER      ] = xi.skill.CLUB,
    [weaponType.WAND        ] = xi.skill.CLUB,
    [weaponType.STAFF       ] = xi.skill.STAFF,
    [weaponType.BOW         ] = xi.skill.ARCHERY,
    [weaponType.CROSSBOW    ] = xi.skill.MARKSMANSHIP,
    [weaponType.GUN         ] = xi.skill.MARKSMANSHIP,
    [weaponType.GREAT_SWORD ] = xi.skill.GREAT_SWORD,
    [weaponType.SCYTHE      ] = xi.skill.SCYTHE,
    [weaponType.POLEARM     ] = xi.skill.POLEARM,
    [weaponType.KATANA      ] = xi.skill.KATANA,
    [weaponType.GREAT_KATANA] = xi.skill.GREAT_KATANA,
}

local tidyVar = 'Run_TidyAmmo' -- The plain ammunition that is in place of all older kinds

local magicTypes = { [weaponType.WAND] = true, [weaponType.STAFF] = true }

-- By type, from the lowest level to the highest
xi.roguelite.weapons =
{
    [weaponType.GREAT_AXE] =
    {
        xi.item.BUTTERFLY_AXE,
        xi.item.GREATAXE,
        xi.item.MOTH_AXE,
        xi.item.NECKCHOPPER,
        xi.item.PLANTBANE,
        xi.item.VOULGE,
        xi.item.HEAVY_AXE,
        xi.item.HUGE_MOTH_AXE,
        xi.item.KHETEN,
        xi.item.LEUCOUS_VOULGE,
        xi.item.DARKSTEEL_VOULGE,
        xi.item.HEAVY_DARKSTEEL_AXE,
        xi.item.COLOSSAL_AXE,
        xi.item.BHUJ,
    },

    [weaponType.AXE] =
    {
        xi.item.BRASS_AXE,
        xi.item.BONE_AXE,
        xi.item.BATTLEAXE,
        xi.item.TIGERHUNTER,
        xi.item.WAR_PICK,
        xi.item.MYTHRIL_AXE,
        xi.item.STORM_AXE,
        xi.item.VIKING_AXE,
        xi.item.DARKSTEEL_AXE,
        xi.item.DARKSTEEL_PICK,
        xi.item.NADZIAK,
        xi.item.TABARZIN,
    },

    [weaponType.SWORD] =
    {
        xi.item.XIPHOS,
        xi.item.BEE_SPATHA,
        xi.item.LONGSWORD,
        xi.item.SAN_DORIAN_SWORD,
        xi.item.CENTURIONS_SWORD,
        xi.item.MYTHRIL_SWORD,
        xi.item.DUEL_RAPIER,
        xi.item.KNIGHTS_SWORD,
        xi.item.CRIMSON_BLADE,
        xi.item.SABER,
        xi.item.GOLD_SWORD,
        xi.item.CORAL_SWORD,
        xi.item.ANELACE,
    },

    [weaponType.DAGGER] =
    {
        xi.item.BRASS_DAGGER,
        xi.item.KNIFE,
        xi.item.KUKRI,
        xi.item.WINDURSTIAN_KNIFE,
        xi.item.THUGS_JAMBIYA,
        xi.item.MYTHRIL_KUKRI,
        xi.item.CALVELEYS_DAGGER,
        xi.item.BONE_KNIFE,
        xi.item.DARKSTEEL_KNIFE,
        xi.item.DARKSTEEL_KUKRI,
        xi.item.STUN_KNIFE,
        xi.item.BEHEMOTH_KNIFE,
    },

    [weaponType.HAND_TO_HAND] =
    {
        xi.item.BRONZE_KNUCKLES,
        xi.item.BRASS_KNUCKLES,
        xi.item.STRIKE_BAGHNAKHS,
        xi.item.METAL_KNUCKLES,
        xi.item.BAGHNAKHS,
        xi.item.IMPACT_KNUCKLES,
        xi.item.MYTHRIL_KNUCKLES,
        xi.item.MYTHRIL_CLAWS,
        xi.item.PATAS,
        xi.item.TACTICIAN_MAGICIANS_HOOKS,
        xi.item.BONE_PATAS,
        xi.item.GOLD_PATAS,
        xi.item.HADES_SAINTI,
    },

    [weaponType.HAMMER] =
    {
        xi.item.BRONZE_HAMMER,
        xi.item.BRASS_HAMMER,
        xi.item.WARHAMMER,
        xi.item.PIXIE_MACE,
        xi.item.MAUL,
        xi.item.HOLY_MAUL,
        xi.item.HOLY_MACE,
        xi.item.TIME_HAMMER,
        xi.item.ARCANA_BREAKER,
        xi.item.DOMINION_MACE,
        xi.item.DARKSTEEL_MAUL,
        xi.item.BRASS_JADAGNA,
    },

    [weaponType.WAND] =
    {
        xi.item.WILLOW_WAND,
        xi.item.HERMITS_WAND,
        xi.item.YEW_WAND,
        xi.item.ROD,
        xi.item.EREMITES_WAND,
        xi.item.CHESTNUT_WAND,
        xi.item.MYTHRIL_ROD,
        xi.item.BONE_ROD,
        xi.item.ROSE_WAND,
        xi.item.LILITHS_ROD,
        xi.item.ROYAL_GUARDS_ROD,
        xi.item.EBONY_WAND,
        xi.item.MYTHIC_WAND,
        xi.item.MISTILTEINN,
    },

    [weaponType.STAFF] =
    {
        xi.item.HOLLY_STAFF,
        xi.item.BASTOKAN_STAFF,
        xi.item.ELM_STAFF,
        xi.item.DOLPHIN_STAFF,
        xi.item.WHALE_STAFF,
        xi.item.PASSADDHI_STAFF,
        xi.item.QI_STAFF,
        xi.item.FIRE_STAFF,
        xi.item.ICE_STAFF,
        xi.item.WIND_STAFF,
        xi.item.EARTH_STAFF,
        xi.item.THUNDER_STAFF,
        xi.item.WATER_STAFF,
        xi.item.LIGHT_STAFF,
        xi.item.DARK_STAFF,
        xi.item.VULCANS_STAFF,
        xi.item.AQUILOS_STAFF,
        xi.item.AUSTERS_STAFF,
        xi.item.TERRAS_STAFF,
        xi.item.JUPITERS_STAFF,
        xi.item.NEPTUNES_STAFF,
        xi.item.APOLLOS_STAFF,
        xi.item.PLUTOS_STAFF,
    },

    [weaponType.BOW] =
    {
        xi.item.LONGBOW,
        xi.item.HUNTERS_LONGBOW,
        xi.item.POWER_BOW,
        xi.item.WRAPPED_BOW,
        xi.item.GREAT_BOW,
        xi.item.COMPOSITE_BOW,
        xi.item.BATTLE_BOW,
        xi.item.WAR_BOW,
        xi.item.EURYTOS_BOW,
        xi.item.GENDAWA,
    },

    [weaponType.CROSSBOW] =
    {
        xi.item.CROSSBOW,
        xi.item.POWER_CROSSBOW,
        xi.item.ZAMBURAK,
        xi.item.THUGS_ZAMBURAK,
        xi.item.TRACKERS_BOW,
        xi.item.ARBALEST,
        xi.item.ARMBRUST,
        xi.item.VELOCITY_BOW,
        xi.item.GROSVENEURS_BOW,
    },

    [weaponType.GUN] =
    {
        xi.item.HAKENBUECHSE,
        xi.item.BANDITS_GUN,
        xi.item.ARQUEBUS,
        xi.item.PIRATES_GUN,
        xi.item.SERPENTINE_GUN,
        xi.item.NEGOROSHIKI,
        xi.item.MUSKETEER_GUN,
        xi.item.MATCHLOCK_GUN,
        xi.item.BLUNDERBUSS,
        xi.item.MAGOICHIS_GUN,
        xi.item.HELLFIRE,
    },

    [weaponType.GREAT_SWORD] =
    {
        xi.item.CLAYMORE,
        xi.item.BRAVEHEART,
        xi.item.BARBARIANS_SWORD,
        xi.item.DEMONIC_SWORD,
        xi.item.MYTHRIL_CLAYMORE,
        xi.item.GREATSWORD,
        xi.item.FAUSSAR,
        xi.item.DARKSTEEL_CLAYMORE,
        xi.item.ZWEIHANDER,
        xi.item.MYTHRIL_HEART,
        xi.item.NAGAN,
    },

    [weaponType.SCYTHE] =
    {
        xi.item.BRASS_ZAGHNAL,
        xi.item.PLANTREAPER,
        xi.item.ZAGHNAL,
        xi.item.FROSTREAPER,
        xi.item.MERCENARY_CAPTAINS_SCYTHE,
        xi.item.HARVESTER,
        xi.item.MYTHRIL_ZAGHNAL,
        xi.item.FALCASTRA,
        xi.item.BONE_SCYTHE,
        xi.item.IVORY_SICKLE,
        xi.item.DARKSTEEL_SCYTHE,
        xi.item.NAIGAMA,
    },

    [weaponType.POLEARM] =
    {
        xi.item.BRONZE_SPEAR,
        xi.item.BRASS_SPEAR,
        xi.item.ROYAL_SPEARMANS_SPEAR,
        xi.item.SPEAR,
        xi.item.ROYAL_SQUIRES_HALBERD,
        xi.item.HALBERD,
        xi.item.ORC_PIERCER,
        xi.item.HEAVY_HALBERD,
        xi.item.THUNDERCLOUD,
        xi.item.COUSE,
        xi.item.GOLDEN_SPEAR,
        xi.item.COLOSSAL_LANCE,
        xi.item.OX_TONGUE,
    },

    [weaponType.KATANA] =
    {
        xi.item.WAKIZASHI,
        xi.item.SHINOBI_GATANA,
        xi.item.SUZUME,
        xi.item.HIBARI,
        xi.item.FUKURO,
        xi.item.KODACHI,
        xi.item.MIDARE,
        xi.item.SAKURAFUBUKI,
        xi.item.SAI,
        xi.item.SHINOGI,
        xi.item.KABUTOWARI,
        xi.item.KORORITO,
        xi.item.FUDO,
    },

    [weaponType.GREAT_KATANA] =
    {
        xi.item.TACHI,
        xi.item.UCHIGATANA,
        xi.item.NODACHI,
        xi.item.OKANEHIRA,
        xi.item.KOTETSU,
        xi.item.HOMURA,
        xi.item.HOSODACHI,
        xi.item.MIKAZUKI,
        xi.item.ODENTA,
        xi.item.JINDACHI,
        xi.item.DAIHANNYA,
        xi.item.ONIKIRI,
        xi.item.HAGUN,
    },
}

-- Only these jobs find them, on top of the list for the type
xi.roguelite.jobWeapons =
{
    [xi.job.BLU] =
    {
        [weaponType.SWORD] =
        {
            xi.item.SCIMITAR,
            xi.item.KAISER_SWORD,
            xi.item.FALCHION,
            xi.item.MUSKETEER_COMMANDERS_FALCHION,
            xi.item.CUTLASS,
        },
    },

    [xi.job.COR] =
    {
        [weaponType.GUN] =
        {
            xi.item.MUSKETOON,
            xi.item.PLATOON_GUN,
            xi.item.DARKSTEEL_HEXAGUN,
            xi.item.DELUXE_CARBINE,
            xi.item.SILVER_CASSANDRA,
        },
    },

    [xi.job.PUP] =
    {
        [weaponType.HAND_TO_HAND] =
        {
            xi.item.KATARS,
        },
    },
}

-- Found instead from this party level, and not at the level of the item
xi.roguelite.foundFrom =
{
    [xi.item.VULCANS_STAFF] = 63,
    [xi.item.AQUILOS_STAFF] = 63,
    [xi.item.AUSTERS_STAFF] = 63,
    [xi.item.TERRAS_STAFF] = 63,
    [xi.item.JUPITERS_STAFF] = 63,
    [xi.item.NEPTUNES_STAFF] = 63,
    [xi.item.APOLLOS_STAFF] = 63,
    [xi.item.PLUTOS_STAFF] = 63,
}

-- By weapon skill, because each skill has one at about level 20, 35, 50 and 65
xi.roguelite.standOuts =
{
    [xi.skill.HAND_TO_HAND] =
    {
        xi.item.BOREAS_CESTI,
        xi.item.VAMPIRIC_CLAWS,
        xi.item.RETALIATORS,
        xi.item.SHIVAS_CLAWS,
    },

    [xi.skill.DAGGER] =
    {
        xi.item.CORROSIVE_DAGGER,
        xi.item.MARAUDERS_KNIFE,
        xi.item.HORNETNEEDLE,
        xi.item.SIROCCO_KUKRI,
    },

    [xi.skill.SWORD] =
    {
        xi.item.ANTHOS_XIPHOS,
        xi.item.BUZZARD_TUCK,
        xi.item.IMMORTALS_SHOTEL,
        xi.item.JOYEUSE,
    },

    [xi.skill.AXE] =
    {
        xi.item.MILITARY_PICK,
        xi.item.RAZOR_AXE,
        xi.item.VIPERINE_PICK,
        xi.item.JUGGERNAUT,
    },

    [xi.skill.GREAT_AXE] =
    {
        xi.item.MAMMUT,
        xi.item.HORROR_VOULGE,
        xi.item.SCHWARZ_AXT,
        xi.item.ERIKS_AXE,
    },

    [xi.skill.CLUB] =
    {
        xi.item.ARTEMISS_WAND,
        xi.item.DIA_WAND,
        xi.item.SLOTH_WAND,
        xi.item.KRAKEN_CLUB,
    },

    [xi.skill.STAFF] =
    {
        xi.item.ASTAROTH_CANE,
        xi.item.DUSKY_STAFF,
        xi.item.DRYAD_STAFF,
        xi.item.CATALYST,
    },

    [xi.skill.ARCHERY] =
    {
        xi.item.WURGER,
        xi.item.SHIKAR_BOW,
        xi.item.SELENES_BOW,
        xi.item.FAILNAUGHT,
    },

    [xi.skill.MARKSMANSHIP] =
    {
        xi.item.ALMOGAVAR_BOW,
        xi.item.RIKONODO,
        xi.item.SHARK_GUN,
        xi.item.OTHINUS_BOW,
    },

    [xi.skill.GREAT_SWORD] =
    {
        xi.item.HELLFIRE_SWORD,
        xi.item.ICICLE_SWORD,
        xi.item.COBRA_UNIT_CLAYMORE,
        xi.item.ASCALON,
    },

    [xi.skill.SCYTHE] =
    {
        xi.item.CRUEL_SCYTHE,
        xi.item.BELUGA,
        xi.item.VASSAGOS_SCYTHE,
        xi.item.VENDETTA,
    },

    [xi.skill.POLEARM] =
    {
        xi.item.CRUEL_SPEAR,
        xi.item.ROSSIGNOL,
        xi.item.WIND_SPEAR,
        xi.item.SKYSTRIDER,
    },

    [xi.skill.KATANA] =
    {
        xi.item.NIKKARIAOE,
        xi.item.OHAGURO,
        xi.item.BUBOSO,
        xi.item.YAGENTOSHIRO,
    },

    [xi.skill.GREAT_KATANA] =
    {
        xi.item.MOKUSA,
        xi.item.KAGEHIDE,
        xi.item.SOBORO_SUKEHIRO,
        xi.item.SUKESADA,
    },
}

-- For jobs that can't use the one of their skill
xi.roguelite.jobStandOuts =
{
    [xi.job.BST] =
    {
        xi.item.BARBAROI_AXE,
    },

    [xi.job.PLD] =
    {
        xi.item.HONOR_SWORD,
        xi.item.DRAGVANDIL,
    },

    [xi.job.RDM] =
    {
        xi.item.ARAMISS_RAPIER,
    },

    [xi.job.BLU] =
    {
        xi.item.IMMORTALS_SCIMITAR,
        xi.item.IFRITS_BLADE,
    },

    [xi.job.BRD] =
    {
        xi.item.PAPER_KNIFE,
        xi.item.GARUDAS_DAGGER,
    },

    [xi.job.RNG] =
    {
        xi.item.GARUDAS_DAGGER,
    },

    [xi.job.SMN] =
    {
        xi.item.HIMMEL_STOCK,
        xi.item.PRIDE_STAFF,
    },

    [xi.job.SCH] =
    {
        xi.item.PRIDE_STAFF,
    },

    [xi.job.COR] =
    {
        xi.item.TRUMP_GUN,
        xi.item.MURDERER,
    },

    [xi.job.PUP] =
    {
        xi.item.POPPET_KATARS,
    },

    [xi.job.DNC] =
    {
        xi.item.SLEIGHT_KUKRI,
        xi.item.CINQUEDEA,
    },
}

-- Plain kinds are always there. The others have to be found.
xi.roguelite.ammunition =
{
    [weaponType.BOW] =
    {
        plain =
        {
            xi.item.STONE_ARROW,
            xi.item.BONE_ARROW,
            xi.item.IRON_ARROW,
            xi.item.SILVER_ARROW,
            xi.item.OBSIDIAN_ARROW,
        },

        special =
        {
            xi.item.FANG_ARROW,
            xi.item.POISON_ARROW,
            xi.item.HORN_ARROW,
            xi.item.SLEEP_ARROW,
            xi.item.GOLD_ARROW,
            xi.item.SCORPION_ARROW,
            xi.item.FIRE_ARROW,
            xi.item.ICE_ARROW,
            xi.item.LIGHTNING_ARROW,
            xi.item.BODKIN_ARROW,
            xi.item.DEMON_ARROW,
            xi.item.MARID_ARROW,
            xi.item.KABURA_ARROW,
        },
    },

    [weaponType.CROSSBOW] =
    {
        plain =
        {
            xi.item.CROSSBOW_BOLT,
            xi.item.MYTHRIL_BOLT,
            xi.item.DARKSTEEL_BOLT,
        },

        special =
        {
            xi.item.BLIND_BOLT,
            xi.item.ACID_BOLT,
            xi.item.SLEEP_BOLT,
            xi.item.BLOODY_BOLT,
            xi.item.VENOM_BOLT,
            xi.item.HOLY_BOLT,
            xi.item.BLACK_BOLT,
        },
    },

    [weaponType.GUN] =
    {
        plain =
        {
            xi.item.BRONZE_BULLET,
            xi.item.TIN_BULLET,
            xi.item.COPPER_BULLET,
            xi.item.BULLET,
            xi.item.IRON_BULLET,
        },

        special =
        {
            xi.item.SPARTAN_BULLET,
            xi.item.PAKTONG_BULLET,
            xi.item.ELECTRUM_BULLET,
            xi.item.GOLD_BULLET,
            xi.item.PLATINUM_BULLET,
            xi.item.SILVER_BULLET,
        },
    },
}

-- What ninjas throw. All of them are plain kinds.
xi.roguelite.shurikens =
{
    xi.item.PEBBLE,
    xi.item.DART,
    xi.item.SHURIKEN,
    xi.item.JUJI_SHURIKEN,
    xi.item.MANJI_SHURIKEN,
    xi.item.FUMA_SHURIKEN,
    xi.item.KOGA_SHURIKEN,
}

-- Bards have all that their level allows, because each one is good for another song. A new one is put on, and later ones
-- in this list win.
xi.roguelite.instruments =
{
    xi.item.MAPLE_HARP,
    xi.item.FLUTE,
    xi.item.PICCOLO,
    xi.item.HARP,
    xi.item.MARYS_HORN,
    xi.item.GEMSHORN,
    xi.item.SIREN_FLUTE,
    xi.item.HORN,
    xi.item.ANGELS_FLUTE,
    xi.item.EBONY_HARP,
    xi.item.CORNETTE,
    xi.item.TRAVERSIERE,
    xi.item.ROYAL_SPEARMANS_HORN,
    xi.item.FAERIE_PICCOLO,
    xi.item.IRON_RAM_HORN,
}

xi.roguelite.shields =
{
    xi.item.MAPLE_SHIELD,
    xi.item.ELM_SHIELD,
    xi.item.MAHOGANY_SHIELD,
    xi.item.OAK_SHIELD,
    xi.item.LEATHER_SHIELD,
    xi.item.HOPLON,
    xi.item.TARIQAH,
}

-- Where two types share a skill
local typeOfStandOut =
{
    [xi.item.KRAKEN_CLUB] = weaponType.HAMMER,
    [xi.item.SHARK_GUN  ] = weaponType.GUN,
    [xi.item.TRUMP_GUN  ] = weaponType.GUN,
    [xi.item.MURDERER   ] = weaponType.GUN,
}

local typeOfSkill =
{
    [xi.skill.CLUB        ] = weaponType.WAND,
    [xi.skill.MARKSMANSHIP] = weaponType.CROSSBOW,
}

-- How much more damage they do because they strike more than once, on average
local manyStrikes =
{
    [xi.item.KRAKEN_CLUB    ] = 3,
    [xi.item.SOBORO_SUKEHIRO] = 1.7,
    [xi.item.JOYEUSE        ] = 1.45,
}

-- A companion only puts on an elemental staff that suits the spells of their job
local elementalStaffs =
{
    [xi.item.FIRE_STAFF    ] = {},
    [xi.item.ICE_STAFF     ] = { [xi.job.BLM] = 30, [xi.job.SCH] = 30 },
    [xi.item.WIND_STAFF    ] = {},
    [xi.item.EARTH_STAFF   ] = {},
    [xi.item.THUNDER_STAFF ] = { [xi.job.BLM] = 30, [xi.job.SCH] = 30 },
    [xi.item.WATER_STAFF   ] = {},
    [xi.item.LIGHT_STAFF   ] = { [xi.job.WHM] = 30, [xi.job.SCH] = 30 },
    [xi.item.DARK_STAFF    ] = {},
    [xi.item.VULCANS_STAFF ] = {},
    [xi.item.AQUILOS_STAFF ] = { [xi.job.BLM] = 45, [xi.job.SCH] = 45 },
    [xi.item.AUSTERS_STAFF ] = {},
    [xi.item.TERRAS_STAFF  ] = {},
    [xi.item.JUPITERS_STAFF] = { [xi.job.BLM] = 45, [xi.job.SCH] = 45 },
    [xi.item.NEPTUNES_STAFF] = {},
    [xi.item.APOLLOS_STAFF ] = { [xi.job.WHM] = 45, [xi.job.SCH] = 45 },
    [xi.item.PLUTOS_STAFF  ] = {},
}

-- Companions leave these to the player, because a hit wakes everyone up
local sleepAmmunition = { [xi.item.SLEEP_ARROW] = true, [xi.item.SLEEP_BOLT] = true }

local typeOfItem

-- The type of each weapon that a run can give
---@return table<integer, integer>
xi.roguelite.getTypeOfItem = function()
    if typeOfItem then
        return typeOfItem
    end

    typeOfItem = {}
    for kind, items in pairs(xi.roguelite.weapons) do
        typeOfSkill[skillOfType[kind]] = typeOfSkill[skillOfType[kind]] or kind
        for _, itemId in ipairs(items) do
            typeOfItem[itemId] = kind
        end
    end

    for _, lists in pairs(xi.roguelite.jobWeapons) do
        for kind, items in pairs(lists) do
            for _, itemId in ipairs(items) do
                typeOfItem[itemId] = kind
            end
        end
    end

    for _, lists in ipairs({ xi.roguelite.standOuts, xi.roguelite.jobStandOuts }) do
        for _, items in pairs(lists) do
            for _, itemId in ipairs(items) do
                typeOfItem[itemId] = typeOfStandOut[itemId] or typeOfSkill[GetReadOnlyItem(itemId):getSkillType()]
            end
        end
    end

    return typeOfItem
end

---@param itemId integer
---@return boolean
xi.roguelite.isShield = function(itemId)
    return utils.contains(itemId, xi.roguelite.shields)
end

-- What a member holds in a slot. Weapons that no run gives count as the type with the same skill that the job finds.
---@param member CBaseEntity
---@param slot xi.slot
---@return integer? type
xi.roguelite.getHeldType = function(member, slot)
    local item = member:getEquippedItem(slot)
    if not item then
        return nil
    end

    local kind = xi.roguelite.getTypeOfItem()[item:getID()]
    for _, other in ipairs(not kind and xi.roguelite.weaponTypesOfJob[member:getMainJob()] or {}) do
        if skillOfType[other] == item:getSkillType() then
            return other
        end
    end

    return kind
end

---@param kind integer
---@return xi.slot
xi.roguelite.getSlotOfType = function(kind)
    return xi.roguelite.ammunition[kind] and xi.slot.RANGED or xi.slot.MAIN
end

-- The type that a member uses most
---@param member CBaseEntity
---@return integer? type
xi.roguelite.getUsedType = function(member)
    local types = xi.roguelite.weaponTypesOfJob[member:getMainJob()]
    if not types then
        return nil
    end

    local held = xi.roguelite.getHeldType(member, xi.roguelite.getSlotOfType(types[1]))

    return utils.contains(held, types) and held or types[1]
end

-----------------------------------
-- Finding
-----------------------------------

---@param itemId integer
---@return integer level From which a party finds it
local function getFoundLevel(itemId)
    return xi.roguelite.foundFrom[itemId] or GetReadOnlyItem(itemId):getReqLvl()
end

-- The newest ones for the level of this member. More than one when they share a level.
---@param member CBaseEntity
---@param items integer[]
---@return integer[] items
---@return integer level
local function getNewest(member, items)
    local newest = {}
    local level  = 0
    for _, itemId in ipairs(items) do
        local itemLevel = getFoundLevel(itemId)
        if
            itemLevel >= level and
            itemLevel <= member:getMainLvl() and
            member:canEquipItem(itemId, true)
        then
            if itemLevel > level then
                newest = {}
                level  = itemLevel
            end

            table.insert(newest, itemId)
        end
    end

    return newest, level
end

---@param member CBaseEntity
---@param kind integer
---@return integer[]
local function getWeaponsOfType(member, kind)
    local items = { unpack(xi.roguelite.weapons[kind]) }
    for _, itemId in ipairs((xi.roguelite.jobWeapons[member:getMainJob()] or {})[kind] or {}) do
        table.insert(items, itemId)
    end

    return items
end

-- The level of the best weapon of a type that this member has, or could put on
local function getOwnedLevel(member, kind, known)
    local slot  = xi.roguelite.getSlotOfType(kind)
    local item  = member:getEquippedItem(slot)
    local level = item and xi.roguelite.getHeldType(member, slot) == kind and item:getReqLvl() or 0
    for _, entry in ipairs(known) do
        if entry.kind == kind and member:canEquipItem(entry.item, true) then
            level = math.max(level, entry.level)
        end
    end

    return level
end

-- One that is not there yet, if possible. isNewOnly leaves out what the party has.
local function pickItem(items, known, isNewOnly)
    local new = {}
    for _, itemId in ipairs(items) do
        local isKnown = false
        for _, entry in ipairs(known) do
            isKnown = isKnown or entry.item == itemId
        end

        if not isKnown then
            table.insert(new, itemId)
        end
    end

    local pool = (#new > 0 or isNewOnly) and new or items

    return pool[math.randomInt(1, math.max(1, #pool))]
end

-- Which enemies leave a jug: those of the same family as its pet
local jugFamilies =
{
    [xi.item.JUG_OF_HERBAL_BROTH]            = xi.mobFamily.SHEEP,
    [xi.item.JUG_OF_HUMUS]                   = xi.mobFamily.MANDRAGORA,
    [xi.item.JUG_OF_SEEDBED_SOIL]            = xi.mobFamily.FUNGUAR,
    [xi.item.JUG_OF_ALCHEMISTS_WATER]        = xi.mobFamily.MANDRAGORA,
    [xi.item.JUG_OF_FISH_BROTH]              = xi.mobFamily.CRAB,
    [xi.item.JUG_OF_FISH_OIL_BROTH]          = xi.mobFamily.CRAB,
    [xi.item.JUG_OF_GRASSHOPPER_BROTH]       = xi.mobFamily.FLYTRAP,
    [xi.item.JUG_OF_MEAT_BROTH]              = xi.mobFamily.TIGER,
    [xi.item.JUG_OF_BUG_BROTH]               = xi.mobFamily.FLY,
    [xi.item.JUG_OF_CARRION_BROTH]           = xi.mobFamily.LIZARD,
    [xi.item.JUG_OF_MOLE_BROTH]              = xi.mobFamily.EFT,
    [xi.item.JUG_OF_ANTICA_BROTH]            = xi.mobFamily.ANTLION,
    [xi.item.JUG_OF_TREE_SAP]                = xi.mobFamily.BEETLE,
    [xi.item.JUG_OF_BLOOD_BROTH]             = xi.mobFamily.DIREMITE,
    [xi.item.JUG_OF_FAMOUS_CARROT_BROTH]     = xi.mobFamily.RABBIT,
    [xi.item.JUG_OF_SINGING_HERBAL_BROTH]    = xi.mobFamily.SHEEP,
    [xi.item.JUG_OF_RICH_HUMUS]              = xi.mobFamily.MANDRAGORA,
    [xi.item.JUG_OF_WARM_MEAT_BROTH]         = xi.mobFamily.TIGER,
    [xi.item.JUG_OF_COLD_CARRION_BROTH]      = xi.mobFamily.LIZARD,
    [xi.item.JUG_OF_NOISY_GRASSHOPPER_BROTH] = xi.mobFamily.FLYTRAP,
    [xi.item.JUG_OF_QUADAV_BUG_BROTH]        = xi.mobFamily.FLY,
    [xi.item.JUG_OF_LIVELY_MOLE_BROTH]       = xi.mobFamily.EFT,
    [xi.item.JUG_OF_CLEAR_BLOOD_BROTH]       = xi.mobFamily.DIREMITE,
    [xi.item.JUG_OF_FRAGRANT_ANTICA_BROTH]   = xi.mobFamily.ANTLION,
    [xi.item.JUG_OF_SCARLET_SAP]             = xi.mobFamily.BEETLE,
    [xi.item.JUG_OF_SUN_WATER]               = xi.mobFamily.SABOTENDER,
}

---@param itemId integer
---@return table? jug From the beastmaster's list
xi.roguelite.getJug = function(itemId)
    for _, jug in ipairs(xi.job_utils.beastmaster.jugs) do
        if jug.item == itemId then
            return jug
        end
    end
end

-- The level of its pet decides. Among pets of the same level the later jug is better.
---@param member CBaseEntity
---@param itemId integer
---@return number
xi.roguelite.getJugWorth = function(member, itemId)
    local jug = xi.roguelite.getJug(itemId)

    return jug and math.min(member:getMainLvl(), jug.petMaxLevel) * 100 + jug.level or 0
end

-- The newest one for this level, as long as its pet still grows with its owner
---@param member CBaseEntity
---@param known table[]
---@param family xi.mobFamily? Only jugs for pets of this family
local function rollJug(member, known, family)
    local growing = {}
    for _, jug in ipairs(xi.job_utils.beastmaster.jugs) do
        if
            jug.petMaxLevel >= member:getMainLvl() and
            jug.item ~= xi.item.JUG_OF_CARROT_BROTH and -- Everyone starts with it
            (not family or jugFamilies[jug.item] == family)
        then
            table.insert(growing, jug.item)
        end
    end

    local jug = xi.roguelite.getJug(pickItem(getNewest(member, growing), known, true))
    if not jug then
        return nil
    end

    return
    {
        item     = jug.item,
        slot     = xi.slot.AMMO,
        level    = jug.level,
        augments = {},
        text     = string.format('Calls a pet that grows up to level %d, never runs out', jug.petMaxLevel),
        note     = string.format('Its pet grows up to level %d. Never runs out', jug.petMaxLevel),
        rated    = {},
        name     = xi.roguelite.getItemName(jug.item),
    }
end

-- What an enemy of this family leaves for a beastmaster
---@param members CBaseEntity[]
---@param known table[]
---@param family xi.mobFamily
---@return table? entry
xi.roguelite.rollFamilyJug = function(members, known, family)
    for _, member in ipairs(members) do
        if member:getMainJob() == xi.job.BST then
            return rollJug(member, known, family)
        end
    end
end

-- The newest ammunition for this level and the weapon that this member holds, or a jug for a beastmaster. Nothing if the
-- party has it.
---@param member CBaseEntity
---@param known table[] What the party has, and what is in the chests
---@return table? entry For run.found
xi.roguelite.rollAmmunition = function(member, known)
    if member:getMainJob() == xi.job.BST then
        return rollJug(member, known)
    end

    local lists  = xi.roguelite.ammunition[xi.roguelite.getHeldType(member, xi.slot.RANGED)]
    local itemId = pickItem(getNewest(member, lists and lists.special or {}), known, true)
    if not itemId then
        return nil
    end

    return
    {
        item     = itemId,
        slot     = xi.slot.AMMO,
        level    = GetReadOnlyItem(itemId):getReqLvl(),
        augments = {},
        text     = string.format('DMG:%d, never runs out', GetReadOnlyItem(itemId):getDamage()),
        note     = 'Never runs out',
        rated    = {},
        name     = xi.roguelite.getItemName(itemId),
    }
end

local function rollStandOut(member, kind, known)
    local skill = skillOfType[kind]
    local items = { unpack(xi.roguelite.standOuts[skill]) }
    for _, itemId in ipairs(xi.roguelite.jobStandOuts[member:getMainJob()] or {}) do
        if GetReadOnlyItem(itemId):getSkillType() == skill then
            table.insert(items, itemId)
        end
    end

    return pickItem(getNewest(member, items), known, true)
end

-- A weapon for this member. The type is the one that they use, or at times another one of their job.
---@param member CBaseEntity
---@param known table[] What the party has, and what is in the chests
---@param isOrdinary boolean Without stand-outs and ammunition
---@param kind integer? The type, or it is random
---@return table? entry For run.found
xi.roguelite.rollWeaponFor = function(member, known, isOrdinary, kind)
    local used = xi.roguelite.getUsedType(member)
    if not used then
        return nil
    end

    if
        not isOrdinary and
        (xi.roguelite.ammunition[used] or member:getMainJob() == xi.job.BST) and
        math.randomInt(1, 100) <= xi.roguelite.ammoOdds
    then
        local ammunition = xi.roguelite.rollAmmunition(member, known)
        if ammunition then
            return ammunition
        end
    end

    if not kind then
        local others = {}
        for _, other in ipairs(xi.roguelite.weaponTypesOfJob[member:getMainJob()]) do
            if
                other ~= used and
                #getNewest(member, getWeaponsOfType(member, other)) > 0
            then
                table.insert(others, other)
            end
        end

        local isSame = #others == 0 or math.randomInt(1, 100) <= xi.roguelite.sameTypeOdds
        kind         = isSame and used or others[math.randomInt(1, #others)]
    end

    local isStandOut = not isOrdinary and math.randomInt(1, 100) <= xi.roguelite.standOutChance
    local itemId     = isStandOut and rollStandOut(member, kind, known) or nil
    isStandOut       = itemId ~= nil
    itemId           = itemId or pickItem(getNewest(member, getWeaponsOfType(member, kind)), known)
    if not itemId then
        return nil
    end

    kind = xi.roguelite.getTypeOfItem()[itemId]

    local entry =
    {
        item       = itemId,
        slot       = xi.roguelite.getSlotOfType(kind),
        kind       = kind,
        level      = getFoundLevel(itemId),
        isStandOut = isStandOut,
        stats      = xi.roguelite.describeWeapon(itemId),
        rated      = {},
        name       = xi.roguelite.getItemName(itemId),
    }

    entry.augments = xi.roguelite.rollWeaponAugments(member, entry)

    return entry
end

-- A weapon for the member with the oldest one, as long as there is something newer for them
---@param members CBaseEntity[]
---@param known table[] What the party has, and what is in the chests
---@param isOrdinary boolean Without stand-outs and ammunition
---@return table? entry For run.found
xi.roguelite.rollWeapon = function(members, known, isOrdinary)
    local order = {}
    for i, member in ipairs(members) do
        local used = xi.roguelite.getUsedType(member)
        if used then
            local _, newest = getNewest(member, getWeaponsOfType(member, used))
            local owned     = getOwnedLevel(member, used, known)
            table.insert(order, { member = member, hasNewer = newest > owned, owned = owned, tie = math.randomInt(1, 100) * 10 + i })
        end
    end

    table.sort(order, function(a, b)
        if a.hasNewer ~= b.hasNewer then
            return a.hasNewer
        elseif a.owned ~= b.owned then
            return a.owned < b.owned
        end

        return a.tie < b.tie
    end)

    for _, place in ipairs(order) do
        local entry = xi.roguelite.rollWeaponFor(place.member, known, isOrdinary)
        if entry then
            return entry
        end
    end
end

-- The newest shield for this member
---@param member CBaseEntity
---@return integer? itemId
---@return integer level
xi.roguelite.getNewestShield = function(member)
    local items, level = getNewest(member, xi.roguelite.shields)
    local canUse       = utils.contains(member:getMainJob(), { xi.job.WAR, xi.job.WHM, xi.job.RDM, xi.job.PLD, xi.job.BST })

    return canUse and items[1] or nil, level
end

-----------------------------------
-- What it is worth, and what is told about it
-----------------------------------

---@param itemId integer
---@return string
xi.roguelite.describeWeapon = function(itemId)
    local item  = GetReadOnlyItem(itemId)
    local stats = xi.roguelite.describeAccessory(itemId)

    return string.format('DMG:%d, Delay:%d%s%s', item:getDamage(), item:getDelay(), stats ~= '' and ', ' or '', stats)
end

-- How good it is for a companion compared to another one of the same type. It means nothing beside other types.
---@param job xi.job
---@param itemId integer
---@param augments { name: string, value: integer }[]
---@return number
xi.roguelite.getWeaponWorth = function(job, itemId, augments)
    local item   = GetReadOnlyItem(itemId)
    local kind   = xi.roguelite.getTypeOfItem()[itemId]
    local worth  = xi.roguelite.getAccessoryWorth(job, itemId)
    local damage = item:getDamage()
    local delay  = item:getDelay()
    local staff  = elementalStaffs[itemId]
    local useful = xi.roguelite.getUsefulAugments(job)
    if staff then
        worth = worth + (staff[job] or -1000)
    end

    for _, entry in ipairs(augments) do
        local isUseless = xi.roguelite.isPlainStat(entry.name) and not useful[entry.name]
        if entry.name == 'DAMAGE' or entry.name == 'RANGED_DAMAGE' then
            damage = damage + entry.value
        elseif entry.name == 'DELAY' then
            delay = delay * (100 - entry.value) / 100
        elseif not isUseless then
            worth = worth + xi.roguelite.augments[entry.name].worth * entry.value
        end
    end

    -- Those who cast don't care how hard it hits
    if magicTypes[kind] or delay == 0 then
        return worth
    end

    -- Bare hands do damage as well
    local own = kind == weaponType.HAND_TO_HAND and 10 or 0

    return worth + 2400 * (damage + own) / delay * (manyStrikes[itemId] or 1)
end

-- Better kinds do more damage, and special ones also do something else
---@param itemId integer
---@return number
xi.roguelite.getAmmunitionWorth = function(itemId)
    if sleepAmmunition[itemId] then
        return -1
    end

    if itemId == 0 then
        return 0
    end

    local worth = GetReadOnlyItem(itemId):getDamage()
    for _, lists in pairs(xi.roguelite.ammunition) do
        if utils.contains(itemId, lists.special) then
            return worth + 5
        end
    end

    return worth
end

-- Whether a companion looks at it now. They only change to a weapon of the same type by themselves.
---@param member CBaseEntity
---@param entry table From run.found
---@return boolean
xi.roguelite.suitsWeapons = function(member, entry)
    if entry.kind then
        return xi.roguelite.getHeldType(member, entry.slot) == entry.kind
    elseif xi.roguelite.getJug(entry.item) then
        return member:getMainJob() == xi.job.BST
    elseif entry.slot == xi.slot.AMMO then
        local lists = xi.roguelite.ammunition[xi.roguelite.getHeldType(member, xi.slot.RANGED)]

        return lists ~= nil and utils.contains(entry.item, lists.special)
    elseif entry.slot == xi.slot.SUB then
        local main = member:getEquippedItem(xi.slot.MAIN)

        return main == nil or not (main:isTwoHanded() or main:isHandToHand())
    end

    return true
end

-- The player hears of new ammunition and jugs, and puts them on themself. A companion does it at once.
---@param member CBaseEntity
---@param itemId integer
---@return boolean mayWear
local function givePlainAmmunition(member, itemId)
    local isNew = not member:hasItem(itemId, xi.inv.INVENTORY)
    if not xi.roguelite.giveAccessory(member, itemId) then
        return false
    end

    if member:isCompanion() then
        return true
    end

    if isNew then
        member:messageSpecial(zones[member:getZoneID()].text.ITEM_OBTAINED, itemId)
        member:printToPlayer(string.format('%s is in your bag. It suits your level, and it is never used up. Put it on in the equipment menu.', xi.roguelite.getItemName(itemId)), xi.msg.channel.SYSTEM_3)
    end

    return false
end

-- A beastmaster is never without a jug, or with one whose pet stopped growing. Pet food can stay on.
---@param member CBaseEntity
xi.roguelite.updateJug = function(member)
    local worn = member:getEquipID(xi.slot.AMMO)
    local jug  = xi.roguelite.getJug(worn)
    if
        member:isEngaged() or
        member:isDead() or
        (worn ~= 0 and not jug) or
        (jug and jug.petMaxLevel >= member:getMainLvl())
    then
        return
    end

    for _, plain in ipairs(xi.job_utils.beastmaster.jugs) do
        if
            plain.petMaxLevel >= member:getMainLvl() and
            member:canEquipItem(plain.item, true)
        then
            if givePlainAmmunition(member, plain.item) then
                member:equipItem(plain.item, xi.inv.INVENTORY, xi.slot.AMMO)
            end

            return
        end
    end
end

-- Whoever shoots always has the plain kind for their level and for what they hold. The player chooses what to put on, and
-- a companion keeps on what was found until the plain kind is better.
---@param member CBaseEntity
xi.roguelite.updateAmmunition = function(member)
    if member:getMainJob() == xi.job.BST then
        xi.roguelite.updateJug(member)
        return
    end

    local lists = xi.roguelite.ammunition[xi.roguelite.getHeldType(member, xi.slot.RANGED)]
    local kinds = member:getMainJob() == xi.job.NIN and xi.roguelite.shurikens or (lists or {}).plain
    local plain = kinds and getNewest(member, kinds)[1]
    local worn  = member:getEquipID(xi.slot.AMMO)
    local isTidy = plain and member:getLocalVar(tidyVar) == plain and member:hasItem(plain, xi.inv.INVENTORY)
    if
        not plain or
        (isTidy and (plain == worn or not member:isCompanion())) or
        member:isEngaged() or
        member:isDead()
    then
        return
    end

    local mayWear = givePlainAmmunition(member, plain)
    if not member:hasItem(plain, xi.inv.INVENTORY) then
        return
    end

    local isWorse   = xi.roguelite.getAmmunitionWorth(worn) < xi.roguelite.getAmmunitionWorth(plain)
    local isSpecial = lists and utils.contains(worn, lists.special)
    if mayWear and (not isSpecial or isWorse) then
        xi.roguelite.takeFound(member, xi.slot.AMMO)
        member:equipItem(plain, xi.inv.INVENTORY, xi.slot.AMMO)
    end

    local old = { xi.roguelite.shurikens }
    for _, others in pairs(xi.roguelite.ammunition) do
        table.insert(old, others.plain)
    end

    -- What the player still wears is taken once they change it
    worn         = member:getEquipID(xi.slot.AMMO)
    local tidied = plain
    for _, items in ipairs(old) do
        for _, itemId in ipairs(items) do
            if itemId ~= plain and itemId == worn then
                tidied = 0
            elseif itemId ~= plain then
                xi.roguelite.takeAccessory(member, itemId)
            end
        end
    end

    member:setLocalVar(tidyVar, tidied)
end

---@param member CBaseEntity
xi.roguelite.updateInstruments = function(member)
    if
        member:getMainJob() ~= xi.job.BRD or
        member:isEngaged() or
        member:isDead()
    then
        return
    end

    local worn = member:getEquipID(xi.slot.RANGED)
    local new
    for _, itemId in ipairs(xi.roguelite.instruments) do
        if itemId == worn then
            new = nil -- The ones before it are not better
        elseif
            member:canEquipItem(itemId, true) and
            not member:hasItem(itemId, xi.inv.INVENTORY) and
            xi.roguelite.giveAccessory(member, itemId)
        then
            new = itemId
        end
    end

    if new then
        member:equipItem(new, xi.inv.INVENTORY, xi.slot.RANGED)
    end
end
