-----------------------------------
-- Roguelite rooms: where each room of a run is, what is in it and what it pays
-- The run itself is in scripts/globals/roguelite.lua
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

---@enum xi.roguelite.roomType
xi.roguelite.roomType =
{
    SMALL     = 1, -- Defeat everyone
    OPEN      = 2, -- One main objective, and optional ones
    MINI_BOSS = 3, -- Defeat the boss
}

local roomType = xi.roguelite.roomType

-- Rooms in order. points are job points for each job in the party, optional is for each side objective.
-- levels is what ordinary enemies have. Clearing the room gives exp (sideExp for a side objective), and brings everyone to levelAfter who is still
-- below. enemies is how many have to fall in a small room, some more are there. mainDamage is in percent.
-- enemyDamage is how hard enemies hit and cast, in percent of what they would in the original game.
-- Small rooms have packs of packSize. enemyHP and enemyAttack are in percent. Enemies live long enough for a skillchain,
-- and hit less hard in return. calm enemies don't attack first.
-- hard adds the harder enemies of a small room.
xi.roguelite.rooms =
{
    { type = roomType.SMALL,     levels = {  1,  2 }, enemyDamage = 50, enemies = 6,  points = 20, optional = 0,  merits = 5,  exp = 300, levelAfter = 3,  packSize = 1, enemyHP = 85, enemyAttack = -20, calm = true },
    { type = roomType.SMALL,     levels = {  3,  5 }, enemyDamage = 65, enemies = 7,  points = 22, optional = 0,  merits = 6,  exp = 1500, levelAfter = 7,  packSize = 2, enemyHP = 160, enemyAttack = -30 },
    { type = roomType.OPEN,      levels = {  6,  8 }, enemyDamage = 70, enemies = 50, points = 48, optional = 16, merits = 12, exp = 2500, levelAfter = 9, mainLevel = 10, mainHP = 450, mainDamage = 78, sideLevels = { 8, 9 }, sideHP = 280, sideExp = 1000 },
    { type = roomType.SMALL,     levels = { 10, 12 }, enemyDamage = 68, enemies = 8,  points = 26, optional = 0,  merits = 7,  exp = 2800, levelAfter = 13, packSize = 2, enemyHP = 115, enemyAttack = -30, hard = true },
    { type = roomType.MINI_BOSS, levels = { 15, 15 }, enemyDamage = 58, enemies = 0,  points = 84, optional = 0,  merits = 21, exp = 1500, levelAfter = 13, bossHP = 800 },
}

xi.roguelite.pointsPerKill   = 1
xi.roguelite.spareEnemies    = 2 -- In small rooms, so that nobody has to search for the last ones
xi.roguelite.enemyExp        = 150 -- More EXP from each enemy, in percent
xi.roguelite.expPerRoom      = 3 -- More EXP for each cleared room, in percent
xi.roguelite.sideChestChance = 15 -- Of a boon chest for each side objective, in percent
xi.roguelite.victoryMusic    = 108 -- Vana'diel March, during the results of a completed run
xi.roguelite.bossHPPerExtra  = 0.25 -- For each party member beyond three

-- In the gear chest of a room
xi.roguelite.armorPerChest       = 1
xi.roguelite.weaponsPerChest     = 1
xi.roguelite.accessoriesPerChest = 1

