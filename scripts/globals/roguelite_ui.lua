-----------------------------------
-- Tells the run window of the game client what to show
-- The window is an Ashita add-on, see launcher/addons/roguelite and docs/roguelite_runs.md
-----------------------------------
local ffi = require('ffi')

xi = xi or {}
xi.roguelite = xi.roguelite or {}

local windowVar = 'RogueliteWindow' -- Local variable: the add-on is there. It asks again in every zone.

-- The state is text: a record on each line, with tabs between its fields. It goes out in pieces, in packets that
-- the game doesn't know and the add-on keeps from it. Both sides need the same version.
local version   = 1
local packetId  = 0x1F0
local pieceSize = 480

-- The packet of the wide scan that places its marker, and what it says
local trackingId    = 0x0F5
local trackingState = { START = 1, STOP = 3 }

local clockInterval = 30 -- Seconds between two messages about the time

local shopRange = 10 -- Yalms from the shopkeeper, before the shop window closes

-- What was sent last, by player id. The state goes out in parts, and only those that changed.
---@type table<integer, { parts: table<string, { text: string, revision: integer }>, list: string }>
local sent = {}

-- The same for the distances
---@type table<integer, string>
local sentNear = {}

-- For what changes with every fight
---@type table<integer, string>
local sentLive = {}

-- And for the long names of enemies
---@type table<integer, string>
local sentNames = {}

-- The effects whose icons stand for two-hour abilities. Some have no effect of their own, and get a similar one.
---@type table<xi.job, xi.effect>
local twoHourIcons =
{
    [xi.job.WAR] = xi.effect.MIGHTY_STRIKES,
    [xi.job.MNK] = xi.effect.HUNDRED_FISTS,
    [xi.job.WHM] = xi.effect.REGEN,
    [xi.job.BLM] = xi.effect.MANAFONT,
    [xi.job.RDM] = xi.effect.CHAINSPELL,
    [xi.job.THF] = xi.effect.PERFECT_DODGE,
    [xi.job.PLD] = xi.effect.INVINCIBLE,
    [xi.job.DRK] = xi.effect.BLOOD_WEAPON,
    [xi.job.BST] = xi.effect.BEAST_ROLL,
    [xi.job.BRD] = xi.effect.SOUL_VOICE,
    [xi.job.RNG] = xi.effect.SHARPSHOT,
    [xi.job.SAM] = xi.effect.MEIKYO_SHISUI,
    [xi.job.NIN] = xi.effect.COPY_IMAGE,
    [xi.job.DRG] = xi.effect.SPIRIT_SURGE,
    [xi.job.SMN] = xi.effect.ASTRAL_FLOW,
    [xi.job.BLU] = xi.effect.AZURE_LORE,
    [xi.job.COR] = xi.effect.CORSAIRS_ROLL,
    [xi.job.PUP] = xi.effect.OVERDRIVE,
    [xi.job.DNC] = xi.effect.TRANCE,
    [xi.job.SCH] = xi.effect.TABULA_RASA,
}

-- When each companion can use the two-hour ability again, by their id
---@type table<integer, integer>
local twoHourReady = {}

-- Counts the messages, so that pieces of two are never mixed
local serial = 0

-- And the versions of all parts
local revision = 0

local roomNames =
{
    [xi.roguelite.roomType.SMALL]     = 'Mission',
    [xi.roguelite.roomType.OPEN]      = 'Adventure',
    [xi.roguelite.roomType.MINI_BOSS] = 'Boss',
    [xi.roguelite.roomType.BOSS]      = 'Chapter Boss',
}

