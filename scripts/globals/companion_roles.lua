-----------------------------------
-- What companions do in the party, and where they stand for it
-- Each job has a role of its own. Players can give another one, see scripts/globals/companion_orders.lua
-----------------------------------
require('scripts/globals/trust')
-----------------------------------
xi = xi or {}
xi.companion = xi.companion or {}
xi.companion.roles = xi.companion.roles or {}

-- The order is saved as a character variable
---@enum xi.companion.role
xi.companion.role =
{
    AUTO    = 0,
    TANK    = 1,
    OFFTANK = 2,
    FIGHTER = 3,
    SHOOTER = 4,
    HEALER  = 5,
    CASTER  = 6,
}

-- Mirrors CCompanionController::Place
---@enum xi.companion.place
xi.companion.place =
{
    ANYWHERE      = 0,
    NEAREST       = 1,
    BEHIND        = 2,
    SIDE          = 3,
    BEHIND_MEMBER = 4,
}

xi.companion.roles.orderVar = '[Companion]Role'

local currentVar = '[Companion]CurrentRole'
local bossVar    = '[Companion]Boss'

local longShot      = 25   -- Yalms. The server takes off what it needs to be able to shoot.
local lineTolerance  = 0.17 -- In radians, for Trick Attack

local tankOrder  = { [xi.job.PLD] = 2, [xi.job.RUN] = 3, [xi.job.NIN] = 4 }
local healerJobs = set{ xi.job.WHM, xi.job.RDM, xi.job.SCH }

xi.companion.roles.backLineJobs = set{ xi.job.WHM, xi.job.BLM, xi.job.SMN, xi.job.SCH, xi.job.GEO }

local fitting =
{
    [xi.companion.role.HEALER] = healerJobs,
    [xi.companion.role.CASTER] = set{ xi.job.BLM, xi.job.RDM, xi.job.BRD, xi.job.SMN, xi.job.SCH, xi.job.GEO },
}

---@param member CBaseEntity
---@param role xi.companion.role
---@return boolean
xi.companion.roles.fits = function(member, role)
    local job = member:getMainJob()
    if role == xi.companion.role.AUTO then
        return true
    elseif role == xi.companion.role.SHOOTER then
        return (job == xi.job.RNG or job == xi.job.COR) and xi.companion.roles.canShoot(member)
    elseif fitting[role] then
        return fitting[role][job] == true
    end

    return not xi.companion.roles.backLineJobs[job] and job ~= xi.job.RNG
end

---@param member CBaseEntity
---@return boolean
xi.companion.roles.canShoot = function(member)
    local weapon = member:getEquippedItem(xi.slot.RANGED)
    local ammo   = member:getEquippedItem(xi.slot.AMMO)
    if not weapon then
        return ammo ~= nil and ammo:getSkillType() == xi.skill.THROWING
    end

    local skill = weapon:getSkillType()
    if skill == xi.skill.THROWING then
        return true
    end

    return ammo ~= nil and (skill == xi.skill.ARCHERY or skill == xi.skill.MARKSMANSHIP)
end

-- What the player wants. An order that the job can't follow waits until it has one again that can.
---@param member CBaseEntity
---@return xi.companion.role
xi.companion.roles.getOrder = function(member)
    local role = member:isCompanion() and member:getCharVar(xi.companion.roles.orderVar) or xi.companion.role.AUTO

    return xi.companion.roles.fits(member, role) and role or xi.companion.role.AUTO
end

-- The lowest number tanks. Nil for those who never do. Players only tank with a job that is made for it.
local function getTankRank(member)
    local order = xi.companion.roles.getOrder(member)
    if order == xi.companion.role.TANK then
        return 1
    elseif order == xi.companion.role.OFFTANK then
        return 5
    elseif order ~= xi.companion.role.AUTO then
        return nil
    end

    local job = member:getMainJob()
    if tankOrder[job] then
        return tankOrder[job]
    elseif not member:isCompanion() then
        return nil
    elseif job == xi.job.WAR then
        return 6
    end

    return member:getSubJob() == xi.job.WAR and not xi.companion.roles.backLineJobs[job] and job ~= xi.job.RNG and 7 or nil
end

-- Whom the enemy should be after, of those who still stand
---@param member CBaseEntity
---@return CBaseEntity?
xi.companion.roles.getTank = function(member)
    local tank     = nil
    local bestRank = 99
    for _, other in ipairs(member:getPartyWithTrusts()) do
        if other:isAlive() and other:getZoneID() == member:getZoneID() then
            local rank = getTankRank(other)
            if rank and rank < bestRank then
                tank     = other
                bestRank = rank
            end
        end
    end

    return tank
end

