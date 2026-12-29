-----------------------------------
-- Gil of roguelite runs, and what it buys
-- The gil is in a purse that belongs to the run, so nobody's own gil is touched. What is left at the end is lost.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_gear')
require('scripts/globals/roguelite_rooms')
require('scripts/globals/roguelite_chests')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

local roomType = xi.roguelite.roomType

-- All numbers of the shops and the income. Tuning happens here.
xi.roguelite.gil =
{
    -- Income. The last room of a run pays nothing, because there is no shop after it.
    room =
    {
        [roomType.SMALL]     = 200,
        [roomType.OPEN]      = 300,
        [roomType.MINI_BOSS] = 500,
    },

    side                = 100,  -- For each side objective
    enemy               = 5,
    mug                 = 25,   -- What an enemy has for Mug, once
    boon                = 200,  -- In place of a boon
    start               = 1000, -- With the merit upgrade for it
    percentPerRank      = 3,    -- More income for each rank of the merit upgrade
    percentPerGilfinder = 12.5, -- More gil from enemies for each point of the best Gilfinder, as in the original game

    -- Gear seller
    armor               = 500,
    accessory           = 300,
    accessoryHQ         = 450,
    potion              = 50,
    ether               = 50,
    meal                = 150,
    mealSeconds         = 1800,
    sellPercent         = 10, -- Of the price
    armorStock          = 4,
    accessoryStock      = 2,

    -- Gear smith
    reroll              = 250, -- Doubles each time for the same piece
    upgradeToHQ         = 200,
}

local prices   = xi.roguelite.gil
local pageSize = 5 -- The game only has room for a short menu

-- Fighters eat this, and the jobs below something else
local mealForFighters = xi.item.STRIP_OF_MEAT_JERKY
local mealOfJob       =
{
    [xi.job.WHM] = xi.item.APPLE_PIE,
    [xi.job.BLM] = xi.item.APPLE_PIE,
    [xi.job.RDM] = xi.item.APPLE_PIE,
}

-- The one in the menu of a boon chest
xi.roguelite.gilBoon =
{
    id     = 'gil',
    name   = string.format('%d gil', prices.boon),
    text   = 'For the shops of this run, in place of a boon',
    rarity = xi.roguelite.rarity.COMMON,
}

-----------------------------------
-- The purse
-----------------------------------

---@param run table
---@return integer
xi.roguelite.getGil = function(run)
    return math.floor(run.gil + 0.001) -- Parts of a gil add up
end

-- Everything that is earned gets the bonus of the merit upgrade
---@param run table
---@param amount number
---@return integer earned
xi.roguelite.earnGil = function(run, amount)
    local before = xi.roguelite.getGil(run)
    run.gil      = run.gil + amount * (100 + prices.percentPerRank * (run.upgrades.gil or 0)) / 100

    return xi.roguelite.getGil(run) - before
end

---@param player CBaseEntity
---@param run table
xi.roguelite.earnEnemyGil = function(player, run)
    local gilfinder = 0
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        gilfinder = math.max(gilfinder, member:getMod(xi.mod.GILFINDER))
    end

    xi.roguelite.earnGil(run, prices.enemy * (100 + prices.percentPerGilfinder * gilfinder) / 100)
end

-- The run is checked again, because a menu can stay open for long
local function getShop(player, visit)
    local run = xi.roguelite.runs[player:getID()]

    return run and run.visit == visit and run.shop and run.shop.visit == visit and run or nil
end

