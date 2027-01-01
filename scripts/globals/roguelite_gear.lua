-----------------------------------
-- Gear of roguelite runs
-- Everyone starts in the clothes of their race, with a weapon for their job. What is found belongs to the
-- whole party. The player gets a copy of each piece that they can wear. A companion gets one when they put it on, and
-- gives it back for something else. All of it belongs to the run only.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_armor')
require('scripts/globals/roguelite_augments')
require('scripts/globals/roguelite_accessories')
require('scripts/globals/roguelite_weapons')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

-- Character variables: the job a kit was for, and which of its items were given, one bit each.
-- They outlive a server restart, so that a kit is always taken back.
local kitJobVar   = '[Run]KitJob'
local kitItemsVar = '[Run]KitItems'

-- In kitItemsVar, above the bits of the items: the kit was one for Dual Wield
local kitDualBit = 0x10000

-- Above those: a piece with an augment took the place of the same one that they owned
local kitSwapBit = 0x20000

-- What was bought of the merit upgrade for starting gear
local kitRankVar = '[Run]KitRank'

-- The found gear that a companion wears, one for each slot
local foundVar = '[Run]Found%d'

-- The player may have found armor or weapons in the bag
local bagVar = '[Run]FoundInBag'

local armorSlots = { xi.slot.HEAD, xi.slot.BODY, xi.slot.HANDS, xi.slot.LEGS, xi.slot.FEET } -- In the order of the items of a set

-- Found gear with augments can be in these
local augmentedSlots = { xi.slot.MAIN, xi.slot.SUB, xi.slot.RANGED, unpack(armorSlots) }

-- By job. The only guns for level 1 are souvenirs, so a corsair starts with one of those.
xi.roguelite.startingWeapons =
{
    [xi.job.WAR] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_AXE   },
        { slot = xi.slot.SUB,  item = xi.item.LAUAN_SHIELD },
    },

    [xi.job.MNK] =
    {
        { slot = xi.slot.MAIN,  item = xi.item.CESTI      },
        { slot = xi.slot.WAIST, item = xi.item.WHITE_BELT },
    },

    [xi.job.WHM] =
    {
        { slot = xi.slot.MAIN, item = xi.item.MAPLE_WAND   },
        { slot = xi.slot.SUB,  item = xi.item.LAUAN_SHIELD },
    },

    [xi.job.BLM] =
    {
        { slot = xi.slot.MAIN, item = xi.item.ASH_STAFF },
    },

    [xi.job.RDM] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_SWORD },
        { slot = xi.slot.SUB,  item = xi.item.LAUAN_SHIELD },
    },

    [xi.job.THF] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_KNIFE },
    },

    [xi.job.RNG] =
    {
        { slot = xi.slot.MAIN,   item = xi.item.BRONZE_DAGGER             },
        { slot = xi.slot.RANGED, item = xi.item.SHORTBOW                  },
        { slot = xi.slot.AMMO,   item = xi.item.STONE_ARROW, quantity = 99 },
    },

    [xi.job.PLD] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_SWORD },
        { slot = xi.slot.SUB,  item = xi.item.LAUAN_SHIELD },
    },

    [xi.job.DRK] =
    {
        { slot = xi.slot.MAIN, item = xi.item.RUSTY_GREATSWORD },
    },

    [xi.job.BST] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_AXE          },
        { slot = xi.slot.SUB,  item = xi.item.LAUAN_SHIELD        },
        { slot = xi.slot.AMMO, item = xi.item.JUG_OF_CARROT_BROTH },
    },

    [xi.job.BRD] =
    {
        { slot = xi.slot.MAIN,   item = xi.item.BRONZE_DAGGER },
        { slot = xi.slot.RANGED, item = xi.item.FLUTE         },
    },

    [xi.job.SAM] =
    {
        { slot = xi.slot.MAIN, item = xi.item.MUMEITO },
    },

    [xi.job.NIN] =
    {
        { slot = xi.slot.MAIN, item = xi.item.KUNAI                  },
        { slot = xi.slot.AMMO, item = xi.item.PEBBLE, quantity = 99 },
    },

    [xi.job.DRG] =
    {
        { slot = xi.slot.MAIN, item = xi.item.HARPOON },
    },

    [xi.job.SMN] =
    {
        { slot = xi.slot.MAIN, item = xi.item.ASH_STAFF },
    },

    [xi.job.BLU] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_SWORD },
    },

    [xi.job.COR] =
    {
        { slot = xi.slot.MAIN,   item = xi.item.BRONZE_KNIFE                },
        { slot = xi.slot.RANGED, item = xi.item.SILVER_GUN                  },
        { slot = xi.slot.AMMO,   item = xi.item.BRONZE_BULLET, quantity = 99 },
    },

    [xi.job.PUP] =
    {
        { slot = xi.slot.MAIN,   item = xi.item.CAT_BAGHNAKHS },
        { slot = xi.slot.RANGED, item = xi.item.ANIMATOR      },
    },

    [xi.job.DNC] =
    {
        { slot = xi.slot.MAIN, item = xi.item.BRONZE_KNIFE },
    },

    [xi.job.SCH] =
    {
        { slot = xi.slot.MAIN, item = xi.item.ASH_STAFF },
    },
}

