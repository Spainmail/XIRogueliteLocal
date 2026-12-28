-----------------------------------
-- Companions
-- Party members a player makes, levels and dresses. They fight through the trust system.
-- Core part: src/map/utils/companionutils.h
-- How they fight: scripts/actions/spells/trust/companion.lua
-- Player commands: scripts/commands/companion.lua
-----------------------------------
require('scripts/globals/trust')
-----------------------------------
xi = xi or {}
xi.companion = xi.companion or {}

-- What players see. Rename the feature here.
xi.companion.label =
{
    SINGULAR = 'companion',
    PLURAL   = 'companions',
}

-- Mirrors companionutils::Result
---@enum xi.companion.result
xi.companion.result =
{
    OK               = 0,
    NOT_FOUND        = 1,
    INVALID_NAME     = 2,
    NAME_TAKEN       = 3,
    INVALID_LOOK     = 4,
    INVALID_JOB      = 5,
    CALLED_OUT       = 6,
    WEARS_GEAR       = 7,
    ITEM_MISSING     = 8,
    CANNOT_WEAR      = 9,
    LEVEL_TOO_LOW    = 10,
    NEEDS_DUAL_WIELD = 11,
    SLOT_CONFLICT    = 12,
    INVENTORY_FULL   = 13,
    SLOT_EMPTY       = 14,
    FAILED           = 15,
}

xi.companion.resultText =
{
    [xi.companion.result.NOT_FOUND       ] = 'You have no one by that name.',
    [xi.companion.result.INVALID_NAME    ] = 'Names are 3 to 15 letters, without spaces.',
    [xi.companion.result.NAME_TAKEN      ] = 'You already have someone with that name.',
    [xi.companion.result.INVALID_LOOK    ] = 'There is no such race or face. Faces go from 0 to 15.',
    [xi.companion.result.INVALID_JOB     ] = 'That is not a job, or the main and support jobs are the same.',
    [xi.companion.result.CALLED_OUT      ] = 'Dismiss them first.',
    [xi.companion.result.WEARS_GEAR      ] = 'They still hold gear. Take it back on every job first.',
    [xi.companion.result.ITEM_MISSING    ] = 'That item is not in your inventory, or you are using it.',
    [xi.companion.result.CANNOT_WEAR     ] = 'Their job or race can not wear that there.',
    [xi.companion.result.LEVEL_TOO_LOW   ] = 'Their level is too low for that.',
    [xi.companion.result.NEEDS_DUAL_WIELD] = 'They need Dual Wield for a second weapon.',
    [xi.companion.result.SLOT_CONFLICT   ] = 'That does not go with their main weapon.',
    [xi.companion.result.INVENTORY_FULL  ] = 'You can not take back what comes off. Make room, or put away your own copy of a rare item.',
    [xi.companion.result.SLOT_EMPTY      ] = 'There is nothing in that slot.',
    [xi.companion.result.FAILED          ] = 'That could not be saved. Nothing has changed.',
}

local maxPartySize  = 6
local jobLockedText = 'You have not unlocked that job.'

---@param player CBaseEntity
---@param name string
---@return TCompanion?
xi.companion.find = function(player, name)
    local wanted = string.lower(name)
    for _, companion in ipairs(player:getCompanions()) do
        if string.lower(companion.name) == wanted then
            return companion
        end
    end

    return nil
end

---@param player CBaseEntity
---@param name string
---@param race xi.race
---@param job xi.job
---@param face integer
---@return boolean success
---@return string? reason
xi.companion.create = function(player, name, race, job, face)
    if #player:getCompanions() >= xi.settings.main.COMPANION_ROSTER_LIMIT then
        return false, string.format('You can not have more than %d %s.', xi.settings.main.COMPANION_ROSTER_LIMIT, xi.companion.label.PLURAL)
    end

    if not player:hasJob(job) then
        return false, jobLockedText
    end

    local displayName = string.format('%s%s', string.upper(string.sub(name, 1, 1)), string.lower(string.sub(name, 2)))
    local result      = player:createCompanion(displayName, race, face, job)

    return result == xi.companion.result.OK, xi.companion.resultText[result]