-- Enemies are names from the mobs.yaml of the zone, or from another one with zone and template. They can have any level.
-- hp is for those that have far more than others of their level, in percent.
xi.roguelite.areas =
{
    -- Each is used once in a run. instance is a private copy of the zone without its own enemies.
    -- map is given to the player. blocked lists passages out of the room as x, z and radius. Whoever enters one is put back.
    -- bottom is the height below which nobody can get back up. Whoever falls that deep is put back at the entrance.
    -- secrets are places for a hidden chest.
    [roomType.SMALL] =
    {
        {
            zone    = xi.zone.MIDDLE_DELKFUTTS_TOWER,
            map     = xi.keyItem.MAP_OF_DELKFUTTS_TOWER,
            start   = { -420, -128, 100, 64 },
            spots   = { { -460, -128, 20 }, { -384, -128, 20 }, { -420, -128, -15 } },
            secrets = { { -442, -127.6, 11 }, { -399, -128, 12 }, { -436, -128, 50 }, { -399, -128, 52 } },
            easy    = { 'Goblin_Pathfinder', 'Goblin_Furrier', 'Goblin_Smithy', 'Goblin_Shaman' },
            hard    = { 'Gigas_Jailer', 'Gigas_Wallwatcher', 'Gigas_Quarrier', 'Gigas_Kettlemaster', 'Jagd_Doll' },
            blocked = { { -439, 101, 5 }, { -469, 21, 5 }, { -455, -8, 5 } },
        },
        {
            zone     = xi.zone.PERIQIA,
            map      = xi.keyItem.MAP_OF_PERIQIA,
            instance = 'roguelite_room',
            spots    = { { -322, -16.5, 380 }, { -330, -16, 340 }, { -372, -16, 300 } },
            secrets  = { { -298, -15.9, 431 }, { -261, -16.4, 435 }, { -247, -16, 418 }, { -284, -16.1, 343 }, { -292, -16.5, 380 } },
            easy     = { 'Periqia_Pugil', 'Arrapago_Crab', 'Qiqirn_Miner' },
            hard     = { 'Wight_war', 'Draconic_Draugar', 'Merrow_Shadowdancer', 'Lamia_No14', { template = 'Qutrub_drk', hp = 12 } },
        },
        {
            zone     = xi.zone.LEUJAOAM_SANCTUM,
            map      = xi.keyItem.MAP_OF_LEUJAOAM_SANCTUM,
            instance = 'roguelite_room',
            bottom   = -20,
            spots    = { { -378, -28, 178 }, { -434, -24.5, 237 }, { -372, -28, 219 } },
            secrets  = { { -456, -28.8, 143 }, { -342, -27.9, 179 }, { -311, -27.9, 160 }, { -327, -28.4, 244 }, { -308, -30, 247 } },
            hard     = { 'Imp', 'Frozen_Bones', 'Gelid_Bhoot', 'Kudagitsune' },

            -- Its worms can't walk, and sit where nobody can reach them
            easy =
            {
                'Coney',
                'Qiqirn_Miner',
                { zone = xi.zone.ZERUHN_MINES, template = 'Ding_Bats'  },
                { zone = xi.zone.ZERUHN_MINES, template = 'River_Crab' },
            },
        },
    },

    [roomType.OPEN] =
    {
        {
            zone = xi.zone.LA_THEINE_PLATEAU,

            easy =
            {
                'Steppe_Hare', 'Strolling_Sapling_LTP_KH', 'Rock_Eater', 'Mad_Sheep', 'Huge_Wasp', 'Akbaba_LTP',
                'Orcish_Fodder', 'Orcish_Grappler', 'Orcish_Mesmerizer', 'Goblin_Thug', 'Goblin_Weaver',
            },

            -- The player starts at one, and the main objective is near another
            entrances =
            {
                { start = { -559.978, -3.098, 680.592, 64 },  objective = { -613, 1.0, 465 }   }, -- West Ronfaure
                { start = { 159.989, 28.406, -760.190, 192 }, objective = { 209, 30.1, -513 }  }, -- Valkurm Dunes
                { start = { 795.118, 28.221, -39.978, 128 },  objective = { 656, 21.6, -110 }  }, -- Jugner Forest
            },

            -- Places for optional objectives and wandering enemies
            spots =
            {
                { -221, -8.1, -35  }, { -267, -11.0, -19 }, { -69, 17.2, 167  }, { -27, 16.3, 143  }, { 27, 20.6, 93    },
                { 89, 14.0, 169    }, { -65, 0.8, -139   }, { -36, 7.0, -188  }, { 137, 8.9, -243  }, { 17, 7.4, -151   },
                { 191, 15.6, 93    }, { 331, 24.0, 29    }, { 579, 21.9, 13   }, { 271, 23.8, 69   }, { 431, 24.0, -129 },
                { 527, 22.7, -163  }, { 571, 24.7, 95    }, { -277, 8.0, 239  }, { -213, 6.0, 381  }, { -167, 8.1, 239  },
                { -6, 18.2, 230    }, { 77, 16.0, 277    }, { -477, -2.7, 383 }, { -481, -8.0, 201 }, { -563, 0.8, 375  },
                { -111, 25.8, -403 }, { 0, 9.9, -248     }, { 475, 24.0, 80   }, { 485, 25.1, -433 }, { -77, 25.1, -367 },
                { 11, 22.9, -513   }, { -27, 21.6, -461  }, { 435, 24.9, -549 }, { 309, 24.3, -523 }, { 335, 24.8, -437 },
                { -313, -6.6, 57   }, { -552, -16.5, 165 }, { -593, -15.9, 33 }, { -493, -1.2, -175 },
            },
        },
    },

    -- One at random. The boss waits until someone attacks it.
    [roomType.MINI_BOSS] =
    {
        { zone = xi.zone.HORLAIS_PEAK,      start = { -316, 113, -103, 128 }, spots = { { -396.2, 94.7, -64.3, 46 }   } },
        { zone = xi.zone.BALGAS_DAIS,       start = { -139, 56, -141, 64 },   spots = { { -139, 56, -224.2, 192 }     } },
        { zone = xi.zone.WAUGHROON_SHRINE,  start = { -262, 60, -140, 0 },    spots = { { -177.4, 59.7, -142, 128 }   } },
        { zone = xi.zone.SPIRE_OF_VAHZL,    start = { -240, 58, 36, 64 },     spots = { { -240, 60.75, 0, 187 }       } },
        { zone = xi.zone.BEARCLAW_PINNACLE, start = { -440, 0, 836, 192 },    spots = { { -460, 0, 903, 64 }          } },
    },
}

