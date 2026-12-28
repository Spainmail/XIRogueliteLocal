-----------------------------------
-- func: companion
-- desc: Makes, dresses and calls companions. See scripts/globals/companion.lua
-----------------------------------
---@type TCommand
local commandObj = {}

commandObj.cmdprops =
{
    permission = 0,
    parameters = 's'
}

local levelPermission = 1  -- GM level needed to set a companion's level
local maxItemId       = 32767

local races =
{
    ['humem'  ] = xi.race.HUME_M,
    ['humef'  ] = xi.race.HUME_F,
    ['elvaanm'] = xi.race.ELVAAN_M,
    ['elvaanf'] = xi.race.ELVAAN_F,
    ['tarum'  ] = xi.race.TARU_M,
    ['taruf'  ] = xi.race.TARU_F,
    ['mithra' ] = xi.race.MITHRA,
    ['galka'  ] = xi.race.GALKA,
}

-- In slot order
local slotNames =
{
    'main', 'sub', 'ranged', 'ammo', 'head', 'body', 'hands', 'legs',
    'feet', 'neck', 'waist', 'ear1', 'ear2', 'ring1', 'ring2', 'back',
}

local usage =
{
    '!companion list',
    '!companion new (name) (race) (job) {face 0-15}',
    'Races: humem humef elvaanm elvaanf tarum taruf mithra galka',
    '!companion call (name or all)',
    '!companion dismiss (name or all)',
    '!companion job (name) (main job) {support job, if they are turned on}',
    '!companion gear (name)',
    '!companion equip (name) (slot) (item name or id)',
    '!companion unequip (name) (slot or all)',
    'Slots: main sub ranged ammo head body hands legs feet neck waist ear1 ear2 ring1 ring2 back',
    '!companion delete (name)',
}

local function report(player, result, success)
    if result == xi.companion.result.OK then
        player:printToPlayer(success)
    else
        player:printToPlayer(xi.companion.resultText[result])
    end
end

local function describe(companion)
    local jobs = string.format('%s%d', xi.jobName[companion.mainJob][1], companion.mainLevel)
    if companion.subJob ~= xi.job.NONE then
        jobs = string.format('%s/%s%d', jobs, xi.jobName[companion.subJob][1], companion.subLevel)
    end

    return string.format('%s: %s, %d exp', companion.name, jobs, companion.exp)
end

local function parseJob(text)
    return xi.job[string.upper(text or '')]
end

local function parseSlot(text)
    local wanted = string.lower(text or '')
    for index, name in ipairs(slotNames) do
        if name == wanted then
            return index - 1
        end
    end

    return nil
end

local actions = {}

actions.list = function(player)
    local companions = player:getCompanions()
    if #companions == 0 then
        player:printToPlayer(string.format('You have no %s yet. Make one with !companion new.', xi.companion.label.PLURAL))
        return
    end

    for _, companion in ipairs(companions) do
        player:printToPlayer(describe(companion))
    end
end

actions.new = function(player, words)
    local race = races[string.lower(words[3] or '')]
    local job  = parseJob(words[4])
    if not race or not job then
        player:printToPlayer(usage[2])
        player:printToPlayer(usage[3])
        return
    end

    local success, reason = xi.companion.create(player, words[2], race, job, tonumber(words[5] or 0) or 0)
    if not success then
        player:printToPlayer(reason)
        return
    end

    player:printToPlayer('Done. Give them gear with !companion equip, then !companion call.')
end

actions.call = function(player, words, companion)
    if companion then
        local success, reason = xi.companion.call(player, companion)
        if not success then
            player:printToPlayer(reason)
        end

        return
    end

    local calledOut = {}
    for _, member in ipairs(player:getPartyWithTrusts()) do
        calledOut[member:getCompanionId()] = true
    end

    for _, candidate in ipairs(player:getCompanions()) do
        if not calledOut[candidate.id] then
            local success, reason = xi.companion.call(player, candidate)
            if not success then
                player:printToPlayer(reason)
                return
            end
        end
    end