end

-- Companions can only take jobs that their player has unlocked
---@param player CBaseEntity
---@param companion TCompanion
---@param mainJob xi.job
---@param subJob xi.job
---@return boolean success
---@return string? reason
xi.companion.changeJobs = function(player, companion, mainJob, subJob)
    if subJob ~= xi.job.NONE and not xi.settings.main.COMPANION_SUPPORT_JOBS then
        return false, 'They only have a main job.'
    end

    if
        not player:hasJob(mainJob) or
        (subJob ~= xi.job.NONE and not player:hasJob(subJob))
    then
        return false, jobLockedText
    end

    local result = player:setCompanionJobs(companion.id, mainJob, subJob)

    return result == xi.companion.result.OK, xi.companion.resultText[result]
end

-- The rules for calling a trust, without the permit and Rhapsody key items
---@param player CBaseEntity
---@return string? reason # nil if one more can be called
xi.companion.whyNotCall = function(player)
    if not xi.settings.main.ENABLE_COMPANIONS then
        return 'They are turned off on this server.'
    end

    if player:checkSoloPartyAlliance() == 2 then
        return 'You can not call them in an alliance.'
    end

    if not player:canUseMisc(xi.zoneMisc.TRUST) then
        return 'You can not call them in this area.'
    end

    local leader = player:getPartyLeader()
    if leader and leader:getID() ~= player:getID() then
        return 'Only the party leader can call them.'
    end

    if player:isSeekingParty() then
        return 'You can not call them while seeking a party.'
    end

    if player:hasEnmity() then
        return 'You can not call them while an enemy is after you.'
    end

    local partySize  = 0
    local calledOut  = 0
    for _, member in ipairs(player:getPartyWithTrusts()) do
        partySize = partySize + 1

        if member:isCompanion() then
            calledOut = calledOut + 1
        end
    end

    if
        partySize >= maxPartySize or
        calledOut >= xi.settings.main.COMPANION_PARTY_LIMIT
    then
        return 'Your party is full.'
    end

    local battlefield = xi.battlefield.contents[player:getBattlefieldID()]
    if
        (battlefield and not battlefield.allowTrusts) or
        not xi.trust.checkBattlefieldTrustCount(player)
    then
        return 'You can not call them in this battle.'
    end

    return nil
end

-- Everyone called out by this player gets what the player gets, unless knocked out
local function onExperience(player, mob, exp)
    local amount = math.floor(exp * xi.settings.main.COMPANION_EXP_RATE)
    if amount <= 0 then
        return
    end

    for _, member in ipairs(player:getPartyWithTrusts()) do
        local master = member:getMaster()
        if
            member:isCompanion() and
            member:isAlive() and
            master and
            master:getID() == player:getID()
        then
            local oldLevel, newLevel = player:addCompanionExp(member:getCompanionId(), amount)
            if newLevel > oldLevel then
                -- The new level can bring new abilities and spells
                member:removeAllGambits()
                xi.actions.spells.trust.companion.onMobSpawn(member)
                player:printToPlayer(string.format('%s reaches level %d!', member:getPacketName(), newLevel), xi.msg.channel.SYSTEM_3)
            end
        end
    end
end

---@param player CBaseEntity
---@param companion TCompanion
---@return boolean success
---@return string? reason
xi.companion.call = function(player, companion)
    local reason = xi.companion.whyNotCall(player)
    if reason then
        return false, reason
    end

    if not player:spawnCompanion(companion.id) then
        return false, string.format('%s is already here.', companion.name)
    end

    player:removeListener('COMPANION_EXP')
    player:addListener('EXPERIENCE_POINTS', 'COMPANION_EXP', onExperience)

    return true
end

-- Called companions come along to the next zone. Where they can't be called, they wait for one where they can.
---@param player CBaseEntity
xi.companion.onZoneIn = function(player)
    local called = {}
    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 then
            table.insert(called, companion)
        end
    end

    table.sort(called, function(a, b)
        return a.position < b.position
    end)

    for _, companion in ipairs(called) do
        xi.companion.call(player, companion)
    end
end