-- Purchased upgrades in the order they are shown, with the ids of xi.roguelite.upgradeMods
local purchased =
{
    { 'max_hp',                  'Max HP +%d',                   xi.effect.MAX_HP_BOOST },
    { 'max_mp',                  'Max MP +%d',                   xi.effect.MAX_MP_BOOST },
    { 'str',                     'STR +%d',                      xi.effect.STR_BOOST },
    { 'dex',                     'DEX +%d',                      xi.effect.DEX_BOOST },
    { 'vit',                     'VIT +%d',                      xi.effect.VIT_BOOST },
    { 'agi',                     'AGI +%d',                      xi.effect.AGI_BOOST },
    { 'int',                     'INT +%d',                      xi.effect.INT_BOOST },
    { 'mnd',                     'MND +%d',                      xi.effect.MND_BOOST },
    { 'chr',                     'CHR +%d',                      xi.effect.CHR_BOOST },
    { 'critical_hit_rate',       'Critical hit rate +%d%%',      xi.effect.ROGUES_ROLL },
    { 'enemy_critical_hit_rate', 'Enemy critical hit rate -%d%%', xi.effect.BLINK },
    { 'spell_interruption_rate', 'Spell interruption -%d%%',     xi.effect.AQUAVEIL },
    { 'exp',                     'EXP +%d%%',                    0 }, -- No icon says it, so the window shows the letters
}

-- The effect of several copies together. Each text has the number that grows first.
local function getTotal(upgrade, copies)
    if upgrade.getText then
        return upgrade.getText(copies)
    end

    local text = string.gsub(upgrade.text, '%d+', function(number)
        return tostring(tonumber(number) * copies)
    end, 1)

    return text
end

-- The enum has no apostrophes
local zoneNames =
{
    [xi.zone.BALGAS_DAIS]            = 'Balga\'s Dais',
    [xi.zone.GHOYUS_REVERIE]         = 'Ghoyu\'s Reverie',
    [xi.zone.MIDDLE_DELKFUTTS_TOWER] = 'Middle Delkfutt\'s Tower',
    [xi.zone.OUTER_RAKAZNAR]         = 'Outer Ra\'Kaznar',
    [xi.zone.QUBIA_ARENA]            = 'Qu\'Bia Arena',
}

-- From the enum, because a zone isn't loaded before someone enters it
local function getZoneName(zoneId)
    if zoneNames[zoneId] then
        return zoneNames[zoneId]
    end

    for name, id in pairs(xi.zone) do
        if id == zoneId then
            local words = string.gsub(name, '(%a)(%a*)', function(first, rest)
                return first .. string.lower(rest)
            end)

            return (string.gsub(string.gsub(words, '_', ' '), ' Of ', ' of '))
        end
    end

    return ''
end

local function getJobName(jobId)
    for name, id in pairs(xi.job) do
        if id == jobId then
            return name
        end
    end
end

-- Which piece of the found armor an item is, or 0 for one of their own. Only the augments tell two of the same apart.
---@param run table
---@param item CItem A piece of equipment
---@return integer index
local function findFound(run, item)
    for index, entry in ipairs(run.found) do
        if entry.item == item:getID() then
            local packed    = xi.roguelite.packAugments(entry.augments).augments
            local isTheSame = true
            for i = 1, 4 do
                local augment  = item:getAugment(i - 1)
                local expected = packed[i] or { id = 0, value = 0 }
                isTheSame      = isTheSame and augment[1] == expected.id and augment[2] == expected.value
            end

            if isTheSame then
                return index
            end
        end
    end

    return 0
end

---@param player CBaseEntity
---@param run table
---@param entry table In run.found
---@return boolean
xi.roguelite.isWornByPlayer = function(player, run, entry)
    for slot = xi.slot.MAIN, xi.slot.BACK do
        local item = player:getEquippedItem(slot)
        if item and run.found[findFound(run, item)] == entry then
            return true
        end
    end

    return false
end

-- What the player can put on now, as in the equipment menu of the game. The add-on knows which slots an item fits.
local function describeBag(add, run, player)
    for index = 1, player:getContainerSize(xi.inv.INVENTORY) do
        local item = player:getStorageItem(xi.inv.INVENTORY, index, 255)
        if
            item and
            player:canEquipItem(item:getID(), true) and
            xi.roguelite.mayEquip(player, item:getID())
        then
            add('bag', index, item:getID(), findFound(run, item), item:getReqLvl())
        end
    end
end

