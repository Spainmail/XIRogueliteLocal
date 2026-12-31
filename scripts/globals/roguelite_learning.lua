-----------------------------------
-- What the player knows in roguelite runs
-- There is no shop for spells and the like, so everyone knows what their level allows. Companions learn by themselves,
-- see scripts/globals/companion_jobs.lua and src/map/utils/companionutils.cpp
-----------------------------------
require('scripts/globals/job_utils/corsair')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

local lastLearnedSpell = xi.magic.spell.TEARING_GUST -- Later ids are geomancy and trusts

-- Avatars that classic FFXI did not have. The others are known from the level in data/spells.yaml.
local lateAvatars =
{
    [xi.magic.spell.CAIT_SITH] = true,
    [xi.magic.spell.SIREN    ] = true,
}

-- Merit upgrades by their id in data/roguelite/rules.json. The game itself asks for the skill and the job. The order must
-- stay, because the bits of weaponSkillsVar depend on it.
local questedWeaponSkills =
{
    { 'evisceration',   xi.wsUnlock.EVISCERATION   },
    { 'black_halo',     xi.wsUnlock.BLACK_HALO     },
    { 'retribution',    xi.wsUnlock.RETRIBUTION    },
    { 'savage_blade',   xi.wsUnlock.SAVAGE_BLADE   },
    { 'decimation',     xi.wsUnlock.DECIMATION     },
    { 'steel_cyclone',  xi.wsUnlock.STEEL_CYCLONE  },
    { 'spiral_hell',    xi.wsUnlock.SPIRAL_HELL    },
    { 'impulse_drive',  xi.wsUnlock.IMPULSE_DRIVE  },
    { 'asuran_fists',   xi.wsUnlock.ASURAN_FISTS   },
    { 'ground_strike',  xi.wsUnlock.GROUND_STRIKE  },
    { 'blade_ku',       xi.wsUnlock.BLADE_KU       },
    { 'tachi_kasha',    xi.wsUnlock.TACHI_KASHA    },
    { 'empyreal_arrow', xi.wsUnlock.EMPYREAL_ARROW },
    { 'detonator',      xi.wsUnlock.DETONATOR      },
}

-- Character variable: which of them the run gave, one bit each. It outlives a server restart.
local weaponSkillsVar = '[Run]WeaponSkills'

local automatonParts =
{
    { level = 1,  items = { xi.item.HARLEQUIN_FRAME, xi.item.HARLEQUIN_HEAD   } },
    { level = 10, items = { xi.item.VALOREDGE_FRAME, xi.item.VALOREDGE_HEAD   } },
    { level = 20, items = { xi.item.SHARPSHOT_FRAME, xi.item.SHARPSHOT_HEAD   } },
    { level = 30, items = { xi.item.STORMWAKER_FRAME, xi.item.STORMWAKER_HEAD } },
}

-- The basic one of each kind. What fits still depends on the frame and the head.
local basicAttachments =
{
    xi.item.STROBE_ATTACHMENT,
    xi.item.TENSION_SPRING_ATTACHMENT,
    xi.item.INHIBITOR_ATTACHMENT,
    xi.item.ATTUNER_ATTACHMENT,
    xi.item.REACTIVE_SHIELD_ATTACHMENT,
    xi.item.FLAME_HOLDER_ATTACHMENT,
    xi.item.HEAT_CAPACITOR_ATTACHMENT,
    xi.item.SPEEDLOADER_ATTACHMENT,
    xi.item.MAGNIPLUG_ATTACHMENT,
    xi.item.MANA_BOOSTER_ATTACHMENT,
    xi.item.LOUDSPEAKER_ATTACHMENT,
    xi.item.SCANNER_ATTACHMENT,
    xi.item.TACTICAL_PROCESSOR_ATTACHMENT,
    xi.item.TRANQUILIZER_ATTACHMENT,
    xi.item.ICE_MAKER_ATTACHMENT,
    xi.item.POWER_COOLER_ATTACHMENT,
    xi.item.AMPLIFIER_ATTACHMENT,
    xi.item.ARCANOCLUTCH_ATTACHMENT,
    xi.item.ACCELERATOR_ATTACHMENT,
    xi.item.SCOPE_ATTACHMENT,
    xi.item.PATTERN_READER_ATTACHMENT,
    xi.item.DRUM_MAGAZINE_ATTACHMENT,
    xi.item.TURBO_CHARGER_ATTACHMENT,
    xi.item.REPLICATOR_ATTACHMENT,
    xi.item.BARRAGE_TURBINE_ATTACHMENT,
    xi.item.REPEATER_ATTACHMENT,
    xi.item.TRUESIGHTS_ATTACHMENT,
    xi.item.SHOCK_ABSORBER_ATTACHMENT,
    xi.item.ARMOR_PLATE_ATTACHMENT,
    xi.item.ANALYZER_ATTACHMENT,
    xi.item.EQUALIZER_ATTACHMENT,
    xi.item.SCHURZEN_ATTACHMENT,
    xi.item.HAMMERMILL_ATTACHMENT,
    xi.item.BARRIER_MODULE_ATTACHMENT,
    xi.item.STABILIZER_ATTACHMENT,
    xi.item.VOLT_GUN_ATTACHMENT,
    xi.item.HEAT_SEEKER_ATTACHMENT,
    xi.item.TARGET_MARKER_ATTACHMENT,
    xi.item.DYNAMO_ATTACHMENT,
    xi.item.COILER_ATTACHMENT,
    xi.item.GALVANIZER_ATTACHMENT,
    xi.item.MANA_JAMMER_ATTACHMENT,
    xi.item.HEATSINK_ATTACHMENT,
    xi.item.STEALTH_SCREEN_ATTACHMENT,
    xi.item.MANA_CHANNELER_ATTACHMENT,
    xi.item.CONDENSER_ATTACHMENT,
    xi.item.STEAM_JACKET_ATTACHMENT,
    xi.item.PERCOLATOR_ATTACHMENT,
    xi.item.RESISTER_ATTACHMENT,
    xi.item.AUTO_REPAIR_KIT_ATTACHMENT,
    xi.item.FLASHBULB_ATTACHMENT,
    xi.item.DAMAGE_GAUGE_ATTACHMENT,
    xi.item.ERASER_ATTACHMENT,
    xi.item.OPTIC_FIBER_ATTACHMENT,
    xi.item.VIVI_VALVE_ATTACHMENT,
    xi.item.ARCANIC_CELL_ATTACHMENT,
    xi.item.MANA_TANK_ATTACHMENT,
    xi.item.MANA_CONVERTER_ATTACHMENT,
    xi.item.MANA_CONSERVER_ATTACHMENT,
    xi.item.SMOKE_SCREEN_ATTACHMENT,
    xi.item.ECONOMIZER_ATTACHMENT,
    xi.item.DISRUPTOR_ATTACHMENT,
    xi.item.REGULATOR_ATTACHMENT,
}

