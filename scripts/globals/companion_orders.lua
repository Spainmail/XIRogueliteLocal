-----------------------------------
-- What players tell their companions to do. Orders last until they are changed, also in the next zones.
-- Only staying ends with the zone. The two-hour ability and a weapon skill right now are used once.
-- Player command: scripts/commands/order.lua
-----------------------------------
require('scripts/globals/companion_roles')
require('scripts/globals/gambits')
require('scripts/globals/roguelite_rooms')
-----------------------------------
xi = xi or {}
xi.companion = xi.companion or {}
xi.companion.orders = xi.companion.orders or {}

local skillVar   = '[Companion]WeaponSkill' -- The id, or one of these
local skillAuto  = 0
local skillHold  = 65535
local staysVar   = '[Companion]Stays'
local twoHourVar = '[Companion]TwoHourTries'

local twoHourTries = 6 -- One every two seconds

-- These two are used on the enemy
local twoHoursOnEnemy = set{ xi.jobAbility.EAGLE_EYE_SHOT, xi.jobAbility.MIJIN_GAKURE }

xi.companion.orders.roleNames =
{
    [xi.companion.role.AUTO   ] = 'auto',
    [xi.companion.role.TANK   ] = 'tank',
    [xi.companion.role.OFFTANK] = 'offtank',
    [xi.companion.role.FIGHTER] = 'fighter',
    [xi.companion.role.SHOOTER] = 'shooter',
    [xi.companion.role.HEALER ] = 'healer',
    [xi.companion.role.CASTER ] = 'caster',
}

-- From fast_blade to Fast Blade
local function formatName(name)
    return (string.gsub(string.gsub(name, '_', ' '), '(%a)([%w\']*)', function(first, rest)
        return string.format('%s%s', string.upper(first), rest)
    end))
end

-- Nil for jobs and levels without one
local function getTwoHour(member)
    local abilityId = xi.roguelite.twoHourAbilities[member:getMainJob()]

    return abilityId and member:knowsAbility(abilityId) and GetAbility(abilityId) or nil
end

local function getRecast(member, ability)
    return member:getRecastLeft(xi.recast.ABILITY, ability:getRecastID())
end

local function refresh(player)
    local run = xi.roguelite.runs[player:getID()]
    if run then
        xi.roguelite.refreshWindow(player, run)
    end
end

-----------------------------------
-- The orders, by their name in the command. They return why not, or nil.
-----------------------------------

local orders = {}

orders.ws = function(member, value)
    if value == 'now' then
        if member:isDead() then
            return 'is knocked out.'
        elseif not member:isEngaged() then
            return 'is not fighting.'
        elseif member:getTP() < 1000 then
            return 'needs 1000 TP for that.'
        elseif #member:getCompanionWeaponSkills() == 0 then
            return 'knows no weapon skill for that weapon.'
        end

        member:useCompanionWeaponSkill()
        return nil
    end

    local chosen = (value == 'auto' and skillAuto) or (value == 'hold' and skillHold) or nil
    if not chosen then
        local wanted = string.gsub(value, '[%s_]+', '_')
        for _, skill in ipairs(member:getCompanionWeaponSkills()) do
            if skill.id == tonumber(value) or string.lower(skill.name) == wanted then
                chosen = skill.id
            end
        end
    end

    if not chosen then
        return 'can\'t use that weapon skill with that weapon.'
    end

    member:setCharVar(skillVar, chosen)
    xi.companion.orders.apply(member)
    return nil
end

orders['2hr'] = function(member)
    local ability = getTwoHour(member)
    if not ability then
        return 'has no two-hour ability.'
    elseif member:isDead() then
        return 'is knocked out.'
    end

    local recast = getRecast(member, ability)
    if recast > 0 then
        return string.format('can use %s again in %d:%02d.', formatName(ability:getName()), math.floor(recast / 60), recast % 60)
    elseif twoHoursOnEnemy[ability:getID()] and not member:isEngaged() then
        return 'is not fighting.'
    end

    -- Nobody uses abilities while resting
    member:delStatusEffect(xi.effect.HEALING)
    member:setLocalVar(twoHourVar, twoHourTries)
    return nil
end

orders.stay = function(member)
    member:setLocalVar(staysVar, 1)
    member:setCompanionStays(true)
    return nil
end

orders.follow = function(member)
    member:setLocalVar(staysVar, 0)
    member:setCompanionStays(false)
    return nil
end