-- The merit upgrade for starting gear, by rank: better versions, an augment on weapons, and one on clothes too
local kitRank = { PLUS_ONE = 1, WEAPON_AUGMENT = 2, CLOTHES_AUGMENT = 3 }

-- There are none of the clothes, nor of the first weapons of dark knights and samurai
local plusOne =
{
    [xi.item.BRONZE_AXE   ] = xi.item.BRONZE_AXE_P1,
    [xi.item.CESTI        ] = xi.item.CESTI_P1,
    [xi.item.BRONZE_KNIFE ] = xi.item.BRONZE_KNIFE_P1,
    [xi.item.BRONZE_DAGGER] = xi.item.BRONZE_DAGGER_P1,
    [xi.item.BRONZE_SWORD ] = xi.item.BRONZE_SWORD_P1,
    [xi.item.MAPLE_WAND   ] = xi.item.MAPLE_WAND_P1,
    [xi.item.ASH_STAFF    ] = xi.item.ASH_STAFF_P1,
    [xi.item.SHORTBOW     ] = xi.item.SHORTBOW_P1,
    [xi.item.HARPOON      ] = xi.item.HARPOON_P1,
    [xi.item.KUNAI        ] = xi.item.KUNAI_P1,
    [xi.item.CAT_BAGHNAKHS] = xi.item.CAT_BAGHNAKHS_P1,
    [xi.item.SILVER_GUN   ] = xi.item.SILVER_GUN_P1,
    [xi.item.LAUAN_SHIELD ] = xi.item.LAUAN_SHIELD_P1,
}

-- Always in the same order, because the bits of kitItemsVar depend on it.
-- With Dual Wield the weapon comes twice, in place of a shield. A paladin lives by the shield and keeps it.
---@param race xi.race
---@param job xi.job
---@param hasDualWield boolean?
---@param rank integer? Of the merit upgrade for starting gear
---@return table[]
xi.roguelite.getKit = function(race, job, hasDualWield, rank)
    rank          = rank or 0
    local clothes = xi.player.startingRaceInfo[race].gear
    local isSewn  = rank >= kitRank.CLOTHES_AUGMENT
    local kit     =
    {
        { slot = xi.slot.BODY,  item = clothes.body, isAugmented = isSewn },
        { slot = xi.slot.HANDS, item = clothes.hand, isAugmented = isSewn },
        { slot = xi.slot.LEGS,  item = clothes.leg,  isAugmented = isSewn },
        { slot = xi.slot.FEET,  item = clothes.feet, isAugmented = isSewn },
    }

    local weapons = xi.roguelite.startingWeapons[job] or {}
    local main    = weapons[1] and GetReadOnlyItem(weapons[1].item)
    local isDual  = hasDualWield and job ~= xi.job.PLD and main and not main:isTwoHanded() and not main:isHandToHand()
    for _, piece in ipairs(weapons) do
        if not isDual or piece.slot ~= xi.slot.SUB then
            table.insert(kit, { slot = piece.slot, item = piece.item, quantity = piece.quantity })
        end
    end

    if isDual then
        table.insert(kit, { slot = xi.slot.SUB, item = weapons[1].item })
    end

    for _, piece in ipairs(kit) do
        local isShooter = piece.slot == xi.slot.RANGED and (job == xi.job.RNG or job == xi.job.COR)
        local isWeapon  = piece.slot == xi.slot.MAIN or isShooter or (piece.slot == xi.slot.SUB and isDual)
        if rank >= kitRank.PLUS_ONE then
            piece.item = plusOne[piece.item] or piece.item
        end

        if isWeapon and rank >= kitRank.WEAPON_AUGMENT then
            piece.isAugmented = true
        end
    end

    return kit
