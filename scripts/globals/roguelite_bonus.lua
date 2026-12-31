-----------------------------------
-- Bonus objectives of small rooms and boss arenas. Each has one at random, and nothing is lost without it.
-- The reward is a share of the job points of the room and one more option in its chest, see scripts/globals/roguelite.lua
-----------------------------------
require('scripts/globals/roguelite_rooms')
require('scripts/globals/roguelite_bosses')

xi = xi or {}
xi.roguelite = xi.roguelite or {}

local roomType = xi.roguelite.roomType

local bonusShare = 0.25 -- Of the job points of the room
local findRange  = 6    -- Yalms from the Hidden Coffer
local hintRanges = { 15, 30 }

local bountyLevels = 2 -- Above the other enemies
local bountyHP     = 2 -- Times that of the others
local bountyNames  = { 'Grim Ossa', 'Scarred Brakk', 'Bloody Tibb', 'Howling Vesk', 'One-eyed Korr', 'Old Gnasher', 'Mad Mirelle', 'Silent Dorn' }

local weaknessHits = 3

-- The first spells of each element that burst. Knowing one is enough.
local nukes =
{
    [xi.element.FIRE   ] = { xi.magic.spell.FIRE,     xi.magic.spell.FIRE_II     },
    [xi.element.ICE    ] = { xi.magic.spell.BLIZZARD, xi.magic.spell.BLIZZARD_II },
    [xi.element.WIND   ] = { xi.magic.spell.AERO,     xi.magic.spell.AERO_II     },
    [xi.element.EARTH  ] = { xi.magic.spell.STONE,    xi.magic.spell.STONE_II    },
    [xi.element.THUNDER] = { xi.magic.spell.THUNDER,  xi.magic.spell.THUNDER_II  },
    [xi.element.WATER  ] = { xi.magic.spell.WATER,    xi.magic.spell.WATER_II    },
    [xi.element.LIGHT  ] = { xi.magic.spell.BANISH,   xi.magic.spell.BANISH_II   },
}

-- What each avatar is weak to, by its own element
local weaknesses =
{
    [xi.element.FIRE   ] = xi.element.WATER,
    [xi.element.ICE    ] = xi.element.FIRE,
    [xi.element.WIND   ] = xi.element.ICE,
    [xi.element.EARTH  ] = xi.element.WIND,
    [xi.element.THUNDER] = xi.element.EARTH,
    [xi.element.WATER  ] = xi.element.THUNDER,
}

-- Companions with these jobs cast on a skillchain by themselves, see scripts/globals/companion_tactics.lua
local burstJobs = { xi.job.BLM, xi.job.RDM, xi.job.SCH, xi.job.GEO }

local function knowsNuke(member, element)
    for _, spell in ipairs(nukes[element]) do
        if member:hasSpell(spell) then
            return true
        end
    end

    return false
end

-- What the player and one companion can make together, in either order. Mages stay back and don't use weapon skills.
local function listSkillchains(player)
    local chains = {}

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if
            member:isCompanion() and
            not xi.companion.tactics.backLineJobs[member:getMainJob()]
        then
            for _, chain in ipairs(player:getSkillchainsWith(member)) do
                table.insert(chains, chain)
            end

            for _, chain in ipairs(member:getSkillchainsWith(player)) do
                table.insert(chains, chain)
            end
        end
    end

    return chains
end

-- The party has to make a skillchain, and someone has to know a spell for it
local function canBurst(player)
    for _, chain in ipairs(listSkillchains(player)) do
        for element in pairs(nukes) do
            if xi.data.element.skillchainElementTable[element][chain.type] > 0 then
                for _, member in ipairs(xi.roguelite.getMembers(player)) do
                    if
                        (not member:isCompanion() or utils.contains(member:getMainJob(), burstJobs)) and
                        knowsNuke(member, element)
                    then
                        return true
                    end
                end
            end
        end
    end

    return false
end

