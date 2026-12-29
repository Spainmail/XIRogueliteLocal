-----------------------------------
-- Bonus objectives of small rooms and boss arenas. Each has one at random, and nothing is lost without it.
-- The reward is a share of the job points of the room and one more option in its chest, see scripts/globals/roguelite.lua
-----------------------------------
require('scripts/globals/roguelite_rooms')

xi = xi or {}
xi.roguelite = xi.roguelite or {}

local roomType = xi.roguelite.roomType

local bonusShare = 0.25 -- Of the job points of the room
local findRange  = 6    -- Yalms from the secret chest
local hintRanges = { 15, 30 }

-- RAGING_AXE is shown as Raging Axe
local function getName(enum, value)
    for key, other in pairs(enum) do
        if other == value then
            local name = string.gsub(string.lower(key), '_', ' ')
            name       = string.gsub(name, '%f[%a]%a', string.upper)

            return name
        end
    end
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

-- make returns the objective, or nothing if this party can't do it here. update runs each second until it is done or failed.
xi.roguelite.bonusObjectives =
{
    {
        id       = 'nobody_falls',
        types    = { roomType.SMALL, roomType.MINI_BOSS },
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
            local spots = plan.area.secrets
            return
            {
                text     = 'Find the secret chest',
                isReward = true, -- The chest is all there is
                chest    = xi.roguelite.placeSecretChest(player, run, spots[math.randomInt(1, #spots)]),
            }
        end,

        update = function(player, run, objective)
            local distance = player:checkDistance(objective.chest.npc)
            if distance <= findRange or not objective.chest.isSecret then
                objective.text = 'Find the secret chest'
                xi.roguelite.revealChest(run, objective.chest)
                xi.roguelite.completeBonus(player, run, objective)
                return
            end

            objective.text = 'Find the secret chest'
            for _, range in ipairs(hintRanges) do
                if distance <= range then
                    objective.text = string.format('Find the secret chest (within %d yalms)', range)
                    return
                end
            end
        end,
    },

    {
        id       = 'skillchain',
        types    = { roomType.SMALL, roomType.MINI_BOSS },
        fromRoom = 2,

        make = function(player, run, plan)
            local chains = listSkillchains(player)
            if #chains == 0 then
                return
            end

            local chain = chains[math.randomInt(1, #chains)]
            return
            {
                text       = string.format('%s: %s, then %s', getName(xi.skillchainType, chain.type), getName(xi.weaponskill, chain.opener), getName(xi.weaponskill, chain.closer)),
                skillchain = chain.type,
            }
        end,

        update = function(player, run, objective)
            if objective.made then
                xi.roguelite.completeBonus(player, run, objective)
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
xi.roguelite.updateBonus = function(player, run)
    local objective = run.objectives[xi.roguelite.group.BONUS]
    if objective and not objective.done and not objective.failed then
        objective.bonus.update(player, run, objective)
    end
end

-- A weapon skill landed on an enemy. Only the first one of a skillchain leaves an effect without a tier.
---@param run table
---@param target CBaseEntity
xi.roguelite.checkSkillchain = function(run, target)
    local objective = run.objectives[xi.roguelite.group.BONUS]
    local effect    = target:getStatusEffect(xi.effect.SKILLCHAIN)
    if
        objective and
        objective.skillchain and
        effect and
        effect:getTier() > 0 and
        effect:getPower() == objective.skillchain
    then
        objective.made = true
    end
end
