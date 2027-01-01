-----------------------------------
-- Gil of roguelite runs, and what it buys
-- The player's own gil is used. A run starts with 0 and leaves none.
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
        [roomType.BOSS]      = 500,
    },

    side                = 100,  -- For each side objective
    foodChance          = 5,    -- Of food from each ordinary enemy, in percent
    enemy               = 5,
    mug                 = 25,   -- What an enemy has for Mug, once
    boon                = 200,  -- In place of a boon
    start               = 1000, -- With the merit upgrade for it
    percentPerRank      = 3,    -- More income for each rank of the merit upgrade
    percentPerGilfinder = 12.5, -- More gil from enemies for each point of the best Gilfinder, as in the original game

    -- Gear seller
    weapon              = 400,
    armor               = 500,
    accessory           = 300,
    accessoryHQ         = 450,
    attachment          = 300,
    potion              = 50,
    ether               = 50,
    sellPercent         = 10, -- Of the price
    weaponStock         = 2,
    armorStock          = 2,
    accessoryStock      = 2,

    -- Gear smith
    reroll              = 250, -- Doubles each time for the same piece
    upgradeToHQ         = 200,
    trade               = 200, -- A weapon for another one
}

local prices = xi.roguelite.gil

-----------------------------------
-- The gil of the player
-----------------------------------

-- Everything that is earned gets the bonus of the merit upgrade
local function addGilBonus(run, amount)
    return amount * (100 + prices.percentPerRank * (run.upgrades.gil or 0)) / 100
end

-- The one in the menu of a boon chest, with what it really pays
---@param run table
---@return table
xi.roguelite.getGilBoon = function(run)
    return
    {
        id     = 'gil',
        name   = string.format('%d gil', addGilBonus(run, prices.boon)),
        text   = 'For the shops of this run, in place of a boon',
        rarity = xi.roguelite.rarity.COMMON,
    }
end

-- Parts of a gil add up
---@param player CBaseEntity
---@param run table
---@param amount number
---@return integer earned
xi.roguelite.earnGil = function(player, run, amount)
    local total  = run.gilPart + addGilBonus(run, amount)
    local earned = math.floor(total + 0.001)
    run.gilPart  = total - earned
    player:addGil(earned)

    return earned
end

---@param player CBaseEntity
---@param run table
---@return integer earned
xi.roguelite.earnEnemyGil = function(player, run)
    local gilfinder = 0
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        gilfinder = math.max(gilfinder, member:getMod(xi.mod.GILFINDER))
    end

    return xi.roguelite.earnGil(player, run, prices.enemy * (100 + prices.percentPerGilfinder * gilfinder) / 100)
end

-- The run is checked again, because a menu can stay open for long
local function getShop(player, visit)
    local run = xi.roguelite.runs[player:getID()]

    return run and run.visit == visit and run.shop and run.shop.visit == visit and run or nil
end

local function pay(player, price)
    if player:getGil() < price then
        player:printToPlayer(string.format('That costs %d gil, and you have %d.', price, player:getGil()), xi.msg.channel.SYSTEM_3)
        return false
    end

    return player:delGil(price)
end

-- With the boon Haggler. What the party sells is worth the same with it.
local function getDiscounted(run, price)
    return math.ceil(price * (100 - xi.roguelite.getBoonValue('haggler', run.copies.haggler or 0)) / 100)
end

local function getPrice(entry)
    if entry.kind or entry.slot == xi.slot.AMMO then
        return prices.weapon
    end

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
            xi.roguelite.wearKitPiece(member, slot)
            xi.roguelite.wearKitPiece(member, xi.slot.SUB)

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
            player:addGil(gil)
            player:printToPlayer(string.format('Sold %s for %d gil. You have %d.', entry.name, gil, player:getGil()), xi.msg.channel.SYSTEM_3)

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

    xi.roguelite.allowGear(player, entry.item)

    -- The player gets it with the next tick. The game could mix it up with the old one, which had the same place in the bag.
    entry.waits  = nil
    entry.rated  = {}
    entry.wearIn = wearers[player:getID()]

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local slot = wearers[member:getID()]
        if slot and member:isCompanion() then
            entry.rated[member:getID()] = true
            xi.roguelite.wearFound(member, run, entry, slot)
        end
    end

    xi.roguelite.rateFound(player, run)
end