-- Main and side objectives of open areas, each at most once in a room
xi.roguelite.notorious =
{
    { zone = xi.zone.WEST_RONFAURE,     template = 'Jaggedy-Eared_Jack' },
    { zone = xi.zone.WEST_SARUTABARUTA, template = 'Tom_Tit_Tat' },
    { zone = xi.zone.NORTH_GUSTABERG,   template = 'Stinging_Sophie' },
    { zone = xi.zone.EAST_SARUTABARUTA, template = 'Spiny_Spipi' },
    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Bubbly_Bernie' },
    { zone = xi.zone.EAST_RONFAURE,     template = 'Swamfisk' },
    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Leaping_Lizzy' },
    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Carnero' },
    { zone = xi.zone.EAST_RONFAURE,     template = 'Rambukk' },
    { zone = xi.zone.LA_THEINE_PLATEAU, template = 'Nihniknoovi' },
    { zone = xi.zone.GIDDEUS,           template = 'Juu_Duzu_the_Whirlwind' },
}

-- Maat takes the job of the player. For those he has no version of, he takes any of these.
xi.roguelite.maats =
{
    [xi.job.WAR] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_war' },
    [xi.job.MNK] = { zone = xi.zone.BALGAS_DAIS,        template = 'Maat_mnk' },
    [xi.job.WHM] = { zone = xi.zone.BALGAS_DAIS,        template = 'Maat_whm' },
    [xi.job.BLM] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_blm' },
    [xi.job.RDM] = { zone = xi.zone.WAUGHROON_SHRINE,   template = 'Maat_rdm' },
    [xi.job.THF] = { zone = xi.zone.WAUGHROON_SHRINE,   template = 'Maat_thf' },
    [xi.job.PLD] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_pld' },
    [xi.job.DRK] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_drk' },
    [xi.job.BRD] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_brd' },
    [xi.job.RNG] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_rng' },
    [xi.job.SAM] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_sam' },
    [xi.job.NIN] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_nin' },
    [xi.job.DRG] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_drg' },
}

-- The avatars of the Trial Size quests. bigAttack is used once at around half HP.
xi.roguelite.avatars =
{
    { zone = xi.zone.CLOISTER_OF_FLAMES,  template = 'Ifrit_Prime_TSTBF',     name = 'Ifrit',     bigAttack = xi.mobSkill.INFERNO_1,       element = xi.element.FIRE,    absorb = xi.mod.FIRE_ABSORB  },
    { zone = xi.zone.CLOISTER_OF_FROST,   template = 'Shiva_Prime_TSTBI',     name = 'Shiva',     bigAttack = xi.mobSkill.DIAMOND_DUST_1,  element = xi.element.ICE,     absorb = xi.mod.ICE_ABSORB   },
    { zone = xi.zone.CLOISTER_OF_GALES,   template = 'Garuda_Prime_TSTBW',    name = 'Garuda',    bigAttack = xi.mobSkill.AERIAL_BLAST_1,  element = xi.element.WIND,    absorb = xi.mod.WIND_ABSORB  },
    { zone = xi.zone.CLOISTER_OF_TREMORS, template = 'Titan_Prime_TSTBE',     name = 'Titan',     bigAttack = xi.mobSkill.EARTHEN_FURY_1,  element = xi.element.EARTH,   absorb = xi.mod.EARTH_ABSORB },
    { zone = xi.zone.CLOISTER_OF_STORMS,  template = 'Ramuh_Prime_TSTBL',     name = 'Ramuh',     bigAttack = xi.mobSkill.JUDGMENT_BOLT_1, element = xi.element.THUNDER, absorb = xi.mod.LTNG_ABSORB  },
    { zone = xi.zone.CLOISTER_OF_TIDES,   template = 'Leviathan_Prime_TSTBW', name = 'Leviathan', bigAttack = xi.mobSkill.TIDAL_WAVE_1,    element = xi.element.WATER,   absorb = xi.mod.WATER_ABSORB },
}

-- What a purchased merit upgrade does to everyone in the party, for each rank.
-- Ids are those in data/roguelite/rules.json. Upgrades that aren't here do nothing yet.
xi.roguelite.upgradeMods =
{
    max_hp                  = { xi.mod.HP,                   10 },
    max_mp                  = { xi.mod.MP,                   10 },
    str                     = { xi.mod.STR,                  1  },
    dex                     = { xi.mod.DEX,                  1  },
    vit                     = { xi.mod.VIT,                  1  },
    agi                     = { xi.mod.AGI,                  1  },
    int                     = { xi.mod.INT,                  1  },
    mnd                     = { xi.mod.MND,                  1  },
    chr                     = { xi.mod.CHR,                  1  },
    critical_hit_rate       = { xi.mod.CRITHITRATE,          1  },
    enemy_critical_hit_rate = { xi.mod.CRITICAL_HIT_EVASION, 1  },
    spell_interruption_rate = { xi.mod.SPELLINTERRUPT,       2  },
    exp                     = { xi.mod.EXP_BONUS,            3  },
}
