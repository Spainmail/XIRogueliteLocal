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
    BOSS      = 4, -- The same with the boss of the chapter
}

local roomType = xi.roguelite.roomType

-- Rooms in order. points are job points for each job in the party, optional is for each side objective.
-- levels is what ordinary enemies have. Clearing the room gives exp (sideExp for a side objective), and brings everyone to levelAfter who is still
-- below. enemies is how many have to fall in a small room, some more are there. mainDamage is in percent.
-- enemyDamage is how hard enemies hit and cast, in percent of what they would in the original game.
-- Small rooms have packs of packSize. enemyHP and enemyAttack are in percent. Enemies live long enough for a skillchain,
-- and hit less hard in return. calm enemies don't attack first.
-- outpostDamage is what the attackers of an outpost do, in percent of other enemies.
-- hard adds the harder enemies of an area. notorious is which list of the area the objectives come from.
xi.roguelite.rooms =
{
    { type = roomType.SMALL,     levels = {  1,  2 }, enemyDamage = 100, enemies = 6,  points = 20, optional = 0,  merits = 5,  exp = 300, levelAfter = 3,  packSize = 1, calm = true },
    { type = roomType.SMALL,     levels = {  3,  5 }, enemyDamage = 100, enemies = 7,  points = 22, optional = 0,  merits = 6,  exp = 1500, levelAfter = 7,  packSize = 2, enemyHP = 160, enemyAttack = -15 },
    { type = roomType.OPEN,      levels = {  6,  8 }, enemyDamage = 80, enemies = 50, points = 48, optional = 16, merits = 12, exp = 2500, levelAfter = 9, mainLevel = 10, mainHP = 450, mainDamage = 78, sideLevels = { 8, 9 }, sideHP = 280, sideExp = 1000, outpostDamage = 90, notorious = 1 },
    { type = roomType.SMALL,     levels = { 10, 12 }, enemyDamage = 100, enemies = 8,  points = 26, optional = 0,  merits = 7,  exp = 2800, levelAfter = 13, packSize = 2, enemyHP = 115, enemyAttack = -5, hard = true },
    { type = roomType.MINI_BOSS, levels = { 15, 15 }, enemyDamage = 68, enemies = 0,  points = 84, optional = 0,  merits = 21, exp = 1500, levelAfter = 15, bossHP = 800 },
    { type = roomType.OPEN,      levels = { 14, 16 }, enemyDamage = 80, enemies = 50, points = 60, optional = 20, merits = 15, exp = 4200, levelAfter = 18, mainLevel = 18, mainHP = 1000, mainDamage = 78, sideLevels = { 16, 17 }, sideHP = 620, sideExp = 1700, outpostDamage = 75, notorious = 2 },
    { type = roomType.SMALL,     levels = { 18, 20 }, enemyDamage = 100, enemies = 10, points = 32, optional = 0,  merits = 8,  exp = 4300, levelAfter = 21, packSize = 2, enemyHP = 115, enemyAttack = -5, hard = true },
    { type = roomType.MINI_BOSS, levels = { 23, 23 }, enemyDamage = 50, enemies = 0,  points = 102, optional = 0, merits = 26, exp = 3400, levelAfter = 24, bossHP = 1300 },
    { type = roomType.OPEN,      levels = { 23, 26 }, enemyDamage = 105, enemies = 50, points = 72, optional = 24, merits = 18, exp = 5800, levelAfter = 27, mainLevel = 28, mainHP = 3000, mainDamage = 120, sideLevels = { 25, 26 }, sideHP = 1500, sideExp = 2300, outpostDamage = 55, notorious = 3, hard = true },
    { type = roomType.BOSS,      levels = { 31, 31 }, enemyDamage = 38, enemies = 0,  points = 190, optional = 0, merits = 76, exp = 5000, levelAfter = 30, bossHP = 4000, hpPerExtra = 0 },
}

xi.roguelite.firstWinMerits  = 50 -- Once for each account
-- How long a zone may take for the speed bonus, in seconds. Small zones get more for each enemy that has to fall.
-- What is left when the main objective is done adds as many percent to the job points, but not more than mostBonus.
-- clockShare is the part of the time that the objective "Beat the clock" allows.
xi.roguelite.zoneTime =
{
    base       = { [roomType.SMALL] = 120, [roomType.OPEN] = 1200, [roomType.MINI_BOSS] = 300, [roomType.BOSS] = 480 },
    perEnemy   = 30,
    mostBonus  = 50,
    clockShare = 2 / 3,
}

xi.roguelite.pointsPerKill   = 1
xi.roguelite.smallSpots      = 3
xi.roguelite.startDistance   = 40 -- From the start of a room to its enemies, and to the hidden chest of a small one
xi.roguelite.spareEnemies    = 2 -- In small rooms, so that nobody has to search for the last ones
xi.roguelite.enemyExp        = 150 -- More EXP from each enemy, in percent
xi.roguelite.expPerRoom      = 3 -- More EXP for each cleared room, in percent
xi.roguelite.sideChestChance = 15 -- Of a boon chest for each side objective, in percent
xi.roguelite.victoryMusic    = 108 -- Vana'diel March, during the results of a completed run
xi.roguelite.bossHPPerExtra  = 0.15 -- For each party member beyond three

-- In the gear chest of a room
xi.roguelite.armorPerChest       = 1
xi.roguelite.weaponsPerChest     = 1
xi.roguelite.accessoriesPerChest = 1