---@param run table
---@param entry table
---@return integer
xi.roguelite.getRerollPrice = function(run, entry)
    return getDiscounted(run, prices.reroll * 2 ^ (entry.rerolls or 0))
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.found
---@return boolean success
xi.roguelite.rerollFound = function(player, run, entry)
    local wearers, others = {}, {}
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local types = xi.roguelite.weaponTypesOfJob[member:getMainJob()] or {}
        if member:canEquipItem(entry.item, true) then
            local isFinder = not entry.kind or utils.contains(entry.kind, types)
            table.insert(isFinder and wearers or others, member)
        end
    end

    wearers = #wearers > 0 and wearers or others

    if
        #entry.augments == 0 or
        #wearers == 0 or
        isFighting(player) or
        not pay(player, xi.roguelite.getRerollPrice(run, entry))
    then
        return false
    end

    local wearer = wearers[math.randomInt(1, #wearers)]
    changeFound(player, run, entry,
    {
        augments = entry.kind and xi.roguelite.rollWeaponAugments(wearer, entry) or xi.roguelite.rollAugments(wearer, entry.slot, entry.level),
        rerolls  = (entry.rerolls or 0) + 1,
    })

    player:printToPlayer(string.format('It is now %s. You have %d gil left.', xi.roguelite.describeFound(entry), player:getGil()), xi.msg.channel.SYSTEM_3)

    return true
end

-- Gives a weapon away for a random one of a type that someone in the party uses. Stand-outs can't be had this way.
---@param player CBaseEntity
---@param run table
---@param entry table From run.found
---@return boolean success
xi.roguelite.tradeFound = function(player, run, entry)
    if
        not entry.kind or
        not utils.contains(entry, run.found) or
        isFighting(player)
    then
        return false
    end

    local members = xi.roguelite.getMembers(player)
    local member  = members[math.randomInt(1, #members)]
    local new     = xi.roguelite.rollWeaponFor(member, run.found, true, xi.roguelite.getUsedType(member))
    if not new or not pay(player, getDiscounted(run, prices.trade)) then
        return false
    end

    for i, other in ipairs(run.found) do
        if other == entry then
            table.remove(run.found, i)
            break
        end
    end

    local wearers = xi.roguelite.takeFromAll(player, run, entry)
    xi.roguelite.findGear(player, run, new)
    dressAgain(player, run, wearers)
    xi.roguelite.fillBag(player, run)
    player:printToPlayer(string.format('You have %d gil left.', player:getGil()), xi.msg.channel.SYSTEM_3)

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
    if
        not hq or
        isFighting(player) or
        not pay(player, getDiscounted(run, prices.upgradeToHQ))
    then
        return false
    end

    changeFound(player, run, entry,
    {
        item = hq,
        name = xi.roguelite.getItemName(hq),
        text = xi.roguelite.describeAccessory(hq),
    })

    player:printToPlayer(string.format('It is now %s. You have %d gil left.', xi.roguelite.describeFound(entry), player:getGil()), xi.msg.channel.SYSTEM_3)

    return true
end

-----------------------------------
-- Healing items and food
-----------------------------------

xi.roguelite.foods = { xi.item.STRIP_OF_MEAT_JERKY, xi.item.BOILED_CRAB, xi.item.APPLE_PIE }

-- What the player had of their own before, plus one. The rest is taken back.
local ownItemVar = '[Run]Own%d'
local foodTime   = 1800 -- Seconds, as in the scripts of these items
local supplies   = { xi.item.POTION, xi.item.ETHER, unpack(xi.roguelite.foods) }

local function giveSupply(player, itemId)
    if player:getFreeSlotsCount() == 0 then
        player:printToPlayer(string.format('Your bag has no room for %s.', xi.roguelite.getItemName(itemId)), xi.msg.channel.SYSTEM_3)
        return false
    end

    local varName = string.format(ownItemVar, itemId)
    if player:getCharVar(varName) == 0 then
        player:setCharVar(varName, player:getItemCount(itemId) + 1)
    end

    return player:addItem({ id = itemId, silent = true })
end

---@param player CBaseEntity
---@param itemId integer
---@param price integer
---@return boolean success
xi.roguelite.buyRemedy = function(player, itemId, price)
    if player:getFreeSlotsCount() == 0 then
        player:printToPlayer('Your bag is full.', xi.msg.channel.SYSTEM_3)
        return false
    end

    if not pay(player, price) then
        return false
    end

    giveSupply(player, itemId)
    player:printToPlayer(string.format('%s is in your bag. You have %d gil left.', xi.roguelite.getItemName(itemId), player:getGil()), xi.msg.channel.SYSTEM_3)

    return true
end

---@param player CBaseEntity
xi.roguelite.dropFood = function(player)
    local itemId = xi.roguelite.foods[math.randomInt(1, #xi.roguelite.foods)]
    if giveSupply(player, itemId) then
        player:messageSpecial(zones[player:getZoneID()].text.ITEM_OBTAINED, itemId)
    end
end

-- A companion eats right away, or once the food before has worn off. Then the new food waits in run.meals.
---@param player CBaseEntity
---@param memberId integer A companion
---@param itemId integer
---@return boolean success
xi.roguelite.feed = function(player, memberId, itemId)
    local run = xi.roguelite.runs[player:getID()]
    if
        not run or
        not utils.contains(itemId, xi.roguelite.foods) or
        player:getItemCount(itemId) == 0
    then
        return false
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:getID() == memberId and member:isCompanion() then
            -- Another choice while one is waiting gives the first one back
            local waiting = run.meals[memberId]
            if not player:delItem(itemId, 1) then
                return false
            end

            if waiting then
                giveSupply(player, waiting)
            end

            run.meals[memberId] = itemId
            xi.roguelite.updateMeals(player, run)
            if run.meals[memberId] then
                player:printToPlayer(string.format('%s will eat %s once the food before wears off.', member:getName(), xi.roguelite.getItemName(itemId)), xi.msg.channel.SYSTEM_3)
            end

            xi.roguelite.refreshWindow(player, run)

            return true
        end
    end

    return false
end

---@param player CBaseEntity
---@param run table
xi.roguelite.updateMeals = function(player, run)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local itemId = run.meals[member:getID()]
        if
            itemId and
            member:isAlive() and
            not member:hasStatusEffect(xi.effect.FOOD)
        then
            run.meals[member:getID()] = nil
            member:addStatusEffect(xi.effect.FOOD, { duration = foodTime, origin = member, sourceType = xi.effectSourceType.FOOD, sourceTypeParam = itemId })
            player:printToPlayer(string.format('%s eats %s.', member:getName(), xi.roguelite.getItemName(itemId)), xi.msg.channel.SYSTEM_3)
        end
    end
end

---@param member CBaseEntity
xi.roguelite.takeSupplies = function(member)
    for _, itemId in ipairs(supplies) do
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

-----------------------------------
-- Shopkeepers
-----------------------------------

-- Jugs and ammunition go by the level, so they are chosen again once everyone has the EXP of the room
---@param player CBaseEntity
---@param run table
xi.roguelite.stockAmmunition = function(player, run)
    if not run.shop or run.shop.visit ~= run.visit then
        return
    end

    local stock = {}
    local known = { unpack(run.found) }
    for _, chest in ipairs(run.gearChests) do
        for _, entry in ipairs(chest.visit == run.visit and not chest.taken and chest.pieces or {}) do
            table.insert(known, entry)
        end
    end

    for _, entry in ipairs(run.shop.stock) do
        if entry.slot ~= xi.slot.AMMO then
            table.insert(stock, entry)
        end
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local entry = xi.roguelite.rollAmmunition(member, known)
        if entry then
            table.insert(stock, entry)
            table.insert(known, entry)
        end
    end

    run.shop.stock = stock
end

-- The stock is new after every room
---@param player CBaseEntity
---@param run table
---@param known table[] What the party has, and what is in the chests
xi.roguelite.stockShop = function(player, run, known)
    local members = xi.roguelite.getMembers(player)
    known         = { unpack(known) }
    local stock   = xi.roguelite.rollGear(members, known, prices.armorStock)
    for _ = 1, prices.weaponStock do
        local entry = xi.roguelite.rollWeapon(members, known, true)
        if entry then
            table.insert(stock, entry)
            table.insert(known, entry)
        end
    end

    for _ = 1, prices.accessoryStock do
        local entry = xi.roguelite.rollAccessory(members, known)
        if entry then
            table.insert(stock, entry)
            table.insert(known, entry)
        end
    end

    local isPuppetmaster = xi.roguelite.hasAutomaton(player)
    run.shop             = { visit = run.visit, stock = stock, attachment = isPuppetmaster and xi.roguelite.rollAttachments(player, run, 1)[1] or nil }
    xi.roguelite.stockAmmunition(player, run)
end

---@param player CBaseEntity
---@param run table
---@param entry table From run.shop.stock
---@return boolean success
xi.roguelite.buyGear = function(player, run, entry)
    for i, other in ipairs(run.shop.stock) do
        if other == entry and pay(player, getDiscounted(run, getPrice(entry))) then
            table.remove(run.shop.stock, i)
            xi.roguelite.findGear(player, run, entry)

            return true
        end
    end

    return false
end

---@param player CBaseEntity
---@param run table
---@return boolean success
xi.roguelite.buyAttachment = function(player, run)
    local option = run.shop.attachment
    if not option or not pay(player, getDiscounted(run, prices.attachment)) then
        return false
    end

    run.shop.attachment = nil
    xi.roguelite.findAttachment(player, option)

    return true
end

-- A list with one page after the other. Every line is told in the chat, because a menu has little space.
local function openList(player, visit, title, first, getEntries, describe, onPick)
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

    player:printToPlayer(string.format('You have %d gil.', player:getGil()), xi.msg.channel.SYSTEM_3)

    local entries = getEntries(run)
    if #entries == 0 then
        player:printToPlayer('There is nothing for this now.', xi.msg.channel.SYSTEM_3)
        return
    end

    local last = #entries
    for i = first, #entries do
        local entry       = entries[i]
        local text, price = describe(run, entry, player)
        local option      = string.format('%d: %s, %d gil', i, entry.name, price)
        if not xi.roguelite.fitsMenu(title, options, option, 'More') then
            last = i - 1
            break
        end

        player:printToPlayer(string.format('%d: %s: %d gil', i, text, price), xi.msg.channel.SYSTEM_3)
        table.insert(options,
        {
            option,
            function(playerArg)
                local runArg = getShop(playerArg, visit)
                if runArg and onPick(playerArg, runArg, entry) then
                    openList(playerArg, visit, title, 1, getEntries, describe, onPick)
                end
            end,
        })
    end

    if last < #entries then
        table.insert(options,
        {
            'More',
            function(playerArg)
                openList(playerArg, visit, title, last + 1, getEntries, describe, onPick)
            end,
        })
    end

    xi.roguelite.openLater(player, { title = title, options = options })
end

local function describeStock(run, entry)
    return xi.roguelite.describeFound(entry), getDiscounted(run, getPrice(entry))
end

-- Tells who would lose it
local function describeWearers(player, run, entry)
    local wearers = {}
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local isWorn
        if member:isCompanion() then
            isWorn = xi.roguelite.getWornSlot(member, run, entry) ~= nil
        else
            isWorn = xi.roguelite.isWornByPlayer(member, run, entry)
        end

        if isWorn then
            table.insert(wearers, member:getName())
        end
    end

    return #wearers > 0 and string.format('Worn by %s', table.concat(wearers, ' and ')) or ''
end

local function describeSale(run, entry, player)
    local wearers = describeWearers(player, run, entry)
    local text    = xi.roguelite.describeFound(entry)
    if wearers ~= '' then
        text = string.format('%s. %s', text, wearers)
    end

    return text, math.floor(getPrice(entry) * prices.sellPercent / 100)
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

local function hasAugments(_, entry)
    return #entry.augments > 0
end

local function describeReroll(run, entry)
    return xi.roguelite.describeFound(entry), xi.roguelite.getRerollPrice(run, entry)
end

local function isWeapon(_, entry)
    return entry.kind ~= nil
end

local function describeTrade(run, entry)
    return xi.roguelite.describeFound(entry), getDiscounted(run, prices.trade)
end

local function describeHQ(run, entry)
    local hq = xi.roguelite.getHQVersion(run, entry)

    return string.format('%s becomes %s (%s)', entry.name, xi.roguelite.getItemName(hq), xi.roguelite.describeAccessory(hq)), getDiscounted(run, prices.upgradeToHQ)
end

-- Potions and attachments have a price of their own, ammunition and jugs come from the stock
local function describeSupply(run, entry)
    if entry.price then
        return entry.note and string.format('%s: %s', entry.name, entry.note) or entry.name, entry.price
    end

    return describeStock(run, entry)
end

-- The part of the stock that goes into the ammunition slot, or the rest of it
local function getStock(run, isAmmunition)
    local entries = {}
    for _, entry in ipairs(run.shop.stock) do
        if (entry.slot == xi.slot.AMMO) == isAmmunition then
            table.insert(entries, entry)
        end
    end

    return entries
end

local function openShop(player, visit, kind, npc)
    local run = getShop(player, visit)
    if not run or xi.roguelite.showShop(player, run, kind, npc) then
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

    for _, list in ipairs(xi.roguelite.shopLists[kind]) do
        table.insert(options,
        {
            list.name,
            function(playerArg)
                if list.info then
                    playerArg:printToPlayer(list.info, xi.msg.channel.SYSTEM_3)
                end

                openList(playerArg, visit, list.title, 1, list.getEntries, list.describe, list.onPick)
            end,
        })
    end

    player:customMenu({
        title   = string.format('%s: you have %d gil', xi.roguelite.shopNames[kind], player:getGil()),
        options = options,
    })
end

xi.roguelite.shopNames = { seller = 'Gear seller', smith = 'Gear smith' }

-- What each shopkeeper offers, for the menus of the game and for the shop window. describe returns a text and the price.
-- button, isSale, getNote (one more line) and getItem (what is shown in place of the piece) are only for the window.
xi.roguelite.shopLists =
{
    seller =
    {
        {
            name       = 'Buy gear',
            button     = 'Buy',
            title      = 'Buy which one?',
            describe   = describeStock,
            onPick     = xi.roguelite.buyGear,
            getEntries = function(run)
                return getStock(run, false)
            end,
        },
        {
            name       = 'Supplies',
            button     = 'Buy',
            title      = 'Which one?',
            describe   = describeSupply,
            getEntries = function(run)
                local attachment = run.shop.attachment
                local entries    =
                {
                    { item = xi.item.POTION, name = 'Potion', price = getDiscounted(run, prices.potion) },
                    { item = xi.item.ETHER,  name = 'Ether',  price = getDiscounted(run, prices.ether) },
                    unpack(getStock(run, true)),
                }

                if attachment then
                    table.insert(entries, { item = attachment.item, name = attachment.name, note = attachment.text, price = getDiscounted(run, prices.attachment), isAttachment = true })
                end

                return entries
            end,

            onPick     = function(player, run, entry)
                if entry.isAttachment then
                    return xi.roguelite.buyAttachment(player, run)
                end

                if not entry.price then
                    return xi.roguelite.buyGear(player, run, entry)
                end

                return xi.roguelite.buyRemedy(player, entry.item, entry.price)
            end,
        },
        {
            name       = 'Sell found gear',
            button     = 'Sell',
            isSale     = true,
            title      = 'Sell which one?',
            describe   = describeSale,
            getNote    = describeWearers,
            onPick     = xi.roguelite.sellFound,
            getEntries = getFound(function()
                return true
            end),
        },
    },

    smith =
    {
        {
            name       = 'New augments',
            button     = 'Change',
            title      = 'New augments for which one?',
            describe   = describeReroll,
            onPick     = xi.roguelite.rerollFound,
            getEntries = getFound(hasAugments),
        },
        {
            name       = 'Trade a weapon',
            button     = 'Trade',
            title      = 'Trade which one?',
            info       = 'You get a random weapon of a type that someone in the party uses.',
            describe   = describeTrade,
            onPick     = xi.roguelite.tradeFound,
            getEntries = getFound(isWeapon),
        },
        {
            name       = 'Accessory to HQ',
            button     = 'Upgrade',
            title      = 'Which one to HQ?',
            describe   = describeHQ,
            onPick     = xi.roguelite.upgradeFound,
            getEntries = getFound(xi.roguelite.getHQVersion),

            getNote    = function(_, _, entry)
                return string.format('From {%d}', entry.item)
            end,

            getItem    = function(run, entry)
                local hq = xi.roguelite.getHQVersion(run, entry)

                return { item = hq, slot = entry.slot, name = xi.roguelite.getItemName(hq), text = xi.roguelite.describeAccessory(hq), augments = {} }
            end,
        },
    },
}

---@param player CBaseEntity
---@param visit integer
---@param npc CBaseEntity? The shop window closes when the player walks away from it
xi.roguelite.openSeller = function(player, visit, npc)
    openShop(player, visit, 'seller', npc)
end

---@param player CBaseEntity
---@param visit integer
---@param npc CBaseEntity? The shop window closes when the player walks away from it
xi.roguelite.openSmith = function(player, visit, npc)
    openShop(player, visit, 'smith', npc)
end