end

actions.dismiss = function(player, words, companion)
    if companion then
        if not player:dismissCompanion(companion.id) then
            player:printToPlayer(string.format('%s is not here.', companion.name))
        end

        return
    end

    for _, candidate in ipairs(player:getCompanions()) do
        player:dismissCompanion(candidate.id)
    end
end

actions.job = function(player, words, companion)
    local mainJob = parseJob(words[3])
    local subJob  = words[4] and parseJob(words[4]) or xi.job.NONE
    if not mainJob or (words[4] and subJob == xi.job.NONE) then
        player:printToPlayer(usage[6])
        return
    end

    local success, reason = xi.companion.changeJobs(player, companion, mainJob, subJob)
    player:printToPlayer(success and 'Job changed. Each main job keeps its own gear.' or reason)
end

actions.gear = function(player, words, companion)
    player:printToPlayer(describe(companion))
    for index, name in ipairs(slotNames) do
        local item = GetReadOnlyItem(companion.gear[index - 1] or 0)
        if companion.gear[index - 1] and item then
            player:printToPlayer(string.format('%s: %s', name, item:getName()))
        end
    end
end

actions.equip = function(player, words, companion)
    -- Item names are saved like onion_sword
    local slot     = parseSlot(words[3])
    local itemText = string.lower(table.concat(words, '_', 4))
    local itemId   = tonumber(itemText) or GetItemIDByName(itemText)
    if
        not slot or
        itemId <= 0 or
        itemId > maxItemId
    then
        player:printToPlayer('No single slot and item match that. The full item name or its id works best.')
        player:printToPlayer(usage[8])
        return
    end

    report(player, player:equipCompanion(companion.id, slot, itemId), string.format('%s puts it on.', companion.name))
end

actions.unequip = function(player, words, companion)
    if words[3] == 'all' then
        for slot in pairs(companion.gear) do
            local result = player:unequipCompanion(companion.id, slot)
            if
                result ~= xi.companion.result.OK and
                result ~= xi.companion.result.SLOT_EMPTY -- went with the main weapon
            then
                player:printToPlayer(xi.companion.resultText[result])
                return
            end
        end

        player:printToPlayer(string.format('%s gives everything back.', companion.name))
        return
    end

    local slot = parseSlot(words[3])
    if not slot then
        player:printToPlayer(usage[9])
        return
    end

    report(player, player:unequipCompanion(companion.id, slot), string.format('%s gives it back.', companion.name))
end

actions.delete = function(player, words, companion)
    report(player, player:deleteCompanion(companion.id), string.format('%s is gone.', companion.name))
end

actions.level = function(player, words, companion)
    local level = tonumber(words[3] or '')
    if
        player:getGMLevel() < levelPermission or
        not level or
        level < 1 or
        level > 99
    then
        player:printToPlayer('Only a GM can do this: !companion level (name) (1-99)')
        return
    end

    report(player, player:setCompanionLevel(companion.id, level), 'Level set.')
end

local takesNoName = set{ 'list', 'new' }
local takesAll    = set{ 'call', 'dismiss' }

commandObj.onTrigger = function(player, input)
    if not xi.settings.main.ENABLE_COMPANIONS then
        player:printToPlayer('They are turned off on this server.')
        return
    end

    local words = {}
    for word in string.gmatch(input or '', '%S+') do
        table.insert(words, word)
    end

    local actionName = string.lower(words[1] or '')
    local action     = actions[actionName]
    if not action or (actionName ~= 'list' and not words[2]) then
        for _, line in ipairs(usage) do
            player:printToPlayer(line)
        end

        return
    end

    if takesNoName[actionName] or (takesAll[actionName] and words[2] == 'all') then
        action(player, words)
        return
    end

    local companion = xi.companion.find(player, words[2])
    if not companion then
        player:printToPlayer(xi.companion.resultText[xi.companion.result.NOT_FOUND])
        return
    end

    action(player, words, companion)
end

return commandObj