-- make returns the objective, or nothing if this party can't do it here. update runs each second until it is done or failed.
xi.roguelite.bonusObjectives =
{
    {
        id       = 'nobody_falls',
        types    = { roomType.SMALL, roomType.MINI_BOSS, roomType.BOSS },
        fromRoom = 1,

        make = function(player, run, plan)
            return { text = 'Nobody falls' }
        end,

        update = function(player, run, objective)
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                if member:getHP() <= 0 then
                    objective.failed = true
                    player:printToPlayer(string.format('%s fell. The bonus objective failed.', member:getName()), xi.msg.channel.SYSTEM_3)
                    return
                end
            end

            if run.state == xi.roguelite.state.CLEARED then
                xi.roguelite.completeBonus(player, run, objective)
            end
        end,
    },

    {
        id       = 'secret_chest',
        types    = { roomType.SMALL },
        fromRoom = 1,

        make = function(player, run, plan)
            local spots = plan.secrets
            return
            {
                text     = 'Find the Hidden Coffer',
                isReward = true, -- The chest is all there is
                chest    = xi.roguelite.placeSecretChest(player, run, spots[math.randomInt(1, #spots)]),
            }
        end,

        update = function(player, run, objective)
            local distance = player:checkDistance(objective.chest.npc)
            if distance <= findRange or not objective.chest.isSecret then
                objective.text = 'Find the Hidden Coffer'
                xi.roguelite.revealChest(run, objective.chest)
                xi.roguelite.completeBonus(player, run, objective)
                return
            end

            objective.text = 'Find the Hidden Coffer'
            for _, range in ipairs(hintRanges) do
                if distance <= range then
                    objective.text = string.format('Find the Hidden Coffer (within %d yalms)', range)
                    return
                end
            end
        end,
    },

    {
        id       = 'skillchain',
        types    = { roomType.SMALL, roomType.MINI_BOSS, roomType.BOSS },
        fromRoom = 2,

        make = function(player, run, plan)
            local chains = listSkillchains(player)
            if #chains == 0 then
                return
            end

            -- How to make it is for the player to find out
            local chain = chains[math.randomInt(1, #chains)]
            local name
            for key, value in pairs(xi.skillchainType) do
                if value == chain.type then
                    name = key
                end
            end

            return
            {
                text       = string.format('Perform %s %s skillchain', string.find(name, '^[AEIOU]') and 'an' or 'a', (string.gsub(string.lower(name), '^%l', string.upper))),
                skillchain = chain.type,
            }
        end,

        update = function(player, run, objective)
            if objective.made then
                xi.roguelite.completeBonus(player, run, objective)
            end
        end,
    },

    {
        id       = 'magic_burst',
        types    = { roomType.SMALL, roomType.MINI_BOSS, roomType.BOSS },
        fromRoom = 4,

        make = function(player, run, plan)
            if canBurst(player) then
                return { text = 'Land a magic burst', wantsBurst = true }
            end
        end,

        update = function(player, run, objective)
            if objective.made then
                xi.roguelite.completeBonus(player, run, objective)
            end
        end,
    },

    {
        id       = 'bounty',
        types    = { roomType.SMALL },
        fromRoom = 2,

        make = function(player, run, plan)
            local name = bountyNames[math.randomInt(1, #bountyNames)]
            if xi.roguelite.spawnBounty(player, plan, name, bountyLevels, bountyHP) then
                return { text = string.format('Defeat the bounty: %s', name) }
            end
        end,

        update = function(player, run, objective, left)
            if not left[xi.roguelite.group.BONUS] then
                xi.roguelite.completeBonus(player, run, objective)
            end
        end,
    },

    {
        id       = 'none_standing',
        types    = { roomType.SMALL },
        fromRoom = 1,

        make = function(player, run, plan)
            return { text = 'Leave none standing' }
        end,

        update = function(player, run, objective, left)
            local enemies = left[xi.roguelite.group.MAIN]
            if not enemies then
                xi.roguelite.completeBonus(player, run, objective)
                return
            end

            objective.needed = #enemies
        end,
    },

    {
        id       = 'clock',
        types    = { roomType.SMALL, roomType.MINI_BOSS, roomType.BOSS },
        fromRoom = 1,

        make = function(player, run, plan)
            local seconds = math.floor(run.clock.limit * xi.roguelite.zoneTime.clockShare / 10) * 10
            return { text = string.format('Beat the clock: finish within %s', xi.roguelite.formatTime(seconds)), seconds = seconds }
        end,

        update = function(player, run, objective)
            if xi.roguelite.getElapsed(run) > objective.seconds then
                objective.failed = true
                player:printToPlayer('The bonus objective failed, because the time for it is up.', xi.msg.channel.SYSTEM_3)
            elseif run.state == xi.roguelite.state.CLEARED then
                xi.roguelite.completeBonus(player, run, objective)
            end
        end,
    },

    {
        id       = 'weakness',
        types    = { roomType.MINI_BOSS },
        fromRoom = 1,

        make = function(player, run, plan)
            local boss    = xi.roguelite.bosses[plan.boss]
            local element = weaknesses[boss.element]
            if element and knowsNuke(player, element) then
                return { text = string.format('Hit %s with its weakness', boss.name), element = element, needed = weaknessHits }
            end
        end,

        update = function(player, run, objective)
            if objective.needed <= 0 then
                xi.roguelite.completeBonus(player, run, objective)
            elseif run.state == xi.roguelite.state.CLEARED then
                objective.failed = true
            end
        end,
    },

    {
        id       = 'finish',
        types    = { roomType.MINI_BOSS },
        fromRoom = 1,

        make = function(player, run, plan)
            -- Maat and the masters stop the fight before they are beaten
            if not xi.roguelite.bosses[plan.boss].givesUp then
                return { text = 'Finish the boss with a weapon skill or a skillchain', wantsFinish = true }
            end
        end,

        update = function(player, run, objective)
            if objective.made then
                xi.roguelite.completeBonus(player, run, objective)
            elseif run.state == xi.roguelite.state.CLEARED then
                objective.failed = true
            end
        end,
    },
}

-- Picks one for the room, but not the same twice in a row
---@param player CBaseEntity
---@param run table
---@param plan table
xi.roguelite.addBonus = function(player, run, plan)
    local open = {}
    for _, bonus in ipairs(xi.roguelite.bonusObjectives) do
        if
            utils.contains(plan.room.type, bonus.types) and
            run.room >= bonus.fromRoom and
            run.lastBonus ~= bonus.id
        then
            table.insert(open, bonus)
        end
    end

    for _, bonus in ipairs(utils.shuffle(open)) do
        local objective = bonus.make(player, run, plan)
        if objective then
            objective.bonus  = bonus
            objective.points = not objective.isReward and math.floor(plan.room.points * bonusShare) or nil
            run.lastBonus    = bonus.id

            run.objectives[xi.roguelite.group.BONUS] = objective
            return
        end
    end
end

---@param player CBaseEntity
---@param run table
---@param left table<integer, CBaseEntity[]> The enemies of each group
xi.roguelite.updateBonus = function(player, run, left)
    local objective = run.objectives[xi.roguelite.group.BONUS]
    if objective and not objective.done and not objective.failed then
        objective.bonus.update(player, run, objective, left)
    end
end

-- A weapon skill or a skillchain did damage to an enemy
---@param run table
---@param target CBaseEntity
xi.roguelite.checkFinish = function(run, target)
    local objective = run.objectives[xi.roguelite.group.BONUS]

    -- Of several bosses, the last one counts. It is still in needed until its death.
    local bossesLeft = run.objectives[xi.roguelite.group.MAIN].needed or 1
    if
        objective and
        objective.wantsFinish and
        target:getHP() <= 0 and
        bossesLeft <= 1
    then
        objective.made = true
    end
end

-- A weapon skill landed on an enemy. Only the first one of a skillchain leaves an effect without a tier.
---@param run table
---@param target CBaseEntity
xi.roguelite.checkWeaponskill = function(run, target)
    local objective = run.objectives[xi.roguelite.group.BONUS]
    if not objective then
        return
    end

    xi.roguelite.checkFinish(run, target)

    local effect = target:getStatusEffect(xi.effect.SKILLCHAIN)
    if
        objective.skillchain and
        effect and
        effect:getTier() > 0 and
        effect:getPower() == objective.skillchain
    then
        objective.made = true
    end
end

-- A spell landed on an enemy
---@param run table
---@param target CBaseEntity
---@param caster CBaseEntity
---@param spell CSpell
xi.roguelite.checkSpell = function(run, target, caster, spell)
    local objective = run.objectives[xi.roguelite.group.BONUS]
    local element   = spell:getElement()
    if
        not objective or
        not caster:isPC() or
        not nukes[element] or
        not utils.contains(spell:getSkillType(), { xi.skill.ELEMENTAL_MAGIC, xi.skill.DIVINE_MAGIC })
    then
        return
    end

    if
        objective.wantsBurst and
        xi.combat.magicBurst.getMagicBurstTier(target, element) > 0
    then
        objective.made = true
    elseif objective.element == element and not caster:isCompanion() then
        objective.needed = objective.needed - 1
    end
end
