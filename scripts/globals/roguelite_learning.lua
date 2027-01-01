-----------------------------------
-- What the player knows in roguelite runs
-- There is no shop for spells and the like, so everyone knows what their level allows. Companions learn by themselves,
-- see scripts/globals/companion_jobs.lua and src/map/utils/companionutils.cpp
-----------------------------------
require('scripts/globals/job_utils/corsair')
require('scripts/globals/roguelite_automaton')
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

---@param player CBaseEntity
xi.roguelite.learn = function(player)
    player:capAllSkills()
    learnSpells(player)

    for job, level in pairs({ [player:getMainJob()] = player:getMainLvl(), [player:getSubJob()] = player:getSubLvl() }) do
        if job == xi.job.COR then
            learnRolls(player, level)
        elseif job == xi.job.PUP then
            xi.roguelite.learnAutomatonParts(player, level)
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