---@param member CBaseEntity
---@return xi.companion.role
---@return CBaseEntity? tank
xi.companion.roles.get = function(member)
    local tank = xi.companion.roles.getTank(member)
    if tank and tank:getID() == member:getID() then
        return xi.companion.role.TANK, tank
    end

    local order = xi.companion.roles.getOrder(member)
    if order ~= xi.companion.role.AUTO then
        return order, tank
    end

    local job = member:getMainJob()
    if tankOrder[job] then
        return xi.companion.role.OFFTANK, tank
    elseif job == xi.job.RNG then
        return xi.companion.role.SHOOTER, tank
    elseif job == xi.job.WHM then
        return xi.companion.role.HEALER, tank
    elseif job == xi.job.SCH then
        for _, other in ipairs(member:getPartyWithTrusts()) do
            if other:getID() ~= member:getID() and healerJobs[other:getMainJob()] then
                return xi.companion.role.CASTER, tank
            end
        end

        return xi.companion.role.HEALER, tank
    elseif xi.companion.roles.backLineJobs[job] then
        return xi.companion.role.CASTER, tank
    end

    return xi.companion.role.FIGHTER, tank
end

---@param role xi.companion.role
---@return boolean
xi.companion.roles.isBackLine = function(role)
    return role == xi.companion.role.HEALER or role == xi.companion.role.CASTER
end

-- Whether the ability is up, or can be used at once
---@param member CBaseEntity
---@param abilityId xi.jobAbility
---@param effectId xi.effect
---@return boolean
xi.companion.roles.isReady = function(member, abilityId, effectId)
    return member:hasStatusEffect(effectId) or
        (member:knowsAbility(abilityId) and
        not member:hasRecast(xi.recast.ABILITY, GetAbility(abilityId):getRecastID()))
end

-- Whether the other one stands between the member and the enemy, as Trick Attack needs it
---@param member CBaseEntity
---@param other CBaseEntity
---@param target CBaseEntity
---@return boolean
xi.companion.roles.isInLine = function(member, other, target)
    if member:checkDistance(target) <= other:checkDistance(target) then
        return false
    end

    local center  = target:getPos()
    local mine    = member:getPos()
    local theirs  = other:getPos()
    local between = math.atan2(mine.z - center.z, mine.x - center.x) - math.atan2(theirs.z - center.z, theirs.x - center.x)

    return math.cos(between) >= math.cos(lineTolerance)
end

-- For enemies that only count as bosses where they are, such as those of a run
---@param mob CBaseEntity
xi.companion.roles.markBoss = function(mob)
    mob:setLocalVar(bossVar, 1)
end

-- Where to stand now. It changes with what is ready and with whom the party has left.
local function takePlace(member, target, role, tank)
    local place    = xi.companion.place.ANYWHERE
    local distance = xi.trust.movementType.MELEE
    local hasTank  = tank ~= nil and tank:getID() ~= member:getID()
    local spread   = nil

    if xi.companion.roles.isBackLine(role) then
        distance = xi.trust.movementType.NO_MOVE
    elseif role == xi.companion.role.TANK then
        place = xi.companion.place.NEAREST
    elseif
        role == xi.companion.role.SHOOTER and
        xi.companion.roles.canShoot(member)
    then
        -- In the middle of where the weapon has no penalty for the distance
        local sweetSpot = xi.combat.ranged.getSweetSpotByAttacker(member)
        distance = (sweetSpot[1] + sweetSpot[2]) / 2
        spread   = (sweetSpot[2] - sweetSpot[1]) / 2

        if hasTank and member:hasStatusEffect(xi.effect.DECOY_SHOT) then
            place = xi.companion.place.BEHIND_MEMBER
            if target and (target:isNM() or target:getLocalVar(bossVar) == 1) then
                distance = longShot
            end
        end
    elseif
        role == xi.companion.role.FIGHTER and
        hasTank and
        xi.companion.roles.isReady(member, xi.jobAbility.TRICK_ATTACK, xi.effect.TRICK_ATTACK)
    then
        place = xi.companion.place.BEHIND_MEMBER
    elseif
        role == xi.companion.role.FIGHTER and
        (member:getMainJob() == xi.job.THF or member:knowsAbility(xi.jobAbility.SNEAK_ATTACK))
    then
        place = xi.companion.place.BEHIND
    else
        place = xi.companion.place.SIDE
    end

    member:setCompanionDistance(distance, spread)
    member:setCompanionPlace(place, hasTank and tank:getID() or nil)
    member:setCompanionGuards(role == xi.companion.role.OFFTANK)
end

-- Called with the tactics that belong to the role
---@param member CBaseEntity
---@return xi.companion.role
xi.companion.roles.start = function(member)
    local role, tank = xi.companion.roles.get(member)
    member:setLocalVar(currentVar, role)
    takePlace(member, member:getTarget(), role, tank)

    return role
end

-- Called every two seconds
---@param member CBaseEntity
---@param target CBaseEntity?
---@return xi.companion.role
---@return CBaseEntity? tank
xi.companion.roles.update = function(member, target)
    local role, tank = xi.companion.roles.get(member)
    if role ~= member:getLocalVar(currentVar) then
        member:replanCompanion()
    end

    takePlace(member, target, role, tank)

    return role, tank
end