end

local augmentedItems

-- All that a run gives with augments. Items of their own have none.
---@return table<integer, boolean>
xi.roguelite.getAugmentedItems = function()
    if not augmentedItems then
        augmentedItems = {}
        for _, list in ipairs({ xi.roguelite.getSetOfItem(), xi.roguelite.getTypeOfItem() }) do
            for itemId in pairs(list) do
                augmentedItems[itemId] = true
            end
        end

        for _, itemId in ipairs(xi.roguelite.shields) do
            augmentedItems[itemId] = true
        end
    end

    return augmentedItems
end

-- Takes back the found gear of a slot. Armor of their own has no augments, so it stays.
---@param member CBaseEntity
---@param slot xi.slot
xi.roguelite.takeFound = function(member, slot)
    local varName = string.format(foundVar, slot)
    local itemId  = member:getCharVar(varName)
    if itemId == 0 then
        return
    end

    member:setCharVar(varName, 0)

    if xi.roguelite.getAccessoryOfItem()[itemId] then
        xi.roguelite.takeAccessory(member, itemId)
        return
    end

    if member:getEquipID(slot) == itemId then
        member:unequipItem(slot)
    end

    for _, item in ipairs(member:findItems(itemId, xi.inv.INVENTORY)) do
        if item:getAugment(0)[1] > 0 then
            member:delItemAt(itemId, 1, xi.inv.INVENTORY, item:getSlotID())
            break
        end
    end
end

-- Takes back all found armor and weapons from the player, wherever they put them. Only runs give them out with augments.
---@param player CBaseEntity
xi.roguelite.takeFoundFromBag = function(player)
    if player:getCharVar(bagVar) == 0 then
        return
    end

    for _, slot in ipairs(augmentedSlots) do
        local worn = player:getEquippedItem(slot)
        if
            worn and
            xi.roguelite.getAugmentedItems()[worn:getID()] and
            worn:getAugment(0)[1] > 0
        then
            player:unequipItem(slot)
        end
    end

    for itemId in pairs(xi.roguelite.getAugmentedItems()) do
        for _, item in ipairs(player:findItems(itemId)) do
            if item:getAugment(0)[1] > 0 then
                player:delItemAt(itemId, 1, item:getLocationID(), item:getSlotID())
            end
        end
    end

    player:setCharVar(bagVar, 0)
end

-- From the bag and from everything that can be carried into it
local bags =
{
    xi.inv.INVENTORY, xi.inv.MOG_SATCHEL, xi.inv.MOG_SACK, xi.inv.MOG_CASE,
    xi.inv.WARDROBE, xi.inv.WARDROBE_2, xi.inv.WARDROBE_3, xi.inv.WARDROBE_4,
    xi.inv.WARDROBE_5, xi.inv.WARDROBE_6, xi.inv.WARDROBE_7, xi.inv.WARDROBE_8,
}

-- The equipment that the player has before a run. It stays off until the run is over.
---@param player CBaseEntity
---@return table<integer, boolean> By item id
xi.roguelite.listOwnGear = function(player)
    local own = {}
    for _, bag in ipairs(bags) do
        for index = 1, player:getContainerSize(bag) do
            local item = player:getStorageItem(bag, index, 255)
            if item and item:isType(xi.itemType.ARMOR + xi.itemType.WEAPON) then
                own[item:getID()] = true
            end
        end
    end

    return own
end

-- The run gives something that they may have had before
---@param member CBaseEntity
---@param itemId integer
xi.roguelite.allowGear = function(member, itemId)
    local run = xi.roguelite.runs[member:getID()]
    if run then
        run.ownGear[itemId] = nil
    end
end

---@param player CBaseEntity
---@param itemId integer
---@return boolean
xi.roguelite.mayEquip = function(player, itemId)
    local run = xi.roguelite.runs[player:getID()]

    return not run or not run.ownGear[itemId]