orders.role = function(member, value)
    for role, name in pairs(xi.companion.orders.roleNames) do
        if name == value then
            if not xi.companion.roles.fits(member, role) then
                return 'can\'t do that with their job and weapon.'
            end

            member:setCharVar(xi.companion.roles.orderVar, role)
            member:replanCompanion()
            return nil
        end
    end

    return 'knows no such role.'
end

-----------------------------------
-- For the command and the window
-----------------------------------

---@param what string
---@return boolean
xi.companion.orders.exists = function(what)
    return orders[what] ~= nil
end

-- The companions that are out, in the order of the party
---@param player CBaseEntity
---@return CBaseEntity[]
xi.companion.orders.listMembers = function(player)
    local members = {}
    for _, member in ipairs(player:getPartyWithTrusts()) do
        local leader = member:isCompanion() and member:getPartyLeader()
        if
            leader and
            leader:getID() == player:getID() and
            member:getZoneID() == player:getZoneID()
        then
            table.insert(members, member)
        end
    end

    return members
end

---@param player CBaseEntity
---@param members CBaseEntity[]
---@param what string
---@param value string
xi.companion.orders.give = function(player, members, what, value)
    for _, member in ipairs(members) do
        local reason = orders[what](member, value)
        if reason then
            player:printToPlayer(string.format('%s %s', member:getName(), reason), xi.msg.channel.SYSTEM_3)
        end
    end

    refresh(player)
end

-- Part of the tactics, which forget them
---@param member CBaseEntity
xi.companion.orders.apply = function(member)
    local skill = member:getCharVar(skillVar)
    member:setCompanionWeaponSkill(skill)

    if skill == skillHold then
        member:setTrustTPSkillSettings(ai.tp.HOLD, ai.s.HIGHEST)
        return
    end

    -- Waits a little for a skillchain to close
    member:setTrustTPSkillSettings(ai.tp.CLOSER_UNTIL_TP, ai.s.HIGHEST, 1500)
end

---@param member CBaseEntity
---@param target CBaseEntity?
---@return boolean used
xi.companion.orders.act = function(member, target)
    local tries = member:getLocalVar(twoHourVar)
    if tries == 0 then
        return false
    end

    local ability = getTwoHour(member)
    local player  = member:getPartyLeader()
    if not ability or not player then
        member:setLocalVar(twoHourVar, 0)
        return false
    end

    if getRecast(member, ability) > 0 then
        member:setLocalVar(twoHourVar, 0)
        refresh(player)
        return false
    end

    member:setLocalVar(twoHourVar, tries - 1)
    if tries == 1 then
        player:printToPlayer(string.format('%s could not use %s.', member:getName(), formatName(ability:getName())), xi.msg.channel.SYSTEM_3)
        return false
    end

    local abilityTarget = twoHoursOnEnemy[ability:getID()] and target or member
    if twoHoursOnEnemy[ability:getID()] and not target then
        return false
    end

    member:useJobAbility(ability:getID(), abilityTarget)
    return true
end

---@param member CBaseEntity
---@return table
xi.companion.orders.describe = function(member)
    local skills = {}
    local chosen = member:getCharVar(skillVar)
    local ws     = chosen == skillHold and 'hold' or 'auto'
    for _, skill in ipairs(member:getCompanionWeaponSkills()) do
        table.insert(skills, { id = skill.id, name = formatName(skill.name) })

        if skill.id == chosen then
            ws = skill.id
        end
    end

    local roles = {}
    for role = xi.companion.role.AUTO, xi.companion.role.CASTER do
        if xi.companion.roles.fits(member, role) then
            table.insert(roles, xi.companion.orders.roleNames[role])
        end
    end

    local twoHourId = xi.roguelite.twoHourAbilities[member:getMainJob()]
    local twoHour   = nil
    if twoHourId then
        local ability = getTwoHour(member)
        twoHour =
        {
            id     = twoHourId,
            name   = formatName(GetAbility(twoHourId):getName()),
            recast = ability and getRecast(member, ability) or nil,
        }
    end

    local currentRole = xi.companion.roles.get(member)

    return
    {
        ws      = ws,
        skills  = skills,
        stay    = member:getLocalVar(staysVar) == 1,
        role    = xi.companion.orders.roleNames[xi.companion.roles.getOrder(member)],
        doing   = xi.companion.orders.roleNames[currentRole],
        roles   = roles,
        twoHour = twoHour,
    }
end