local function pay(player, run, price)
    if xi.roguelite.getGil(run) < price then
        player:printToPlayer(string.format('That costs %d gil, and you have %d.', price, xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)
        return false
    end

    run.gil = run.gil - price

    return true
end

local function getPrice(entry)
    local piece = xi.roguelite.getAccessoryOfItem()[entry.item]
    if not piece then
        return prices.armor
    end

    return entry.item == piece.items[2] and prices.accessoryHQ or prices.accessory
end

-----------------------------------
-- Gear that goes away or changes
-----------------------------------

-- Nobody can change gear during a fight, and enemies can still be there
local function isFighting(player)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:isEngaged() or member:isDead() then
            player:printToPlayer('Not during a fight, and not while someone is down.', xi.msg.channel.SYSTEM_3)
            return true
        end
    end

    return false
end

-- The copy in the bag of the player. Armor of the same name can have other augments.
local function takeFromPlayer(player, entry)
    if not entry.inBag then
        return nil
    end

    entry.inBag = nil

    local piece = xi.roguelite.getAccessoryOfItem()[entry.item]
    local slots = piece and piece.slots or { entry.slot }
    local wornSlot
    if piece then
        for _, slot in ipairs(slots) do
            if player:getEquipID(slot) == entry.item then
                wornSlot = slot
            end
        end

        xi.roguelite.takeAccessory(player, entry.item)

        return wornSlot
    end

    local wanted = xi.roguelite.packAugments(entry.augments).augments
    for _, item in ipairs(player:findItems(entry.item)) do
        local isSame = true
        for i, augment in ipairs(wanted) do
            local has = item:getAugment(i - 1)
            isSame    = isSame and has[1] == augment.id and has[2] == augment.value
        end

        if isSame then
            local worn = player:getEquippedItem(entry.slot)
            if
                worn and
                worn:getLocationID() == item:getLocationID() and
                worn:getSlotID() == item:getSlotID()
            then
                wornSlot = entry.slot
                player:unequipItem(entry.slot)
            end

            player:delItemAt(entry.item, 1, item:getLocationID(), item:getSlotID())
            break
        end
    end

    return wornSlot
end

-- Takes a piece from everyone who has it, and tells who wore it where
---@param player CBaseEntity
---@param run table
---@param entry table
---@return table<integer, xi.slot> wearers By character id
xi.roguelite.takeFromAll = function(player, run, entry)
    local wearers = { [player:getID()] = takeFromPlayer(player, entry) }
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local slot = member:isCompanion() and xi.roguelite.getWornSlot(member, run, entry)
        if slot then
            wearers[member:getID()] = slot
            xi.roguelite.takeFound(member, slot)
            run.worn[member:getID()][slot] = nil
        end
    end

    return wearers
end

-- Their clothes are still in the bag, and what else was found is looked at again
local function dressAgain(player, run, wearers)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local slot = wearers[member:getID()]
        if slot then
            for _, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob())) do
                if piece.slot == slot and member:hasItem(piece.item, xi.inv.INVENTORY) then
                    member:equipItem(piece.item, xi.inv.INVENTORY, slot)
                end
            end

            for _, entry in ipairs(run.found) do
                entry.rated[member:getID()] = nil
            end
        end
    end

    xi.roguelite.rateFound(player, run)
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.found
---@return boolean success
xi.roguelite.sellFound = function(player, run, entry)
    if isFighting(player) then
        return false
    end

    for i, other in ipairs(run.found) do
        if other == entry then
            table.remove(run.found, i)
            dressAgain(player, run, xi.roguelite.takeFromAll(player, run, entry))

            local gil = math.floor(getPrice(entry) * prices.sellPercent / 100)
            run.gil   = run.gil + gil
            player:printToPlayer(string.format('Sold %s for %d gil. You have %d.', entry.name, gil, xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

            return true
        end
    end

    return false
end

-- Everyone who wore it gets the changed one
local function changeFound(player, run, entry, changes)
    local wearers = xi.roguelite.takeFromAll(player, run, entry)
    for key, value in pairs(changes) do
        entry[key] = value
    end

    entry.waits = nil
    entry.rated = {}
    xi.roguelite.fillBag(player, run)

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local slot = wearers[member:getID()]
        if slot and member:isCompanion() then
            entry.rated[member:getID()] = true
            xi.roguelite.wearFound(member, run, entry, slot)
        elseif slot and entry.inBag then
            member:equipItem(entry.item, xi.inv.INVENTORY, slot)
        end
    end

    xi.roguelite.rateFound(player, run)
end

---@param entry table
---@return integer
xi.roguelite.getRerollPrice = function(entry)
    return prices.reroll * 2 ^ (entry.rerolls or 0)
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.found
---@return boolean success
xi.roguelite.rerollFound = function(player, run, entry)
    local wearers = {}
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:canEquipItem(entry.item, true) then
            table.insert(wearers, member)
        end
    end

    if
        #entry.augments == 0 or
        #wearers == 0 or
        isFighting(player) or
        not pay(player, run, xi.roguelite.getRerollPrice(entry))
    then
        return false
    end

    changeFound(player, run, entry,
    {
        augments = xi.roguelite.rollAugments(wearers[math.randomInt(1, #wearers)], entry.slot, entry.level),
        rerolls  = (entry.rerolls or 0) + 1,
    })

    player:printToPlayer(string.format('It is now %s. You have %d gil left.', xi.roguelite.describeFound(entry), xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

    return true
end

-- The HQ version of an accessory, unless there is none or the party has it already
---@param run table
---@param entry table
---@return integer? itemId
xi.roguelite.getHQVersion = function(run, entry)
    local piece = xi.roguelite.getAccessoryOfItem()[entry.item]
    local hq    = piece and entry.item == piece.items[1] and piece.items[2] or nil
    for _, other in ipairs(run.found) do
        if other.item == hq then
            return nil
        end
    end

    return hq
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.found
---@return boolean success
xi.roguelite.upgradeFound = function(player, run, entry)
    local hq = xi.roguelite.getHQVersion(run, entry)
    if not hq or isFighting(player) or not pay(player, run, prices.upgradeToHQ) then
        return false
    end

    changeFound(player, run, entry,
    {
        item = hq,
        name = xi.roguelite.getItemName(hq),
        text = xi.roguelite.describeAccessory(hq),
    })

    player:printToPlayer(string.format('It is now %s. You have %d gil left.', xi.roguelite.describeFound(entry), xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

    return true
end

-----------------------------------
-- Healing items and food
-----------------------------------

-- What the player had of their own before, plus one. The rest is taken back.
local ownItemVar = '[Run]Own%d'
local remedies   = { xi.item.POTION, xi.item.ETHER }

---@param player CBaseEntity
---@param run table
---@param itemId integer
---@param price integer
---@return boolean success
xi.roguelite.buyRemedy = function(player, run, itemId, price)
    if player:getFreeSlotsCount() == 0 then
        player:printToPlayer('Your bag is full.', xi.msg.channel.SYSTEM_3)
        return false
    end

    if not pay(player, run, price) then
        return false
    end

    local varName = string.format(ownItemVar, itemId)
    if player:getCharVar(varName) == 0 then
        player:setCharVar(varName, player:getItemCount(itemId) + 1)
    end

    player:addItem({ id = itemId, silent = true })
    player:printToPlayer(string.format('%s is in your bag. You have %d gil left.', xi.roguelite.getItemName(itemId), xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

    return true
end

---@param member CBaseEntity
xi.roguelite.takeRemedies = function(member)
    for _, itemId in ipairs(remedies) do
        local varName = string.format(ownItemVar, itemId)
        local own     = member:getCharVar(varName) - 1
        if own >= 0 then
            for _ = own + 1, member:getItemCount(itemId) do
                member:delItem(itemId, 1) -- Each can be in a place of its own
            end

            member:setCharVar(varName, 0)
        end
    end
end

-- Also after a change of zone, which makes the companions anew
---@param member CBaseEntity
---@param run table
xi.roguelite.feed = function(member, run)
    local seconds = (run.mealEnd or 0) - GetSystemTime()
    if seconds <= 0 or member:hasStatusEffect(xi.effect.FOOD) then
        return
    end

    member:addStatusEffect(xi.effect.FOOD,
    {
        duration        = seconds,
        origin          = member,
        sourceType      = xi.effectSourceType.FOOD,
        sourceTypeParam = mealOfJob[member:getMainJob()] or mealForFighters,
    })
end

---@param player CBaseEntity
---@param run table
---@return boolean success
xi.roguelite.buyMeal = function(player, run)
    if not pay(player, run, prices.meal) then
        return false
    end

    run.mealEnd = GetSystemTime() + prices.mealSeconds
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        member:delStatusEffectSilent(xi.effect.FOOD)
        xi.roguelite.feed(member, run)
    end

    player:printToPlayer(string.format('Everyone eats. The meal lasts %d minutes. You have %d gil left.', prices.mealSeconds / 60, xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

    return true
end

-----------------------------------
-- Shopkeepers
-----------------------------------

-- The stock is new after every room
---@param player CBaseEntity
---@param run table
---@param known table[] What the party has, and what is in the chests
xi.roguelite.stockShop = function(player, run, known)
    local members = xi.roguelite.getMembers(player)
    known         = { unpack(known) }
    local stock   = xi.roguelite.rollGear(members, known, prices.armorStock)
    for _ = 1, prices.accessoryStock do
        local entry = xi.roguelite.rollAccessory(members, known)
        if entry then
            table.insert(stock, entry)
            table.insert(known, entry)
        end
    end

    run.shop = { visit = run.visit, stock = stock }
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.shop.stock
---@return boolean success
xi.roguelite.buyGear = function(player, run, entry)
    for i, other in ipairs(run.shop.stock) do
        if other == entry and pay(player, run, getPrice(entry)) then
            table.remove(run.shop.stock, i)
            xi.roguelite.findGear(player, run, entry)

            return true
        end
    end

    return false
end

-- A list with one page after the other. Every line is told in the chat, because a menu has little space.
local function openList(player, visit, title, page, getEntries, describe, onPick)
    local run = getShop(player, visit)
    if not run then
        return
    end

    local options =
    {
        {
            'Close',
            function()
            end,
        },
    }

    player:printToPlayer(string.format('You have %d gil.', xi.roguelite.getGil(run)), xi.msg.channel.SYSTEM_3)

    local entries = getEntries(run)
    if #entries == 0 then
        player:printToPlayer('There is nothing for this now.', xi.msg.channel.SYSTEM_3)
        return
    end

    local first = (page - 1) * pageSize
    for i = first + 1, math.min(first + pageSize, #entries) do
        local entry       = entries[i]
        local text, price = describe(run, entry)
        player:printToPlayer(string.format('%d: %s: %d gil', i, text, price), xi.msg.channel.SYSTEM_3)
        table.insert(options,
        {
            string.format('%d: %s, %d gil', i, entry.name, price),
            function(playerArg)
                local runArg = getShop(playerArg, visit)
                if runArg and onPick(playerArg, runArg, entry) then
                    openList(playerArg, visit, title, 1, getEntries, describe, onPick)
                end
            end,
        })
    end

    if #entries > first + pageSize then
        table.insert(options,
        {
            'More',
            function(playerArg)
                openList(playerArg, visit, title, page + 1, getEntries, describe, onPick)
            end,
        })
    end

    xi.roguelite.openLater(player, { title = title, options = options })
end

local function describeStock(_, entry)
    return xi.roguelite.describeFound(entry), getPrice(entry)
end

-- Tells who would lose it
local function describeSale(player)
    return function(run, entry)
        local wearers = {}
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:isCompanion() and xi.roguelite.getWornSlot(member, run, entry) then
                table.insert(wearers, member:getName())
            end
        end

        local text = xi.roguelite.describeFound(entry)
        if #wearers > 0 then
            text = string.format('%s, worn by %s', text, table.concat(wearers, ' and '))
        end

        return text, math.floor(getPrice(entry) * prices.sellPercent / 100)
    end
end

-- Those of run.found that fit, the newest first
local function getFound(fits)
    return function(run)
        local entries = {}
        for i = #run.found, 1, -1 do
            if fits(run, run.found[i]) then
                table.insert(entries, run.found[i])
            end
        end

        return entries
    end
end

local function isArmor(_, entry)
    return #entry.augments > 0
end

local function describeReroll(_, entry)
    return xi.roguelite.describeFound(entry), xi.roguelite.getRerollPrice(entry)
end

local function describeHQ(run, entry)
    local hq = xi.roguelite.getHQVersion(run, entry)

    return string.format('%s becomes %s (%s)', entry.name, xi.roguelite.getItemName(hq), xi.roguelite.describeAccessory(hq)), prices.upgradeToHQ
end

---@param player CBaseEntity
---@param visit integer
xi.roguelite.openSeller = function(player, visit)
    local run = getShop(player, visit)
    if not run then
        return
    end

    local function openSupplies(playerArg)
        local function buy(itemId, price)
            return function(buyer)
                local runArg = getShop(buyer, visit)
                if runArg and xi.roguelite.buyRemedy(buyer, runArg, itemId, price) then
                    openSupplies(buyer)
                end
            end
        end

        xi.roguelite.openLater(playerArg,
        {
            title   = 'Potions and food',
            options =
            {
                {
                    'Close',
                    function()
                    end,
                },
                { string.format('Potion, %d gil', prices.potion), buy(xi.item.POTION, prices.potion) },
                { string.format('Ether, %d gil', prices.ether), buy(xi.item.ETHER, prices.ether) },
                {
                    string.format('Meal for the party, %d gil', prices.meal),
                    function(buyer)
                        local runArg = getShop(buyer, visit)
                        if runArg then
                            xi.roguelite.buyMeal(buyer, runArg)
                        end
                    end,
                },
            },
        })
    end

    player:customMenu({
        title   = string.format('Gear seller: you have %d gil', xi.roguelite.getGil(run)),
        options =
        {
            {
                'Close',
                function()
                end,
            },
            {
                'Buy gear',
                function(playerArg)
                    openList(playerArg, visit, 'Buy which one?', 1, function(runArg)
                        return runArg.shop.stock
                    end, describeStock, xi.roguelite.buyGear)
                end,
            },
            { 'Potions and food', openSupplies },
            {
                'Sell found gear',
                function(playerArg)
                    openList(playerArg, visit, 'Sell which one?', 1, getFound(function()
                        return true
                    end), describeSale(playerArg), xi.roguelite.sellFound)
                end,
            },
        },
    })
end

---@param player CBaseEntity
---@param visit integer
xi.roguelite.openSmith = function(player, visit)
    local run = getShop(player, visit)
    if not run then
        return
    end

    player:customMenu({
        title   = string.format('Gear smith: you have %d gil', xi.roguelite.getGil(run)),
        options =
        {
            {
                'Close',
                function()
                end,
            },
            {
                'New augments for armor',
                function(playerArg)
                    openList(playerArg, visit, 'New augments for which one?', 1, getFound(isArmor), describeReroll, xi.roguelite.rerollFound)
                end,
            },
            {
                'Accessory to HQ',
                function(playerArg)
                    openList(playerArg, visit, 'Which one to HQ?', 1, getFound(xi.roguelite.getHQVersion), describeHQ, xi.roguelite.upgradeFound)
                end,
            },
        },
    })
end