end

-- The server asks before the player puts something on
---@param player CBaseEntity
---@param itemId integer
---@return boolean refused
xi.roguelite.refuseGear = function(player, itemId)
    if xi.roguelite.mayEquip(player, itemId) then
        return false
    end

    player:printToPlayer(string.format('%s is from before this run. You can wear it again after the run.', xi.roguelite.getItemName(itemId)), xi.msg.channel.SYSTEM_3)

    return true
end

-- Only what a run gives has augments
---@param member CBaseEntity
---@param itemId integer
---@param isAugmented boolean
---@return CItem?
local function findCopy(member, itemId, isAugmented)
    for _, item in ipairs(member:findItems(itemId, xi.inv.INVENTORY)) do
        if (item:getAugment(0)[1] > 0) == isAugmented then
            return item
        end
    end
end

-- Takes back what was given. What they owned before stays.
---@param member CBaseEntity
xi.roguelite.takeKit = function(member)
    for slot = xi.slot.MAIN, xi.slot.BACK do
        xi.roguelite.takeFound(member, slot)
    end

    xi.roguelite.takeAccessories(member)
    xi.roguelite.takeSupplies(member)
    xi.roguelite.forgetWeaponSkills(member)

    xi.roguelite.takeFoundFromBag(member)

    local items = member:getCharVar(kitItemsVar)
    if items == 0 then
        return
    end

    local kit = xi.roguelite.getKit(member:getRace(), member:getCharVar(kitJobVar), bit.band(items, kitDualBit) ~= 0, member:getCharVar(kitRankVar))
    for _, piece in ipairs(kit) do
        if member:getEquipID(piece.slot) == piece.item then
            member:unequipItem(piece.slot)
        end
    end

    for i, piece in ipairs(kit) do
        local wasGiven = bit.band(items, bit.lshift(1, i - 1)) ~= 0
        if wasGiven and piece.isAugmented then
            local copy = findCopy(member, piece.item, true)
            if copy then
                member:delItemAt(piece.item, 1, xi.inv.INVENTORY, copy:getSlotID())
            end
        elseif wasGiven then
            local quantity = math.min(member:getItemCount(piece.item), piece.quantity or 1)
            if quantity > 0 then
                member:delItem(piece.item, quantity)
            end
        end

        if bit.band(items, bit.lshift(kitSwapBit, i - 1)) ~= 0 then
            member:addItem({ id = piece.item, silent = true })
        end
    end

    member:setCharVar(kitItemsVar, 0)
    member:setCharVar(kitJobVar, 0)
    member:setCharVar(kitRankVar, 0)
end

-- Everything else comes off. An item they already own is worn, and not given again. One with an augment takes its place
-- until the end of the run.
---@param member CBaseEntity
---@param rank integer? Of the merit upgrade for starting gear
---@return boolean complete
xi.roguelite.giveKit = function(member, rank)
    xi.roguelite.takeKit(member)

    for slot = xi.slot.MAIN, xi.slot.BACK do
        member:unequipItem(slot)
    end

    local hasDualWield = member:hasTrait(xi.trait.DUAL_WIELD)
    local items        = hasDualWield and kitDualBit or 0
    local complete     = true
    local copies       = {} -- Two of the same weapon
    for i, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob(), hasDualWield, rank)) do
        copies[piece.item] = (copies[piece.item] or 0) + 1
        xi.roguelite.allowGear(member, piece.item)

        local exdata = nil
        local own    = piece.isAugmented and findCopy(member, piece.item, false)
        if piece.isAugmented then
            exdata = xi.roguelite.packAugments({ xi.roguelite.rollStartingAugment(member, piece.slot) })
        end

        if own then
            member:delItemAt(piece.item, 1, xi.inv.INVENTORY, own:getSlotID())
            items = bit.bor(items, bit.lshift(kitSwapBit, i - 1))
        end

        if
            #member:findItems(piece.item, xi.inv.INVENTORY) < copies[piece.item] and
            member:addItem({ id = piece.item, quantity = piece.quantity or 1, silent = true, exdata = exdata })
        then
            items = bit.bor(items, bit.lshift(1, i - 1))
        end

        member:equipItem(piece.item, xi.inv.INVENTORY, piece.slot)
        complete = complete and member:getEquipID(piece.slot) == piece.item
    end

    member:setCharVar(kitJobVar, member:getMainJob())
    member:setCharVar(kitItemsVar, items)
    member:setCharVar(kitRankVar, rank or 0)

    return complete