local function learnSpells(player)
    local job      = player:getMainJob()
    local subJob   = player:getSubJob()
    local newBlues = {}
    for spellId = 1, lastLearnedSpell do
        local spell = GetSpell(spellId)
        if
            spell and
            not lateAvatars[spellId] and
            not player:hasSpell(spellId) and
            (spell:getLevel(job) <= player:getMainLvl() or
            (subJob ~= xi.job.NONE and spell:getLevel(subJob) <= player:getSubLvl()))
        then
            player:addSpell(spellId, { silentLog = true, saveToDB = true, sendUpdate = true })
            if spell:getSpellGroup() == xi.magic.spellGroup.BLUE then
                table.insert(newBlues, spellId)
            end
        end
    end

    -- New blue magic is set at once, as long as there is room. What the player set stays.
    if #newBlues > 0 and job == xi.job.BLU then
        local spells = player:getSetBlueSpells()
        for _, spellId in ipairs(newBlues) do
            table.insert(spells, spellId)
        end

        player:setBlueSpells(spells)
    end
end

local function learnRolls(player, level)
    for abilityId in pairs(xi.job_utils.corsair.rollData) do
        if
            GetAbility(abilityId):getLevel() <= level and
            not player:hasLearnedAbility(abilityId)
        then
            player:addLearnedAbility(abilityId)
        end
    end
end

local function learnAutomatonParts(player, level)
    for _, parts in ipairs(automatonParts) do
        if parts.level <= level then
            for _, itemId in ipairs(parts.items) do
                player:unlockAttachment(itemId) -- Does nothing for those that are known
            end
        end
    end

    for _, itemId in ipairs(basicAttachments) do
        player:unlockAttachment(itemId)
    end
end

---@param player CBaseEntity
xi.roguelite.learn = function(player)
    player:capAllSkills()
    learnSpells(player)

    for job, level in pairs({ [player:getMainJob()] = player:getMainLvl(), [player:getSubJob()] = player:getSubLvl() }) do
        if job == xi.job.COR then
            learnRolls(player, level)
        elseif job == xi.job.PUP then
            learnAutomatonParts(player, level)
        end
    end
end

-- Companions know what the player knows whenever they are called, so those of the run are taken from them in any case
---@param member CBaseEntity
---@param upgrades table<string, integer> The merit upgrades of the run
xi.roguelite.teachWeaponSkills = function(member, upgrades)
    local given = member:getCharVar(weaponSkillsVar)
    for i, entry in ipairs(questedWeaponSkills) do
        local upgrade, weaponSkill = unpack(entry)
        local isBought             = (upgrades[upgrade] or 0) > 0
        local isNew                = member:isCompanion() or not member:hasLearnedWeaponskill(weaponSkill)
        if isBought and isNew then
            member:addLearnedWeaponskill(weaponSkill)
            given = bit.bor(given, bit.lshift(1, i - 1))
        end
    end

    member:setCharVar(weaponSkillsVar, given)
end

-- What they learned by themselves stays
---@param member CBaseEntity
xi.roguelite.forgetWeaponSkills = function(member)
    local given = member:getCharVar(weaponSkillsVar)
    if given == 0 then
        return
    end

    for i, entry in ipairs(questedWeaponSkills) do
        if bit.band(given, bit.lshift(1, i - 1)) ~= 0 then
            member:delLearnedWeaponskill(entry[2])
        end
    end

    member:setCharVar(weaponSkillsVar, 0)
end