-- Enemies are names from the mobs.yaml of the zone, or from another one with zone and template. They can have any level.
xi.roguelite.areas =
{
    -- Each is used once in a run. instance is a private copy of the zone without its own enemies.
    -- map is given to the player. blocked lists passages out of the room as x, z and radius. Whoever enters one is put back.
    -- After that come the height and rotation of the statues in it.
    -- bottom is the height below which nobody can get back up. Whoever falls that deep is put back at the entrance.
    -- secrets are places for a hidden chest.
    -- boss is the only one who waits in an arena. radius is how far from it the player can go, where there are no walls.
    -- music is for fights, in towns, which have none.
    -- A small room starts at one of starts. Its enemies are at smallSpots of the spots. Neither they nor the chest are near the start.
    -- enemies takes the place of the number for the room. wilds are more places for them, but not for objectives.
    -- raiders guard captives and attack outposts in an open area.
    -- notorious are the main and side objectives of an open area, each at most once in a room. Early rooms use the first list.
    -- loners are never two at the same spot. There have to be fewer of them than spots, without those of the side objectives.
    [roomType.SMALL] =
    {
        {
            zone    = xi.zone.MIDDLE_DELKFUTTS_TOWER,
            map     = xi.keyItem.MAP_OF_DELKFUTTS_TOWER,
            starts  = { { -420, -128, 100, 64 }, { -455, -128, 20, 64 }, { -387, -128, 20, 64 } },
            spots   = { { -460, -128, 20 }, { -384, -128, 20 }, { -420, -128, -15 }, { -434, -127.9, 47 }, { -399, -127.9, 44 } },
            secrets = { { -442, -127.6, 11 }, { -399, -128, 12 }, { -436, -128, 50 }, { -399, -128, 52 } },
            easy    = { 'Goblin_Pathfinder', 'Goblin_Furrier', 'Goblin_Smithy', 'Goblin_Shaman' },
            hard    = { 'Gigas_Jailer', 'Gigas_Wallwatcher', 'Gigas_Quarrier', 'Gigas_Kettlemaster', 'Jagd_Doll' },
            blocked = { { -439, 101, 5, -128, 0 }, { -469, 21, 5, -128, 0 }, { -455, -8, 5, -128, 224 } },
        },
        {
            zone     = xi.zone.PERIQIA,
            map      = xi.keyItem.MAP_OF_PERIQIA,
            instance = 'roguelite_room',
            starts   = { { -350, -15.2, 380, 0 }, { -214, -16.3, 418, 128 }, { -370, -15.8, 302, 0 } },
            spots    = { { -296, -16.6, 378 }, { -330, -16, 340 }, { -339, -16.2, 297 }, { -296, -16.3, 428 }, { -248, -16.2, 421 } },
            secrets  = { { -298, -15.9, 431 }, { -261, -16.4, 435 }, { -247, -16, 418 }, { -284, -16.1, 343 }, { -292, -16.5, 380 } },
            easy     = { 'Periqia_Pugil', 'Arrapago_Crab', 'Qiqirn_Miner' },
            hard     = { 'Wight_war', 'Draconic_Draugar', 'Merrow_Shadowdancer', 'Lamia_No14', 'Qutrub_drk' },
        },
        {
            zone     = xi.zone.LEUJAOAM_SANCTUM,
            map      = xi.keyItem.MAP_OF_LEUJAOAM_SANCTUM,
            instance = 'roguelite_room',
            bottom   = -20,
            starts   = { { -432, -27.6, 169, 131 }, { -318, -28.4, 243, 128 }, { -323, -27.7, 164, 128 } },
            spots    = { { -378, -28, 178 }, { -372, -28, 219 }, { -441, -28.4, 205 }, { -323, -27.7, 164 }, { -458, -28.1, 137 } },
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

        -- The rooms of the first layout of the assault. Its closed doors are the way out.
        {
            zone     = xi.zone.NYZUL_ISLE,
            map      = xi.keyItem.MAP_OF_NYZUL_ISLE,
            instance = 'roguelite_room',
            starts   = { { 380, -0.5, -500, 64 }, { 380, -0.5, -580, 192 }, { 505, -0.2, -540, 128 } },
            spots    = { { 434, -0.5, -506 }, { 420, -0.5, -540 }, { 434, -0.6, -581 }, { 463, -0.3, -486 }, { 463, -0.3, -594 }, { 490, -0.3, -498 } },
            secrets  = { { 468, -0.5, -488 }, { 493, -0.5, -500 }, { 498, -0.2, -540 }, { 368, -0.5, -536 }, { 469, -0.6, -591 } },
            easy     = { 'Marsh_Murre', 'Sand_Lizard', 'Wild_Karakul', 'Greatclaw', 'Stygian_Pugil' },

            -- Bouncing Balls heal themselves with every bite, which is too much for the second room
            hard = { 'Bouncing_Ball_NI', 'Imp', 'Draugar', 'Peryton', 'Wajaom_Tiger', 'Deinonychus', 'Friars_Lantern', 'Killing_Weapon_NI' },
        },

        -- Closed doors and one closed passage leave the paths in the west
        {
            zone     = xi.zone.MAMOOL_JA_TRAINING_GROUNDS,
            map      = xi.keyItem.MAP_OF_THE_TRAINING_GROUNDS,
            instance = 'roguelite_room',
            starts   = { { -60, -5, 27, 46 }, { -97, -5.1, -86, 192 }, { -168, -5, -16, 0 } },
            spots    = { { -102, -6, -16 }, { -91, -5.1, -60 }, { -139, -5, -11 }, { -145, -5.2, -66 }, { -176, -5.1, -64 }, { -146, -5.2, -95 } },
            secrets  = { { -60, -7, 0 }, { -170, -5, -16 }, { -97, -5, -88 }, { -128, -5, -48 }, { -162, -5, -115 } },
            easy     = { 'Huge_Spider', 'Pit_Puk', 'Slavering_Lizard', 'Leech' },
            hard     = { 'Mamool_Ja_Recruit', 'Mamool_Ja_Trainee_blu', 'Mamool_Ja_Trainee_nin', 'Pit_Bugard' },
            blocked  = { { -195, -78, 5, -5, 0 } },
        },

        -- A town without enemies. Those of Caedarva Mire have come in through the gates.
        {
            zone    = xi.zone.NASHMAU,
            map     = xi.keyItem.MAP_OF_NASHMAU,
            music   = 138, -- Of Caedarva Mire
            starts  = { { 16, -6, 71, 64 }, { -27, -6.2, 28, 0 }, { 27, -6.2, -34, 128 } },
            spots   = { { 11, 0, -40 }, { -18, 0, -46 }, { -11, -0.2, 35 }, { 10, 0, 58 }, { 20, 0, 21 } },
            secrets = { { -27, -6.8, -80 }, { 27, -6.5, -80 }, { -27, -6.7, 64 }, { -15, -6, 0 }, { 15, 0, -45 } },
            blocked = { { 36, -26, 4, -6, 128 }, { -36, 24, 4, -6, 0 }, { 16, 78, 3, -6, 64 }, { 0, -65, 3, 0, 192 }, { 20, -55, 3, 0, 192 } },

            easy =
            {
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Marsh_Murre'    },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Slough_Skua'    },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Wild_Karakul'   },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Caedarva_Leech' },
            },

            hard =
            {
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Orderly_Imp'         },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Lamia_Fatedealer'    },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Draugar_Servant_drk' },
                { zone = xi.zone.CAEDARVA_MIRE, template = 'Qiqirn_Mireguide'    },
            },
        },

        -- Connected caves without another way out. Its own monsters are placeholders without a look.
        {
            zone     = xi.zone.EVERBLOOM_HOLLOW,
            map      = xi.keyItem.MAP_OF_EVERBLOOM_HOLLOW,
            instance = 'roguelite_room',
            starts   = { { 402, -1, 336, 192 }, { 400, -1.3, 444, 64 }, { 448, -0.2, 402, 128 } },
            spots    = { { 404, -0.4, 395 }, { 436, -0.4, 394 }, { 402, -0.2, 432 }, { 419, -1.4, 363 }, { 400, -1, 338 } },
            secrets  = { { 446, -0.3, 398 }, { 388, -0.5, 412 }, { 392, 0.7, 450 }, { 425, -0.6, 418 }, { 420, -1.4, 366 } },

            easy =
            {
                { zone = xi.zone.EAST_RONFAURE_S, template = 'Forest_Hare'    },
                { zone = xi.zone.EAST_RONFAURE_S, template = 'River_Crab'     },
                { zone = xi.zone.EAST_RONFAURE_S, template = 'Mouse_Bat_past' },
                { zone = xi.zone.EAST_RONFAURE_S, template = 'Scarab_Beetle'  },
            },

            hard =
            {
                'Orcish_Grunt',
                'Orcish_Trooper_past',
                'Orcish_Gladiator_past',
                { zone = xi.zone.JUGNER_FOREST_S, template = 'War_Smilodon' },
            },
        },

        -- Here too, most of its own monsters are placeholders
        {
            zone     = xi.zone.GHOYUS_REVERIE,
            map      = xi.keyItem.MAP_OF_GHOYUS_REVERIE,
            instance = 'roguelite_room',
            starts   = { { -446, -2, -22, 0 }, { -312, -0.8, 45, 128 }, { -350, -1.1, -48, 192 } },
            spots    = { { -376, -4, 5 }, { -345, 0, 45 }, { -352, -0.6, -25 }, { -410, -1.2, 10 }, { -350, -0.7, 2 } },
            secrets  = { { -420, -1.8, 24 }, { -312, -0.8, 45 }, { -376, -4, 5 }, { -405, -0.5, -10 }, { -350, -1, -50 } },
            blocked  = { { -421, 45, 7, -1.8, 64 }, { -297, 60, 8, -0.8, 96 }, { -338, -55, 7, -1, 128 }, { -460, -32, 6, -2, 231 } },

            easy =
            {
                { zone = xi.zone.WEST_SARUTABARUTA_S,     template = 'Crawler'          },
                { zone = xi.zone.JUGNER_FOREST_S,         template = 'Biddybug'         },
                { zone = xi.zone.JUGNER_FOREST_S,         template = 'Snipper'          },
                { zone = xi.zone.MERIPHATAUD_MOUNTAINS_S, template = 'Hill_Lizard_past' },
            },

            hard =
            {
                'Gigas_Flanker',
                'Gigas_Trebucket',
                { zone = xi.zone.JUGNER_FOREST_S,         template = 'Lobison'      }, -- A gnole
                { zone = xi.zone.MERIPHATAUD_MOUNTAINS_S, template = 'Scolopendrid' },
            },
        },

        -- The hall at the entrance
        {
            zone    = xi.zone.OUTER_RAKAZNAR,
            map     = xi.keyItem.MAP_OF_RAKAZNAR,
            starts  = { { -42, -180, -20, 128 }, { -146, -171, -20, 0 }, { -60, -180, -66, 192 } },
            spots   = { { -135, -171, 15 }, { -135, -171, -55 }, { -90, -179.3, -20 }, { -75, -179.5, 12 }, { -47, -180.6, -56 }, { -45, -180.5, 10 } },
            secrets = { { -140, -170.7, -66 }, { -140, -170.6, 26 }, { -45, -180.6, 25 }, { -45, -180.6, -65 } },
            blocked = { { -60, 38, 5, -180, 64 }, { -60, -85, 5, -179, 192 }, { -162, -20, 6, -170.2, 0 }, { -158, -60, 5, -170, 0 }, { -158, 20, 5, -170, 0 } },

            -- In practice runs, the draugar with a sword (Legionless_Draugar_drk) was too much for the fourth room
            hard = { 'Legionless_Draugar_drg', 'Dreadhound', 'Horrific_Bhoot' },

            easy =
            {
                'Bristlehair_Bat',
                { zone = xi.zone.RALA_WATERWAYS, template = 'Skittering_Spider'  },
                { zone = xi.zone.RALA_WATERWAYS, template = 'Stillwater_Funguar' },
                { zone = xi.zone.RALA_WATERWAYS, template = 'Weatherworn_Leech'  },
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

            hard =
            {
                'Poison_Funguar_LTP', 'Thickshell', 'Orcish_Grunt', 'Orcish_Neckchopper', 'Goblin_Ambusher', 'Goblin_Butcher',
                'Battering_Ram',
            },

            raiders = { 'Orcish_Fodder', 'Orcish_Grunt', 'Orcish_Neckchopper', 'Orcish_Mesmerizer' },

            notorious =
            {
                {
                    { zone = xi.zone.WEST_RONFAURE,     template = 'Jaggedy-Eared_Jack' },
                    { zone = xi.zone.WEST_RONFAURE,     template = 'Amanita' },
                    { zone = xi.zone.WEST_RONFAURE,     template = 'Fungus_Beetle' },
                    { zone = xi.zone.EAST_RONFAURE,     template = 'Bigmouth_Billy' },
                    { zone = xi.zone.EAST_RONFAURE,     template = 'Rambukk' },
                    { zone = xi.zone.LA_THEINE_PLATEAU, template = 'Nihniknoovi' },
                    { zone = xi.zone.NORTH_GUSTABERG,   template = 'Stinging_Sophie' },
                    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Carnero' },
                    { zone = xi.zone.GHELSBA_OUTPOST,   template = 'Warchief_Vatgit' },
                },

                {
                    { zone = xi.zone.LA_THEINE_PLATEAU,   template = 'Slumbering_Samwell' },
                    { zone = xi.zone.LA_THEINE_PLATEAU,   template = 'Tumbling_Truffle' },
                    { zone = xi.zone.KONSCHTAT_HIGHLANDS, template = 'Stray_Mary' },
                    { zone = xi.zone.KONSCHTAT_HIGHLANDS, template = 'Ghillie_Dhu' },
                    { zone = xi.zone.EAST_RONFAURE,       template = 'Gawky_Gawain' },
                    { zone = xi.zone.FORT_GHELSBA,        template = 'Orcish_Panzer' },
                    { zone = xi.zone.GHELSBA_OUTPOST,     template = 'Fodderchief_Vokdek' },
                    { zone = xi.zone.GHELSBA_OUTPOST,     template = 'Thousandarm_Deshglesh' },
                    { zone = xi.zone.YUGHOTT_GROTTO,      template = 'Ashmaker_Gotblut' },
                },

                {
                    { zone = xi.zone.LA_THEINE_PLATEAU,    template = 'Lumbering_Lambert' },
                    { zone = xi.zone.KONSCHTAT_HIGHLANDS,  template = 'Rampaging_Ram' },
                    { zone = xi.zone.JUGNER_FOREST,        template = 'Panzer_Percival' },
                    { zone = xi.zone.JUGNER_FOREST,        template = 'Fraelissa' },
                    { zone = xi.zone.JUGNER_FOREST,        template = 'Meteormauler_Zhagtegg' },
                    { zone = xi.zone.BATALLIA_DOWNS,       template = 'Tottering_Toby' },
                    { zone = xi.zone.SAUROMUGUE_CHAMPAIGN, template = 'Old_Sabertooth' },
                    { zone = xi.zone.PASHHOW_MARSHLANDS,   template = 'Jolly_Green' },
                    { zone = xi.zone.FORT_GHELSBA,         template = 'Chariotbuster_Byakzak' },
                },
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

            enemies = 170,

            -- More places for wandering enemies, all of them on ground that the player can walk to
            wilds =
            {
                { -726, 2, 260 }, { 312, 24, -261 }, { 240, 24, -112 }, { 720, 19.8, 152 }, { -343, 0.1, -164 },
                { -632, -16.2, -121 }, { -452, -16.2, -11 }, { 103, 18.9, -392 }, { -750, -16.2, 116 }, { 119, 24.4, -27 },
                { 473, 18.9, -294 }, { -718, -16.2, -15 }, { -160, -7.8, -235 }, { -342, 6.4, 356 }, { 208, 17.5, 236 },
                { 102, 32.1, -607 }, { -109, 25.6, -559 }, { 176, 19.9, 357 }, { -41, -4.3, -16 }, { -379, 0.1, -284 },
                { -208, 1.5, 124 }, { 553, 28, 211 }, { -613, 4.4, 272 }, { -415, -5.6, 105 }, { 579, 24.7, -332 },
                { -673, -0.1, 561 }, { -234, -8, -145 }, { 861, 35, 78 }, { -657, -5.3, 174 }, { 332, 24.7, -158 },
                { -363, -16.2, -66 }, { -439, -8.7, 291 }, { -505, -8, 478 }, { -111, 3.6, 78 }, { 716, 26.9, 54 },
                { 499, 23.8, -44 }, { 199, 18.9, -404 }, { 215, 24.4, -15 }, { 409, 24, -223 }, { 114, 24.2, -503 },
                { 275, 23.8, 165 }, { -560, -1.6, -57 }, { -125, -12.5, -60 }, { 470, 24, 175 }, { -497, -16.2, 67 },
                { 320, 23.8, -59 }, { -188, 27.1, -447 }, { 632, 28, 158 }, { 224, 8.2, -246 }, { 59, 24.2, -317 },
                { -84, 3.8, -281 }, { 78, 32.1, -691 }, { 186, 32.1, -595 }, { -483, -4.3, 753 }, { -682, -9.8, 67 },
                { -398, 13.6, 218 }, { -523, -7.5, 284 }, { -148, -7.8, -151 }, { -282, 6.4, 428 }, { 103, 8.1, -168 },
                { 393, 26.9, 84 }, { 584, 24.1, -75 }, { 412, 24.2, -465 }, { -762, -0.8, 332 }, { 55, 18.9, 19 },
                { -642, -16.2, -35 }, { -105, 24.2, -481 }, { -276, 8.6, 162 }, { -378, -8.1, 9 }, { 440, 24.4, 13 },
                { 152, 19.9, 285 }, { 256, 24.2, -453 }, { 250, 28.3, -735 }, { -556, -4.2, -135 }, { 232, 26.7, 308 },
                { 264, 24, -184 }, { 449, 24.7, -363 }, { 517, 24.7, -234 }, { -41, 18.9, 55 }, { -145, 1.3, 157 },
                { -618, -15.3, 116 }, { -410, -8.7, 404 }, { 40, 32.1, -425 }, { -573, -8, 522 }, { 68, 8.2, -234 },
                { 517, 24.7, -366 }, { 484, 24.2, -501 }, { 42, 24.2, -575 }, { 161, 18.5, 33 }, { 235, 32.1, -800 },
                { 513, 23.5, 25 }, { -187, -7.8, -92 }, { -273, 11.1, 354 }, { -402, 8.2, -135 }, { 127, 18.9, 223 },
                { -270, -8, -85 }, { 256, 19, -561 }, { -558, -15.3, 92 }, { 376, 19, -525 }, { -474, -16.2, 128 },
                { 170, 32.1, -461 }, { -606, -3.4, 630 }, { -446, 0.2, -238 }, { 833, 28.5, 8 }, { 646, 28.2, -11 },
                { -356, 9.8, 145 }, { -448, 2.6, -78 }, { -162, 23.1, -518 }, { -101, 0.1, -198 }, { -726, -6.3, 177 },
                { -251, 1.4, 73 }, { 768, 28.7, 18 }, { 470, 24.3, -190 }, { 499, 23.8, -107 }, { -13, 23.9, -309 },
                { -671, 9.6, 487 }, { -517, -0.2, -12 }, { -64, 2.3, -74 }, { 526, 23.6, 151 }, { 670, 31, 110 },
                { -578, -6, 222 }, { -319, 37.3, 281 }, { 178, 10.4, -200 }, { -546, -1, 436 }, { 417, 32, 150 },
                { 285, 23.8, -7 }, { -395, 1.6, 332 }, { 623, 25.9, 70 }, { 86, 13.9, 112 }, { 532, 21.5, -300 },
            },
        },

        {
            zone = xi.zone.VALKURM_DUNES,
            easy = { 'Sand_Hare', 'Hill_Lizard', 'Damselfly', 'Snipper', 'Brutal_Sheep', 'Thread_Leech' },
            hard = { 'Ghoul_blm', 'Ghoul_war', 'Bogy', 'Beach_Pugil' },

            -- The only ones that attack first
            loners =
            {
                amount = 12,
                names  = { 'Goblin_Ambusher', 'Goblin_Butcher', 'Goblin_Tinkerer', 'Goblin_Gambler', 'Goblin_Leecher', 'Goblin_Mugger' },
            },

            raiders = { 'Goblin_Ambusher', 'Goblin_Butcher', 'Goblin_Tinkerer', 'Goblin_Gambler', 'Goblin_Leecher', 'Goblin_Mugger' },

            notorious =
            {
                {
                    { zone = xi.zone.VALKURM_DUNES,     template = 'Heike_Crab' },
                    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Leaping_Lizzy' },
                    { zone = xi.zone.SOUTH_GUSTABERG,   template = 'Bubbly_Bernie' },
                    { zone = xi.zone.EAST_RONFAURE,     template = 'Swamfisk' },
                    { zone = xi.zone.WEST_SARUTABARUTA, template = 'Tom_Tit_Tat' },
                    { zone = xi.zone.EAST_SARUTABARUTA, template = 'Spiny_Spipi' },
                    { zone = xi.zone.GIDDEUS,           template = 'Juu_Duzu_the_Whirlwind' },
                    { zone = xi.zone.MAZE_OF_SHAKHRAMI, template = 'Wyrmfly' },
                },

                {
                    { zone = xi.zone.VALKURM_DUNES,        template = 'Metal_Shears' },
                    { zone = xi.zone.VALKURM_DUNES,        template = 'Golden_Bat' },
                    { zone = xi.zone.VALKURM_DUNES,        template = 'Beach_Monk' },
                    { zone = xi.zone.TAHRONGI_CANYON,      template = 'Habrok' },
                    { zone = xi.zone.TAHRONGI_CANYON,      template = 'Serpopard_Ishtar' },
                    { zone = xi.zone.DANGRUF_WADI,         template = 'Teporingo' },
                    { zone = xi.zone.DANGRUF_WADI,         template = 'Geyser_Lizard' },
                    { zone = xi.zone.KONSCHTAT_HIGHLANDS,  template = 'Forger' },
                    { zone = xi.zone.OUTER_HORUTOTO_RUINS, template = 'Bomb_King' },
                    { zone = xi.zone.GIDDEUS,              template = 'Hoo_Mjuu_the_Torrent' },
                    { zone = xi.zone.PALBOROUGH_MINES,     template = 'ZiGhi_Boneeater', name = 'Zi\'Ghi Boneeater' },
                },

                {
                    { zone = xi.zone.VALKURM_DUNES,         template = 'Valkurm_Emperor' },
                    { zone = xi.zone.VALKURM_DUNES,         template = 'Hippomaritimus' },
                    { zone = xi.zone.BUBURIMU_PENINSULA,    template = 'Buburimboo' },
                    { zone = xi.zone.BUBURIMU_PENINSULA,    template = 'Helldiver' },
                    { zone = xi.zone.BUBURIMU_PENINSULA,    template = 'Wake_Warder_Wanda' },
                    { zone = xi.zone.MERIPHATAUD_MOUNTAINS, template = 'Daggerclaw_Dracos' },
                    { zone = xi.zone.GUSGEN_MINES,          template = 'Blind_Moby' },
                    { zone = xi.zone.KORROLOKA_TUNNEL,      template = 'Cargo_Crab_Colin' },
                    { zone = xi.zone.KORROLOKA_TUNNEL,      template = 'Falcatus_Aranei' },
                    { zone = xi.zone.KORROLOKA_TUNNEL,      template = 'Dame_Blanche' },
                },
            },

            entrances =
            {
                { start = { 760.069, -9.949, 409.269, 64 },   objective = { 760.2, -11.4, 235.2 }  }, -- La Theine Plateau
                { start = { 919.989, -2.101, -436.816, 192 }, objective = { 904.1, -0.1, -279.4 }  }, -- Konschtat Highlands
                { start = { 60.989, -4.898, -151.001, 192 },  objective = { 136.0, -0.1, -16.0 }   }, -- Selbina
                { start = { -772.018, -9.873, 19.101, 137 },  objective = { -756.1, -4.9, 144.8 }  }, -- Gustav Tunnel
            },

            spots =
            {
                { -697, -8.5, 201 }, { -561, -16.0, 342 }, { -495, -8.8, 117 }, { -474, -17.1, 301 }, { -388, -14.9, 302 },
                { -375, -9.3, 203 }, { -344, -0.1, -16 }, { -344, -7.7, 80 }, { -280, -7.8, 144 }, { -216, 0.8, -80 },
                { -216, -0.2, 16 }, { -152, -2.8, 80 }, { -91, -8.0, 187 }, { -83, -0.9, -24 }, { -54, -8.0, 110 },
                { 40, -8.0, 112 }, { 168, -7.3, 80 }, { 232, 0.0, -112 }, { 236, -7.9, 158 }, { 264, -7.4, 80 },
                { 296, -0.2, -16 }, { 332, 3.8, -168 }, { 363, -8.0, 80 }, { 392, 0.1, -16 }, { 392, -16.2, 208 },
                { 471, -7.9, 20 }, { 485, -16.3, 344 }, { 486, -15.8, 173 }, { 532, -7.7, -80 }, { 584, -15.3, 208 },
                { 644, 0.1, -7 }, { 661, -2.0, -201 }, { 661, -0.2, -118 }, { 699, -10.5, 213 }, { 822, -7.8, 343 },
                { 858, -0.1, -173 },
            },

            enemies = 120,

            -- More places for wandering enemies, all of them on ground that the player can walk to
            wilds =
            {
                { 66, -8.2, 55 }, { -502, -17.6, 361 }, { 556, -16.1, 323 }, { 17, -3.9, -216 }, { -433, -9.9, 109 },
                { -152, 0, 17 }, { 357, -0.9, -111 }, { -156, 2.2, -107 }, { 71, 0.6, -70 }, { 402, -0.8, -209 },
                { -438, -10.1, 171 }, { 521, -7.8, -18 }, { 520, -9, 80 }, { 965, -1.4, -364 }, { 642, -15.3, 239 },
                { -235, 4.1, -145 }, { -280, -7.9, 82 }, { 1, -1.7, -8 }, { 458, -7.7, 81 }, { 550, -16.2, 261 },
                { -279, -2.2, -85 }, { -24, -1.9, 53 }, { 71, 0.3, -7 }, { 805, -1.6, -206 }, { 912, 0.3, -209 },
                { 294, -0.1, -119 }, { 218, 0.4, 11 }, { 488, -16.7, 236 }, { -86, -0.9, 56 }, { 102, -7.8, 114 },
                { 297, -8, 167 }, { -1, -9.4, 168 }, { -142, -0.2, -46 }, { 640, -9, 145 }, { -282, -0.9, -16 },
                { -215, -4, 83 }, { 962, -1.3, -301 }, { -321, -10.1, 238 }, { 394, -14.9, 146 }, { 709, -1.3, -75 },
                { 233, -1.7, -49 }, { 340, -15.2, 242 }, { 456, -9, -41 }, { 846, -10.8, 473 }, { 558, -9.4, 139 },
                { -434, -15.7, 243 }, { 607, -0.7, -74 }, { -751, -5.7, 76 }, { 169, -7.9, 151 }, { 809, -10.6, 278 },
                { -632, -9.6, 196 }, { -132, -9, 143 }, { 344, -3.9, 17 }, { 969, -2.3, -243 }, { -524, -9.9, 166 },
                { 125, -7.5, 40 }, { -764, -5, 201 }, { 418, -5.3, 37 }, { 314, -7.6, 106 }, { 334, -1.9, -55 },
                { -329, -8.9, 166 }, { 396, -1.2, -70 }, { 265, 3.8, -164 }, { 868, -0.9, -241 }, { 210, -7.5, 112 },
                { 501, -16.2, 295 }, { -695, -8.8, 150 }, { 446, -15.8, 207 }, { 612, -16, 280 }, { 307, -7.3, 52 },
                { -191, -0.7, -28 }, { -230, -9, 150 }, { -36, -10.4, 204 }, { 528, -15.9, 201 }, { -382, -8.7, 252 },
                { -310, -1.5, 24 }, { 445, -13, 146 }, { 354, -9.5, 174 }, { 195, -1.4, -79 }, { 265, -1.6, 28 },
                { 573, -7.3, -39 }, { 818, -9.2, 434 }, { 502, -9.1, 125 }, { -45, -0.2, 6 }, { 274, -10.9, 209 },
                { 289, -1.2, -72 }, { 190, -0, -27 }, { -470, -9.7, 76 }, { 416, -12.2, 104 }, { 690, -2.7, 5 },
                { -390, -10.2, 88 }, { -47, -8.1, 156 }, { 671, 0.3, -45 }, { -114, -1.9, -83 },
            },
        },

        -- A town without enemies. Creatures of the sea have come ashore. It is small, so it has fewer of them.
        {
            zone    = xi.zone.EASTERN_ADOULIN,
            map     = xi.keyItem.MAP_OF_ADOULIN,
            enemies = 30,
            music   = 57, -- Of the wilds around the city

            easy =
            {
                { zone = xi.zone.BIBIKI_BAY,         template = 'Grindylow'      }, -- A red crab
                { zone = xi.zone.FORET_DE_HENNETIEL, template = 'Famished_Jagil' },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Royal_Leech'    },
            },

            hard =
            {
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Brook_Sahagin'   },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Rivulet_Sahagin' },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Marsh_Sahagin'   },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Bog_Sahagin'     },
            },

            raiders =
            {
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Brook_Sahagin'    },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Rivulet_Sahagin'  },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Marsh_Sahagin'    },
                { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Bog_Sahagin'      },
            },

            notorious =
            {
                {
                    { zone = xi.zone.FORET_DE_HENNETIEL,    template = 'Krabakarpo' },
                    { zone = xi.zone.FORET_DE_HENNETIEL,    template = 'Divagating_Jagil' },
                    { zone = xi.zone.YAHSE_HUNTING_GROUNDS, template = 'Startled_Uragnite' },
                    { zone = xi.zone.BIBIKI_BAY,            template = 'Intuila' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO,    template = 'Sea_Hog' },
                    { zone = xi.zone.QUFIM_ISLAND,          template = 'Qoofim' },
                    { zone = xi.zone.QUFIM_ISLAND,          template = 'Slippery_Sucker' },
                    { zone = xi.zone.VALKURM_DUNES,         template = 'Houu_the_Shoalwader' },
                },

                {
                    { zone = xi.zone.BIBIKI_BAY,         template = 'Splacknuck' },
                    { zone = xi.zone.BIBIKI_BAY,         template = 'Lancet_Jagil' },
                    { zone = xi.zone.MANACLIPPER,        template = 'Cyclopean_Conch' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Kanavid' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Masan' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Pahh_the_Gullcaller' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Qull_the_Shellbuster' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Wuur_the_Sandcomber' },
                    { zone = xi.zone.LUFAISE_MEADOWS,    template = 'Ferrocrab' },
                },

                {
                    { zone = xi.zone.FORET_DE_HENNETIEL, template = 'Cunning_Craklaw' },
                    { zone = xi.zone.FORET_DE_HENNETIEL, template = 'Nerrivik' },
                    { zone = xi.zone.FORET_DE_HENNETIEL, template = 'Insidio' },
                    { zone = xi.zone.BIBIKI_BAY,         template = 'Shen' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Charybdis' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Worr_the_Clawfisted' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Voll_the_Sharkfinned' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Zuug_the_Shoreleaper' },
                    { zone = xi.zone.SEA_SERPENT_GROTTO, template = 'Fyuu_the_Seabellow' },
                },
            },

            entrances =
            {
                { start = { -150, -0.1, -20, 0 },  objective = { -87.0, -0.2, -20.1 }  }, -- Western Adoulin
                { start = { -126, 7.9, 28, 128 },  objective = { -100.5, -0.2, 67.1 }  }, -- Rala Waterways, at the harbor
                { start = { 65, -40.4, -16, 0 },   objective = { 62.3, -40.2, -64.1 }  }, -- Rala Waterways, at the castle
            },

            spots =
            {
                { -124, -0.1, -64 }, { -118, -0.2, -33 }, { -118, -0.2, 59 }, { -102, -0.7, -2 },
                { -83, -0.3, 68 }, { -82, -0.4, -87 }, { -82, -0.6, -42 }, { -81, -0.4, -65 }, { -81, -0.2, 18 },
                { -66, -0.3, -21 }, { -59, -0.2, -93 }, { -56, -0.2, -115 }, { -56, -0.3, 84 }, { -56, -0.4, 31 },
                { -55, -0.8, -146 }, { -51, -0.3, 58 }, { -47, -0.2, -31 }, { -45, -0.5, -63 }, { -34, -0.2, -115 },
                { -34, -0.4, -92 }, { -19, -0.2, -51 }, { 5, -11.5, -20 }, { 15, -0.7, -58 }, { 18, -16.4, 0 },
                { 34, -35.6, -24 }, { 34, -22.4, 27 }, { 44, -40.2, -67 }, { 68, -40.6, -123 }, { 68, -40.1, -100 },
                { 80, -40.2, -62 },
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

    [roomType.BOSS] =
    {
        { zone = xi.zone.THRONE_ROOM, boss = 'Shadow Lord', start = { -442, -167, -240, 128 }, spots = { { -464.5, -167.2, -240, 0 } } },
        { zone = xi.zone.RUAUN_GARDENS, boss = 'Genbu', radius = 63, start = { 206, -70.5, 515, 254 }, spots = { { 254, -70, 517, 126 } } },
        { zone = xi.zone.RUAUN_GARDENS, boss = 'Seiryu', radius = 63, start = { 550, -70.8, -30, 53 }, spots = { { 565, -70.2, -86, 181 } } },
        { zone = xi.zone.RUAUN_GARDENS, boss = 'Byakko', radius = 63, start = { -434, -70.8, 350, 210 }, spots = { { -411, -70.2, 400, 82 } } },
        { zone = xi.zone.RUAUN_GARDENS, boss = 'Suzaku', radius = 63, start = { -470, -70.8, -301, 159 }, spots = { { -508, -70.2, -265, 31 } } },
        { zone = xi.zone.THE_SHRINE_OF_RUAVITAU, boss = 'Kirin', radius = 63, start = { -72, 31.9, -46, 186 }, spots = { { -79, 32, 0, 58 } } },
    },
}

-- Maat takes the job of the player. For a job without a template he fights like the master of the job.
-- He uses the ability once. White mages, ninjas and dragoons have none, as theirs would start the fight over or end it, or
-- needs a wyvern. moves are of the job, and take the place of some of his punches.
xi.roguelite.maats =
{
    [xi.job.WAR] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_war', ability = xi.mobSkill.MIGHTY_STRIKES_MAAT },
    [xi.job.MNK] = { zone = xi.zone.BALGAS_DAIS,        template = 'Maat_mnk', ability = xi.mobSkill.HUNDRED_FISTS_MAAT },
    [xi.job.WHM] = { zone = xi.zone.BALGAS_DAIS,        template = 'Maat_whm' },
    [xi.job.BLM] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_blm', ability = xi.mobSkill.MANAFONT_MAAT },
    [xi.job.RDM] = { zone = xi.zone.WAUGHROON_SHRINE,   template = 'Maat_rdm', ability = xi.mobSkill.CHAINSPELL_MAAT, damage = 165 },
    [xi.job.THF] = { zone = xi.zone.WAUGHROON_SHRINE,   template = 'Maat_thf', ability = xi.mobSkill.PERFECT_DODGE_MAAT },
    [xi.job.PLD] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_pld', ability = xi.mobSkill.INVINCIBLE_MAAT },
    [xi.job.DRK] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_drk', ability = xi.mobSkill.BLOOD_WEAPON_MAAT },
    [xi.job.BRD] = { zone = xi.zone.QUBIA_ARENA,        template = 'Maat_brd', ability = xi.mobSkill.SOUL_VOICE_MAAT },
    [xi.job.RNG] = { zone = xi.zone.HORLAIS_PEAK,       template = 'Maat_rng', ability = xi.mobSkill.EES_MAAT },
    [xi.job.SAM] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_sam', ability = xi.mobSkill.MEIKYO_SHISUI_MAAT },
    [xi.job.NIN] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_nin' },
    [xi.job.DRG] = { zone = xi.zone.CHAMBER_OF_ORACLES, template = 'Maat_drg', moves = { xi.mobSkill.JUMP_1 } },
    [xi.job.BST] = { damage = 140 },
    [xi.job.SMN] = { damage = 115 },
    [xi.job.BLU] = { damage = 115 },
    [xi.job.COR] = { damage = 160, moves = { xi.mobSkill.FIRE_SHOT, xi.mobSkill.ICE_SHOT, xi.mobSkill.THUNDER_SHOT } },
    [xi.job.PUP] = { damage = 150 },
    [xi.job.DNC] = { damage = 150 },
    [xi.job.SCH] = { damage = 85 },
}

-- Each rank of the merit upgrade two_hour_recast takes off this many seconds, from an hour
xi.roguelite.twoHourRecast    = 600
xi.roguelite.twoHourAbilities =
{
    [xi.job.WAR] = xi.jobAbility.MIGHTY_STRIKES,
    [xi.job.MNK] = xi.jobAbility.HUNDRED_FISTS,
    [xi.job.WHM] = xi.jobAbility.BENEDICTION,
    [xi.job.BLM] = xi.jobAbility.MANAFONT,
    [xi.job.RDM] = xi.jobAbility.CHAINSPELL,
    [xi.job.THF] = xi.jobAbility.PERFECT_DODGE,
    [xi.job.PLD] = xi.jobAbility.INVINCIBLE,
    [xi.job.DRK] = xi.jobAbility.BLOOD_WEAPON,
    [xi.job.BST] = xi.jobAbility.FAMILIAR,
    [xi.job.BRD] = xi.jobAbility.SOUL_VOICE,
    [xi.job.RNG] = xi.jobAbility.EAGLE_EYE_SHOT,
    [xi.job.SAM] = xi.jobAbility.MEIKYO_SHISUI,
    [xi.job.NIN] = xi.jobAbility.MIJIN_GAKURE,
    [xi.job.DRG] = xi.jobAbility.SPIRIT_SURGE,
    [xi.job.SMN] = xi.jobAbility.ASTRAL_FLOW,
    [xi.job.BLU] = xi.jobAbility.AZURE_LORE,
    [xi.job.COR] = xi.jobAbility.WILD_CARD,
    [xi.job.PUP] = xi.jobAbility.OVERDRIVE,
    [xi.job.DNC] = xi.jobAbility.TRANCE,
    [xi.job.SCH] = xi.jobAbility.TABULA_RASA,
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