-- What they wear, and which of the found armor they can wear. The player is first, who wears things from the bag.
local function describeMember(add, run, member)
    local fitting = {}
    for index, entry in ipairs(run.found) do
        if member:canEquipItem(entry.item, true) then
            table.insert(fitting, index)
        end
    end

    local isPlayer = not member:isCompanion()
    add(
        isPlayer and 'player' or 'companion',
        member:getID(),
        member:getName(),
        table.concat(fitting, ','),
        getJobName(member:getMainJob()),
        member:getMainLvl(),
        member:hasTrait(xi.trait.DUAL_WIELD) and 1 or 0
    )

    for slot = xi.slot.MAIN, xi.slot.BACK do
        local item = member:getEquippedItem(slot)
        if item then
            local found = 0
            if isPlayer then
                found = findFound(run, item)
            else
                local worn = xi.roguelite.getWornFound(member, run, slot)
                for index, entry in ipairs(run.found) do
                    if worn == entry then
                        found = index
                    end
                end
            end

            add('worn', slot, item:getID(), found, item:getSlotID(), item:getReqLvl())
        end
    end
end

local function send(player, text)
    local pieces = math.ceil(#text / pieceSize)
    serial       = (serial + 1) % 256

    for piece = 1, pieces do
        local part = string.sub(text, (piece - 1) * pieceSize + 1, piece * pieceSize)
        part       = part .. string.rep('\0', -#part % 4) -- The size counts in fours

        local packet = { bit.band(packetId, 0xFF), bit.bor((#part + 8) / 2, bit.rshift(packetId, 8)), 0, 0, version, serial, piece, pieces }
        for i = 1, #part do
            table.insert(packet, string.byte(part, i))
        end

        player:sendDebugPacket(packet)
    end
end

-- The marker of the wide scan, on the map and the compass of the game. The add-on also draws an arrow of its own.
local function sendMarker(player, markerState, mob)
    local pos    = mob and mob:getPos() or { x = 0, y = 0, z = 0 }
    local bytes  = ffi.cast('const uint8_t*', ffi.new('float[3]', pos.x, pos.y, pos.z))
    local index  = mob and mob:getTargID() or 0
    local packet = { trackingId, 10, 0, 0 }
    for i = 0, 11 do
        table.insert(packet, bytes[i])
    end

    for _, byte in ipairs({ 1, 0, bit.band(index, 0xFF), bit.rshift(index, 8), markerState, 0, 0, 0 }) do -- The level is first
        table.insert(packet, byte)
    end

    -- The size counts in fours, above the last bit of the id
    packet[2] = #packet / 2
    player:sendDebugPacket(packet)
end

-- The game cuts names off, and the packets have no room for more. The add-on writes these into the game.
local function sendNames(player, run)
    local lines = {}
    for targetId, name in pairs(run.longNames) do
        table.insert(lines, string.format('name\t%d\t%s\t%s', targetId, name.short, name.long))
    end

    table.sort(lines)
    local text = table.concat(lines, '\n')
    if text ~= '' and sentNames[player:getID()] ~= text then
        sentNames[player:getID()] = text
        send(player, text)
    end
end

-- Moves the marker to the nearest enemy of the objective that the player wants to see
local function updateMarker(player, run, left)
    local tracked = run.tracked
    if not tracked then
        return
    end

    local nearest
    for _, mob in ipairs(tracked.visit == run.visit and xi.roguelite.getGoals(run, left, tracked.id) or {}) do
        if not nearest or player:checkDistance(mob) < player:checkDistance(nearest) then
            nearest = mob
        end
    end

    if nearest then
        local pos = nearest:getPos()
        sendMarker(player, trackingState.START, nearest)
        send(player, string.format('mark\t%.1f\t%.1f\t%.1f', pos.x, pos.y, pos.z))
    else
        run.tracked = nil
        sendMarker(player, trackingState.STOP)
        send(player, 'mark')
    end
end

local function describeObjectives(add, run)
    for id = xi.roguelite.group.MAIN, table.maxn(run.objectives) do
        local objective = run.objectives[id]
        if objective then
            local isTracked = run.tracked and run.tracked.visit == run.visit and run.tracked.id == id
            add('objective', objective.text, objective.done and 1 or 0, objective.points or 0, id, isTracked and 1 or 0, objective.failed and 1 or 0)
        end
    end
end

-- The chests of this zone
local function describeChests(add, run)
    for index, chest in ipairs(run.chests) do
        if chest.visit == run.visit and not chest.taken then
            add('chest', index, chest.hasAttachments and 'Attachment' or 'Boon')
            for _, upgrade in ipairs(xi.roguelite.getOptions(run, chest)) do
                add('option', upgrade.name, xi.roguelite.describeUpgrade(run, upgrade), upgrade.rarity, run.copies[upgrade.id] or 0)
            end
        end
    end

    for index, chest in ipairs(run.gearChests) do
        if chest.visit == run.visit and not chest.taken then
            add('gearchest', index, #chest.pieces)
        end
    end
end

-- The armor of the whole run
local function describeArmor(add, run)
    -- Levels are sent too, because some jugs have a lower one than in the files of the game
    -- Only the augments, because the add-on shows the stats of the item from the files of the game
    for _, entry in ipairs(run.found) do
        add('armor', entry.name, xi.roguelite.describeAugments(entry.augments), entry.slot, entry.item, entry.visit == run.visit and 1 or 0, entry.note or '', GetReadOnlyItem(entry.item):getReqLvl())
    end
end

local function describeProgress(add, run)
    local results = run.results
    if results then
        add('results', results.won and 1 or 0, results.cleared, results.zones, results.points, results.merits, results.kills, results.seconds)
    end

    local plan     = run.plans[run.room]
    local zoneName = getZoneName(plan.area.zone)

    add('run', run.room, #run.plans, run.state, zoneName, roomNames[plan.room.type], run.expOwed and 1 or 0)

    describeObjectives(add, run)
end

local function describeBoons(add, player, run)
    for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
        local copies = run.copies[upgrade.id]
        if copies then
            add('effect', upgrade.name, getTotal(upgrade, copies), upgrade.rarity, copies, upgrade.icon)
        end
    end

    for _, entry in ipairs(purchased) do
        local rank = run.upgrades[entry[1]] or 0
        if rank > 0 then
            add('bought', string.format(entry[2], rank * xi.roguelite.upgradeMods[entry[1]][2]), entry[3])
        end
    end

    local traits, traitEffects = xi.roguelite.describeTraits(player, run)
    for index, trait in ipairs(traits) do
        add('trait', trait, traitEffects[index])
    end
end

-- The food in the bag, and for each companion the one they ate and the one that waits
local function describeMeals(add, player, run)
    for _, itemId in ipairs(xi.roguelite.foods) do
        local count = player:getItemCount(itemId)
        if count > 0 then
            add('food', itemId, count)
        end
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:isCompanion() then
            local effect  = member:getStatusEffect(xi.effect.FOOD)
            local waiting = run.meals and run.meals[member:getID()] or 0
            add('meal', member:getID(), effect and effect:getSourceTypeParam() or 0, waiting)
        end
    end
end

-- What each companion was told to do, and what they can be told
local function describeOrders(add, player)
    for _, member in ipairs(xi.companion.orders.listMembers(player)) do
        local id      = member:getID()
        local order   = xi.companion.orders.describe(member)
        local twoHour = order.twoHour
        local chain   = order.chain or { mode = 'off', partner = '' }
        add('order', id, order.ws, order.role, order.doing, table.concat(order.roles, ','), chain.mode, chain.partner)
        for _, skill in ipairs(order.skills) do
            add('skill', skill.id, skill.name)
        end

        -- The time when it is ready stays the same, and the window counts down. Rounding moves it by a second or two.
        if twoHour then
            local ready = twoHour.recast and twoHour.recast > 0 and GetSystemTime() + twoHour.recast or 0
            if math.abs(ready - (twoHourReady[id] or 0)) > 2 then
                twoHourReady[id] = ready
            end

            add('twohour', twoHour.name, twoHour.recast and 1 or 0, twoHourReady[id] or 0, twoHourIcons[member:getMainJob()] or 0)
        end
    end
end

-- Adds a part to the list. describe gets a function that adds a line with these fields.
local function addPart(parts, name, describe, ...)
    local lines = {}
    describe(function(...)
        table.insert(lines, table.concat({ ... }, '\t'))
    end, ...)

    table.insert(parts, { name = name, text = table.concat(lines, '\n') })
end

-- The server can only answer the client with about 1300 bytes at a time, and everything waits in one line. One big
-- text for each change would hold up what the game itself waits for, such as the answer to a change of equipment.
local function describeRun(player, run)
    local parts = {}
    addPart(parts, 'progress', describeProgress, run)
    addPart(parts, 'chests', describeChests, run)
    addPart(parts, 'armor', describeArmor, run)
    addPart(parts, 'boons', describeBoons, player, run)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        addPart(parts, string.format('member%d', member:getID()), describeMember, run, member)
        if not member:isCompanion() then
            addPart(parts, 'bag', describeBag, run, member)
        end
    end

    addPart(parts, 'meals', describeMeals, player, run)
    addPart(parts, 'orders', describeOrders, player)
    addPart(parts, 'upgrades', function(add)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            for _, text in ipairs(xi.roguelite.describeJobBonuses(member, run)) do
                add('upgrade', member:getName(), text)
            end
        end
    end)

    return parts
end

-- Sends the parts that changed, and then the list of all parts. The window only changes with the list, and asks for
-- everything if it doesn't have the parts that the list names.
local function sendParts(player, parts)
    local last    = sent[player:getID()] or { parts = {}, list = '' }
    local current = { parts = {}, list = 'state' }
    for _, part in ipairs(parts) do
        local before = last.parts[part.name]
        if before and before.text == part.text then
            current.parts[part.name] = before
        else
            revision                 = revision + 1
            current.parts[part.name] = { text = part.text, revision = revision }
            send(player, string.format('part\t%s\t%d\t%d\n%s', part.name, revision, GetSystemTime(), part.text))
        end

        current.list = string.format('%s\t%s\t%d', current.list, part.name, current.parts[part.name].revision)
    end

    if last.list ~= current.list then
        send(player, current.list)
    end

    sent[player:getID()] = current
end

-- What changes with every kill and fight. It is a small message of its own, because the big one takes several packets.
local function sendLive(player, run, left)
    local exp   = xi.roguelite.expPerRoom * (run.room - 1)
    local lines = { string.format('live\t%d\t%d\t%d\t%d', player:getGil(), run.points, run.merits, exp) }
    for id = xi.roguelite.group.MAIN, table.maxn(run.objectives) do
        local objective = run.objectives[id]
        if objective then
            local goals = xi.roguelite.getGoals(run, left, id)
            table.insert(lines, string.format('left\t%d\t%d', id, objective.needed or goals and #goals or 0))
        end
    end

    -- The add-on counts on by itself, and is set right every half minute
    if run.clock and run.clock.visit == run.visit then
        local elapsed = xi.roguelite.getElapsed(run)
        local isOver  = run.clock.stopped ~= nil
        if not isOver then
            elapsed = elapsed - elapsed % clockInterval
        end

        table.insert(lines, string.format('clock\t%d\t%d\t%d', run.clock.limit, elapsed, isOver and 1 or 0))
    end

    -- Who can change their equipment now
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:isAlive() and not (member:isCompanion() and member:isEngaged()) then
            table.insert(lines, string.format('free\t%d', member:getID()))
        end
    end

    local text = table.concat(lines, '\n')
    if sentLive[player:getID()] ~= text then
        sentLive[player:getID()] = text
        send(player, text)
    end
end

local function describeParty(player)
    local names = { player:getName() }
    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 then
            table.insert(names, companion.name)
        end
    end

    -- The launcher can ask for a run right away. Then the window has no button to start one
    local starting = player:getCharVar(xi.roguelite.startVar) == 1 and 1 or 0

    return string.format('idle\t%s\t%d', table.concat(names, ', '), starting)
end

-- Big words above the player's head
---@param player CBaseEntity
---@param text string
xi.roguelite.showBanner = function(player, text)
    if xi.roguelite.hasWindow(player) then
        send(player, string.format('banner\t%s', text))
    end
end

-- Opens the boon window of a chest that the player touches
---@param player CBaseEntity
---@param run table
---@param chest table
---@return boolean success False without the window, the menu of the game is for that
xi.roguelite.showChest = function(player, run, chest)
    if not xi.roguelite.hasWindow(player) then
        return false
    end

    for index, other in ipairs(run.chests) do
        if other == chest then
            send(player, string.format('show\t%d', index))
        end
    end

    return true
end

-- Shows an objective on the map, or no longer
---@param player CBaseEntity
---@param objectiveId integer In run.objectives
xi.roguelite.trackObjective = function(player, objectiveId)
    local run       = xi.roguelite.runs[player:getID()]
    local objective = run and run.objectives[objectiveId]
    if not objective or objective.done then
        return
    end

    if
        run.tracked and
        run.tracked.id == objectiveId and
        run.tracked.visit == run.visit
    then
        run.tracked = nil
        sendMarker(player, trackingState.STOP)
        send(player, 'mark')
    else
        run.tracked = { id = objectiveId, visit = run.visit }
    end
end

-- How far away the objectives are. This changes all the time, so it isn't in the big message.
---@param player CBaseEntity
---@param run table
---@param left table<integer, CBaseEntity[]> The enemies of each group
xi.roguelite.updateDistances = function(player, run, left)
    if not xi.roguelite.hasWindow(player) then
        return
    end

    local lines = { 'near' }
    for id = xi.roguelite.group.MAIN, table.maxn(run.objectives) do
        local distance, point = xi.roguelite.findNearest(player, xi.roguelite.getGoals(run, left, id))
        if distance then
            table.insert(lines, string.format('near\t%d\t%d\t%s', id, distance, point))
        end
    end

    local text = table.concat(lines, '\n')
    if sentNear[player:getID()] ~= text then
        sentNear[player:getID()] = text
        send(player, text)
    end

    updateMarker(player, run, left)
end

-- What the shopkeeper offers, in all lists at once. Answers name a place in a list, so what was sent is kept for them.
local function sendShop(player, run)
    local shop  = run.shopWindow
    shop.number = shop.number + 1
    shop.goods  = {}

    local lines = { string.format('shop\t%s\t%d\t%d', xi.roguelite.shopNames[shop.kind], player:getGil(), shop.number) }
    for _, list in ipairs(xi.roguelite.shopLists[shop.kind]) do
        table.insert(lines, string.format('list\t%s\t%s\t%d\t%s', list.name, list.button, list.isSale and 1 or 0, list.info or ''))
    end

    -- The window opens with this, and the goods follow list by list
    send(player, table.concat(lines, '\n'))
    for index, list in ipairs(xi.roguelite.shopLists[shop.kind]) do
        local entries = list.getEntries(run)
        table.insert(shop.goods, { unpack(entries) })
        lines = { string.format('goods\t%d\t%d', shop.number, index) }
        for _, entry in ipairs(entries) do
            local _, price = list.describe(run, entry, player)
            local piece    = list.getItem and list.getItem(run, entry) or entry
            local stats    = piece.augments and xi.roguelite.describeAugments(piece.augments) or ''
            local note     = list.getNote and list.getNote(player, run, entry) or piece.note or ''
            local level    = piece.slot and GetReadOnlyItem(piece.item):getReqLvl() or 0 -- Potions have none
            table.insert(lines, string.format('good\t%d\t%s\t%d\t%d\t%s\t%s\t%d', piece.item, piece.name, piece.slot or -1, price, stats, note, level))
        end

        send(player, table.concat(lines, '\n'))
    end
end

---@param player CBaseEntity
---@param run table
xi.roguelite.closeShop = function(player, run)
    if run.shopWindow then
        run.shopWindow = nil
        send(player, 'shop')
    end
end

---@param player CBaseEntity
---@param run table
---@param kind string In xi.roguelite.shopLists
---@param npc CBaseEntity?
---@return boolean success False without the window, the menu of the game is for that
xi.roguelite.showShop = function(player, run, kind, npc)
    if not xi.roguelite.hasWindow(player) then
        return false
    end

    run.shopWindow = { kind = kind, visit = run.visit, number = 0, spot = (npc or player):getPos() }
    sendShop(player, run)

    return true
end

-- What the shop window does with a click
---@param player CBaseEntity
---@param listIndex integer In xi.roguelite.shopLists, or 0 to close
---@param index integer
---@param number integer Of the message that the window shows
xi.roguelite.pickFromShop = function(player, listIndex, index, number)
    local run  = xi.roguelite.runs[player:getID()]
    local shop = run and run.shopWindow
    if not shop or shop.visit ~= run.visit then
        return
    end

    if listIndex == 0 then
        run.shopWindow = nil
        return
    end

    local entry = shop.number == number and (shop.goods[listIndex] or {})[index]
    if entry then
        xi.roguelite.shopLists[shop.kind][listIndex].onPick(player, run, entry)
    end

    sendShop(player, run)
    xi.roguelite.refreshWindow(player, run)
end

-- For what the player just did in the window. The rest comes with the next tick.
---@param player CBaseEntity
---@param run table
xi.roguelite.refreshWindow = function(player, run)
    if xi.roguelite.hasWindow(player) then
        sendParts(player, describeRun(player, run))
    end
end

-- Only sends what the window doesn't show yet
---@param player CBaseEntity
---@param run table?
---@param left table<integer, CBaseEntity[]> The enemies of each group
xi.roguelite.updateWindow = function(player, run, left)
    if not xi.roguelite.hasWindow(player) then
        return
    end

    -- First, so that new objectives appear with their numbers
    if run then
        sendLive(player, run, left)
    end

    sendParts(player, run and describeRun(player, run) or { { name = 'idle', text = describeParty(player) } })

    -- Here, because the window only connects some time after the first zone was loaded
    if
        run and
        run.room == 1 and
        run.state == xi.roguelite.state.FIGHT and
        not run.announced
    then
        run.announced = true
        xi.roguelite.showBanner(player, 'RUN STARTED!')
    end

    if run then
        local shop = run.shopWindow
        if
            shop and
            (shop.visit ~= run.visit or
            player:checkDistance(shop.spot.x, shop.spot.y, shop.spot.z) > shopRange)
        then
            xi.roguelite.closeShop(player, run)
        end

        sendNames(player, run)
        xi.roguelite.updateDistances(player, run, left)
    end
end

---@param player CBaseEntity
---@return boolean
xi.roguelite.hasWindow = function(player)
    return player:getLocalVar(windowVar) == 1
end

-- A new zone forgets that the add-on is there. It asks again, but only after the client has loaded.
---@param player CBaseEntity
---@param run table
xi.roguelite.keepWindow = function(player, run)
    if run.hasWindow and not xi.roguelite.hasWindow(player) then
        xi.roguelite.connectWindow(player, 2)
    end
end

-- The add-on asks for the state, or is about to go
---@param player CBaseEntity
---@param mode integer? 0 or nothing when it goes, 1 when it has nothing yet, and 2 when it still has what it got before a zone
xi.roguelite.connectWindow = function(player, mode)
    local isThere = mode == 1 or mode == 2
    local last    = sent[player:getID()]
    if mode == 2 and last then
        last.list = '' -- Some of it may be lost, so the window compares the list with what it has
    else
        sent[player:getID()] = nil
    end

    sentNear[player:getID()]  = nil
    sentLive[player:getID()]  = nil
    sentNames[player:getID()] = nil
    player:setLocalVar(windowVar, isThere and 1 or 0)

    -- During a run the next tick does it
    local run = xi.roguelite.runs[player:getID()]
    if run then
        run.hasWindow = isThere
    else
        xi.roguelite.updateWindow(player, nil, {})
    end
end

-- Only the client can close the game, so the window tells it to
---@param player CBaseEntity
xi.roguelite.quit = function(player)
    if not xi.roguelite.hasWindow(player) then
        player:printToPlayer('Type /shutdown to close the game.', xi.msg.channel.SYSTEM_3)
        return
    end

    player:setLocalVar('RogueliteQuit', 1) -- Without the usual 30 seconds, see scripts/effects/leavegame.lua
    send(player, 'quit')
end

-----------------------------------
-- For testing: the player chooses the next mini-boss
-----------------------------------

-- By character id, also before a run. Names stay the same when the list grows, numbers don't.
local nextBosses = {}

---@param boss table From xi.roguelite.bosses
---@return xi.roguelite.roomType
local function getRoomType(boss)
    local isLast = boss.rooms and utils.contains(#xi.roguelite.rooms, boss.rooms)

    return isLast and xi.roguelite.roomType.BOSS or xi.roguelite.roomType.MINI_BOSS
end

-- Lists every boss and master, in a window of the add-on or in the chat
---@param player CBaseEntity
xi.roguelite.showNextBoss = function(player)
    local chosen    = nextBosses[player:getID()]
    local hasWindow = xi.roguelite.hasWindow(player)
    local lines     = { string.format('bosses\t%s', chosen or '') }
    for number, boss in ipairs(xi.roguelite.bosses) do
        local fight = getRoomType(boss) == xi.roguelite.roomType.BOSS and string.format('Chapter boss: %s', boss.name) or boss.fight
        table.insert(lines, string.format('boss\t%d\t%s\t%s\t%s', number, boss.name, boss.jobName or '', fight or ''))
        if not hasWindow then
            player:printToPlayer(string.format('%d: %s', number, fight or boss.name), xi.msg.channel.SYSTEM_3)
        end
    end

    if hasWindow then
        send(player, table.concat(lines, '\n'))
        return
    end

    player:printToPlayer(string.format('Next mini-boss: %s. Choose with !run nextboss and a number, or 0 for a random one.', chosen or 'random'), xi.msg.channel.SYSTEM_3)
end

---@param player CBaseEntity
---@param number integer In xi.roguelite.bosses, or 0 for a random one
xi.roguelite.chooseNextBoss = function(player, number)
    local boss = xi.roguelite.bosses[number]
    nextBosses[player:getID()] = boss and boss.name or nil
    xi.roguelite.showNextBoss(player)
end

-- Puts the chosen boss into the room that the party goes to, once it is one for this boss. A later room that has it gets the other one.
---@param player CBaseEntity
---@param run table
xi.roguelite.useNextBoss = function(player, run)
    local plan   = run.plans[run.room]
    local chosen = nextBosses[player:getID()]
    for number, boss in ipairs(xi.roguelite.bosses) do
        if boss.name == chosen and getRoomType(boss) == plan.room.type then
            for _, other in ipairs(run.plans) do
                if other.boss == number then
                    other.boss = plan.boss
                end
            end

            plan.boss                  = number
            nextBosses[player:getID()] = nil

            -- Those of the last room have an arena of their own
            for _, area in ipairs(xi.roguelite.areas[plan.room.type]) do
                if area.boss == chosen then
                    plan.area  = area
                    plan.start = area.start
                end
            end

            return
        end
    end
end

-- What the window does with a click on armor for a companion
---@param player CBaseEntity
---@param companionId integer
---@param index integer In run.found
---@param slot xi.slot? The one that was clicked, for earrings and rings
---@return boolean success
xi.roguelite.wearFromWindow = function(player, companionId, index, slot)
    local run   = xi.roguelite.runs[player:getID()]
    local entry = run and run.found[index]
    if not entry then
        return false
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:getID() == companionId and member:isCompanion() then
            local success = xi.roguelite.wearFound(member, run, entry, slot)
            xi.roguelite.refreshWindow(player, run)

            return success
        end
    end

    return false
end