end

-- After a run nothing is left in the bags, and everyone has their starting gear again. The storage in the Mog House stays.
---@param member CBaseEntity
---@param rank integer? Of the merit upgrade for starting gear
xi.roguelite.startOver = function(member, rank)
    xi.roguelite.takeKit(member)
    for _, bag in ipairs(bags) do
        if member:getContainerSize(bag) > 0 then
            member:delContainerItems(bag)
        end
    end

    xi.roguelite.giveKit(member, rank)
    member:setCharVar(xi.roguelite.startOverVar, 0)
end

-----------------------------------
-- Found armor and accessories
-----------------------------------

---@param itemId integer
---@return string
xi.roguelite.getItemName = function(itemId)
    local name = string.gsub(string.gsub(GetReadOnlyItem(itemId):getName(), '_', ' '), '%f[%a]%a', string.upper)

    return name
end

-- The stats of weapons and accessories, and the augments of weapons and armor
---@param entry table From run.found
---@return string
xi.roguelite.describeStats = function(entry)
    local augments = xi.roguelite.describeAugments(entry.augments)

    return entry.text or (entry.stats and string.format('%s, %s', entry.stats, augments)) or augments
end

---@param entry table From run.found
---@return string
xi.roguelite.describeFound = function(entry)
    return string.format('%s (%s)', entry.name, xi.roguelite.describeStats(entry))
end

-- What this companion wears of the party's armor
---@param member CBaseEntity
---@param run table
---@param slot xi.slot
---@return table? entry
xi.roguelite.getWornFound = function(member, run, slot)
    local entry = (run.worn[member:getID()] or {})[slot]

    return entry and member:getEquipID(slot) == entry.item and entry or nil
end

-- Where this companion wears a piece, if they do
---@param member CBaseEntity
---@param run table
---@param entry table
---@return xi.slot?
xi.roguelite.getWornSlot = function(member, run, entry)
    for slot in pairs(run.worn[member:getID()] or {}) do
        if xi.roguelite.getWornFound(member, run, slot) == entry then
            return slot
        end
    end
end

-- How good a piece is for this member at this level, where a point of defense is 1
---@param member CBaseEntity
---@param itemId integer
---@param augments { name: string, value: integer }[]
---@return number
xi.roguelite.getWorth = function(member, itemId, augments)
    local item = GetReadOnlyItem(itemId)
    if itemId == 0 or not item then
        return 0
    end

    local job = member:getMainJob()
    local piece = xi.roguelite.getAccessoryOfItem()[itemId]
    if xi.roguelite.getJug(itemId) then
        return xi.roguelite.getJugWorth(member, itemId)
    elseif piece and piece.slots[1] == xi.slot.AMMO then
        return xi.roguelite.getAmmunitionWorth(itemId)
    elseif piece then
        return xi.roguelite.getAccessoryWorth(job, itemId)
    elseif item:getDamage() > 0 then
        return xi.roguelite.getWeaponWorth(job, itemId, augments)
    end

    local worth = item:getMod(xi.mod.DEF)
    local entry = xi.roguelite.getSetOfItem()[itemId]
    local full  = entry and xi.roguelite.getSetDefense(entry.set, job, member:getMainLvl())
    if full then
        worth = worth * full / entry.own
    end

    local useful = xi.roguelite.getUsefulAugments(job)
    for _, found in ipairs(augments) do
        if useful[found.name] then
            worth = worth + xi.roguelite.augments[found.name].worth * found.value
        end
    end

    return worth
end

-- Where a companion would put a piece. The HQ version takes the place of the normal one, and otherwise the slot that is
-- empty or has the worst piece is used.
---@param member CBaseEntity
---@param run table
---@param entry table
---@return xi.slot slot
---@return number worth Of what is there now
xi.roguelite.chooseSlot = function(member, run, entry)
    local piece = xi.roguelite.getAccessoryOfItem()[entry.item]
    local best, bestWorth
    for _, slot in ipairs(piece and piece.slots or { entry.slot }) do
        local worn   = xi.roguelite.getWornFound(member, run, slot)
        local itemId = member:getEquipID(slot)
        local worth  = xi.roguelite.getWorth(member, itemId, worn and worn.augments or {})
        if piece and xi.roguelite.getAccessoryOfItem()[itemId] == piece then
            return slot, worth
        end

        if not best or worth < bestWorth then
            best      = slot
            bestWorth = worth
        end
    end

    return best, bestWorth
