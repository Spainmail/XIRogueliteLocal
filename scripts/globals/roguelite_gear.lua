-----------------------------------
-- Starting gear of roguelite runs
-- Everyone starts in the clothes of their race, with a weapon for their job. It belongs to the run only.
-- See docs/roguelite_runs.md
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

-- Character variables: the job a kit was for, and which of its items were given, one bit each.
-- They outlive a server restart, so that a kit is always taken back.
local kitJobVar   = '[Run]KitJob'
local kitItemsVar = '[Run]KitItems'

-- By job. Other jobs only get clothes for now.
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
}

-- Always in the same order, because the bits of kitItemsVar depend on it
---@param race xi.race
---@param job xi.job
---@return table[]
xi.roguelite.getKit = function(race, job)
    local clothes = xi.player.startingRaceInfo[race].gear
    local kit     =
    {
        { slot = xi.slot.BODY,  item = clothes.body },
        { slot = xi.slot.HANDS, item = clothes.hand },
        { slot = xi.slot.LEGS,  item = clothes.leg  },
        { slot = xi.slot.FEET,  item = clothes.feet },
    }

    for _, piece in ipairs(xi.roguelite.startingWeapons[job] or {}) do
        table.insert(kit, piece)
    end

    return kit
end

-- Takes back what was given. What they owned before stays.
---@param member CBaseEntity
xi.roguelite.takeKit = function(member)
    local items = member:getCharVar(kitItemsVar)
    if items == 0 then
        return
    end

    for i, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getCharVar(kitJobVar))) do
        if bit.band(items, bit.lshift(1, i - 1)) ~= 0 then
            if member:getEquipID(piece.slot) == piece.item then
                member:unequipItem(piece.slot)
            end

            local quantity = math.min(member:getItemCount(piece.item), piece.quantity or 1)
            if quantity > 0 then
                member:delItem(piece.item, quantity)
            end
        end
    end

    member:setCharVar(kitItemsVar, 0)
    member:setCharVar(kitJobVar, 0)
end

-- Everything else comes off. An item they already own is worn, and not given again.
---@param member CBaseEntity
---@return boolean complete
xi.roguelite.giveKit = function(member)
    xi.roguelite.takeKit(member)

    for slot = xi.slot.MAIN, xi.slot.BACK do
        member:unequipItem(slot)
    end

    local items    = 0
    local complete = true
    for i, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob())) do
        if
            not member:hasItem(piece.item, xi.inv.INVENTORY) and
            member:addItem({ id = piece.item, quantity = piece.quantity or 1, silent = true })
        then
            items = bit.bor(items, bit.lshift(1, i - 1))
        end

        member:equipItem(piece.item, xi.inv.INVENTORY, piece.slot)
        complete = complete and member:getEquipID(piece.slot) == piece.item
    end

    member:setCharVar(kitJobVar, member:getMainJob())
    member:setCharVar(kitItemsVar, items)

    return complete
end