end

-- Different pieces of armor that someone in the party can wear now, from the best set they can find
---@param members CBaseEntity[]
---@param found table[] What the party has
---@param amount integer
---@return table[] entries
xi.roguelite.rollGear = function(members, found, amount)
    local have = {}
    for _, entry in ipairs(found) do
        have[entry.item] = true
    end

    local new, again = {}, {}
    local listed     = {}
    for _, member in ipairs(members) do
        local best
        for _, set in ipairs(xi.roguelite.armorSets) do
            if
                set.levels[1] <= member:getMainLvl() and
                (not best or set.levels[1] > best.levels[1]) and
                utils.contains(xi.roguelite.archetypeOfJob[member:getMainJob()], set.wearers) and
                member:canEquipItem(set.items[1], true)
            then
                best = set
            end
        end

        for i, itemId in ipairs(best and best.items or {}) do
            if member:canEquipItem(itemId, true) and not listed[itemId] then
                listed[itemId] = true
                table.insert(have[itemId] and again or new, { item = itemId, slot = armorSlots[i], level = best.levels[1] })
            end
        end

        local shield, shieldLevel = xi.roguelite.getNewestShield(member)
        if shield and not listed[shield] then
            listed[shield] = true
            table.insert(have[shield] and again or new, { item = shield, slot = xi.slot.SUB, level = shieldLevel })
        end
    end

    local entries = {}
    for _ = 1, amount do
        local pool = #new > 0 and new or again
        if #pool == 0 then
            break
        end

        local entry   = table.remove(pool, math.randomInt(1, #pool))
        local wearers = {}
        for _, member in ipairs(members) do
            if member:canEquipItem(entry.item, true) then
                table.insert(wearers, member)
            end
        end

        -- The augments suit one of those who can wear it
        entry.augments = xi.roguelite.rollAugments(wearers[math.randomInt(1, #wearers)], entry.slot, entry.level)
        entry.rated    = {}
        entry.name     = xi.roguelite.getItemName(entry.item)
        table.insert(entries, entry)
    end

    return entries
end

-- Puts each piece that the player's job can wear in their bag, to put on with the menu of the game. A piece that
-- doesn't fit waits for a free place, or for the other one to go if the game only allows one of it.
---@param player CBaseEntity
---@param run table
xi.roguelite.fillBag = function(player, run)
    for _, entry in ipairs(run.found) do
        local isAccessory = xi.roguelite.getAccessoryOfItem()[entry.item] ~= nil
        if not entry.inBag and isAccessory and player:canEquipItem(entry.item) then
            if xi.roguelite.giveAccessory(player, entry.item) then
                entry.inBag = true
                player:printToPlayer(string.format('%s is in your bag.', entry.name), xi.msg.channel.SYSTEM_3)
            elseif not entry.waits then
                entry.waits = true
                player:printToPlayer(string.format('%s waits until your bag has room.', entry.name), xi.msg.channel.SYSTEM_3)
            end
        elseif not entry.inBag and player:canEquipItem(entry.item) then
            local isRare = bit.band(GetReadOnlyItem(entry.item):getFlag(), xi.itemFlag.RARE) ~= 0
            local fits   = player:getFreeSlotsCount() > 0 and not (isRare and player:hasItem(entry.item))
            if
                fits and
                player:addItem({ id = entry.item, silent = true, exdata = xi.roguelite.packAugments(entry.augments) })
            then
                entry.inBag = true
                player:setCharVar(bagVar, 1)
                player:printToPlayer(string.format('%s is in your bag.', entry.name), xi.msg.channel.SYSTEM_3)
            elseif not entry.waits then
                entry.waits = true
                player:printToPlayer(string.format('%s waits until your bag has room, without another one that is Rare.', entry.name), xi.msg.channel.SYSTEM_3)
            end
        end

        -- The player wore it before the smith changed it
        if entry.wearIn and entry.inBag then
            player:equipItem(entry.item, xi.inv.INVENTORY, entry.wearIn)
            entry.wearIn = nil
        end
    end
end

-- What they started with goes on again when nothing else is there
---@param member CBaseEntity
---@param slot xi.slot
xi.roguelite.wearKitPiece = function(member, slot)
    local hasDualWield = bit.band(member:getCharVar(kitItemsVar), kitDualBit) ~= 0
    for _, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob(), hasDualWield, member:getCharVar(kitRankVar))) do
        if
            piece.slot == slot and
            member:getEquipID(slot) == 0 and
            member:hasItem(piece.item, xi.inv.INVENTORY)
        then
            member:equipItem(piece.item, xi.inv.INVENTORY, slot)
        end
    end
end

-- A weapon for both hands takes the shield off, so it goes on again with the next one for one hand
---@param member CBaseEntity
---@param run table
local function updateShield(member, run)
    local main = member:getEquippedItem(xi.slot.MAIN)
    if
        not main or
        main:isTwoHanded() or
        main:isHandToHand() or
        member:getEquipID(xi.slot.SUB) ~= 0
    then
        return
    end

    local found = (run.worn[member:getID()] or {})[xi.slot.SUB]
    if found and member:hasItem(found.item, xi.inv.INVENTORY) then
        member:equipItem(found.item, xi.inv.INVENTORY, xi.slot.SUB)
    end

    xi.roguelite.wearKitPiece(member, xi.slot.SUB)
end

-- Gives a companion a copy, and takes back what they wore of the party's armor in that slot. The player has it in the bag.
---@param member CBaseEntity
---@param run table
---@param entry table
---@param wantedSlot xi.slot? One of two for earrings and rings, or the companion chooses
---@return boolean success
xi.roguelite.wearFound = function(member, run, entry, wantedSlot)
    if
        not member:isCompanion() or
        not member:canEquipItem(entry.item, true) or
        member:isEngaged() or
        member:isDead()
    then
        return false
    end

    local piece    = xi.roguelite.getAccessoryOfItem()[entry.item]
    local wornSlot = xi.roguelite.getWornSlot(member, run, entry)
    local slot     = wornSlot or xi.roguelite.chooseSlot(member, run, entry)
    if piece and wantedSlot and utils.contains(wantedSlot, piece.slots) then
        slot = wantedSlot
    end

    if wornSlot == slot then
        return true
    end

    local wornPieces         = run.worn[member:getID()] or {}
    run.worn[member:getID()] = wornPieces

    -- From one finger to the other
    if wornSlot then
        xi.roguelite.takeFound(member, wornSlot)
        wornPieces[wornSlot] = nil
    end

    local before = xi.roguelite.getWornFound(member, run, slot)
    xi.roguelite.takeFound(member, slot)
    wornPieces[slot] = nil

    local exdata  = not piece and xi.roguelite.packAugments(entry.augments) or nil
    local isGiven = false
    if piece then
        isGiven = xi.roguelite.giveAccessory(member, entry.item)
    else
        isGiven = member:addItem({ id = entry.item, silent = true, exdata = exdata })
    end

    if isGiven then
        member:setCharVar(string.format(foundVar, slot), entry.item)
        member:equipItem(entry.item, xi.inv.INVENTORY, slot)
    end

    -- With the same armor of their own in the bag, that one is put on
    local worn = member:getEquippedItem(slot)
    if
        not worn or
        worn:getID() ~= entry.item or
        (exdata and worn:getAugment(0)[1] ~= exdata.augments[1].id)
    then
        xi.roguelite.takeFound(member, slot)
        if before then
            xi.roguelite.wearFound(member, run, before, slot)
        end

        xi.roguelite.wearKitPiece(member, slot)
        updateShield(member, run)

        return false
    end

    wornPieces[slot] = entry
    xi.roguelite.updateArmor(member)
    if slot == xi.slot.MAIN then
        updateShield(member, run)
    elseif slot == xi.slot.RANGED then
        xi.roguelite.updateAmmunition(member)
    end

    return true
end

-- Each companion looks at each piece once, as soon as they can wear it and don't fight. What the player chooses later
-- stays on.
---@param player CBaseEntity
---@param run table
xi.roguelite.rateFound = function(player, run)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        for _, entry in ipairs(run.found) do
            if
                member:isCompanion() and
                not entry.rated[member:getID()] and
                not member:isEngaged() and
                member:isAlive() and
                member:canEquipItem(entry.item, true) and
                xi.roguelite.suitsWeapons(member, entry)
            then
                entry.rated[member:getID()] = true

                local _, wornWorth = xi.roguelite.chooseSlot(member, run, entry)
                if
                    xi.roguelite.getWorth(member, entry.item, entry.augments) > wornWorth and
                    xi.roguelite.wearFound(member, run, entry)
                then
                    player:printToPlayer(string.format('%s puts on %s.', member:getName(), xi.roguelite.describeFound(entry)), xi.msg.channel.SYSTEM_3)
                end
            end
        end
    end
end

-- The game cuts the end off a menu that is longer. Every text takes two more for its quotes.
local menuSpace = 150

---@param title string
---@param options table[] That are in the menu
---@param ... string That have to fit too
---@return boolean
xi.roguelite.fitsMenu = function(title, options, ...)
    local length = #title + 2
    for _, option in ipairs(options) do
        length = length + #option[1] + 2
    end

    for _, text in ipairs({ ... }) do
        length = length + #text + 2
    end

    return length <= menuSpace
end

-- The game closes a menu after its option has run, so the next one waits a moment
---@param player CBaseEntity
---@param menu table
xi.roguelite.openLater = function(player, menu)
    player:timer(50, function(playerArg)
        playerArg:customMenu(menu)
    end)
end

local close =
{
    'Close',
    function()
    end,
}

-- The pieces that this member can wear, the newest first
local function openPieces(player, run, memberId, first)
    local member = GetPlayerByID(memberId)
    if not member or xi.roguelite.runs[player:getID()] ~= run then
        return
    end

    local fitting = {}
    for i = #run.found, 1, -1 do
        local entry = run.found[i]
        if member:canEquipItem(entry.item, true) then
            table.insert(fitting, entry)
        end
    end

    local title   = string.format('Gear for %s', member:getName())
    local options = { close }
    local last    = #fitting
    for i = first, #fitting do
        local entry  = fitting[i]
        local option = string.format('%d: %s', i, entry.name)
        if not xi.roguelite.fitsMenu(title, options, option, 'Older pieces') then
            last = i - 1
            break
        end

        local isWorn = xi.roguelite.getWornSlot(member, run, entry) ~= nil
        player:printToPlayer(string.format('%d: %s%s', i, xi.roguelite.describeFound(entry), isWorn and ', worn now' or ''), xi.msg.channel.SYSTEM_3)

        -- Names in a menu have to differ, and the same piece can be there twice
        if not isWorn then
            table.insert(options,
            {
                option,
                function(playerArg)
                    local memberArg = GetPlayerByID(memberId)
                    if
                        not memberArg or
                        xi.roguelite.runs[playerArg:getID()] ~= run or
                        not xi.roguelite.wearFound(memberArg, run, entry)
                    then
                        playerArg:printToPlayer('That can\'t be put on now. It needs a free place in the bag, without a piece of the same name, and nobody can change during a fight.', xi.msg.channel.SYSTEM_3)
                        return
                    end

                    playerArg:printToPlayer(string.format('%s puts on %s.', memberArg:getName(), xi.roguelite.describeFound(entry)), xi.msg.channel.SYSTEM_3)
                    openPieces(playerArg, run, memberId, first)
                end,
            })
        end
    end

    if last < #fitting then
        table.insert(options,
        {
            'Older pieces',
            function(playerArg)
                openPieces(playerArg, run, memberId, last + 1)
            end,
        })
    end

    xi.roguelite.openLater(player, { title = title, options = options })
end

-- Lets the player choose for the companions
---@param player CBaseEntity
xi.roguelite.openGear = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if not run or #run.found == 0 then
        player:printToPlayer('Your party has not found any gear yet.', xi.msg.channel.SYSTEM_3)
        return
    end

    local options = { close }
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:isCompanion() then
            local memberId = member:getID()
            table.insert(options,
            {
                member:getName(),
                function(playerArg)
                    openPieces(playerArg, run, memberId, 1)
                end,
            })
        end
    end

    xi.roguelite.openLater(player, { title = 'Whose gear?', options = options })
end
