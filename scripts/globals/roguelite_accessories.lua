-----------------------------------
-- Accessories that are found in roguelite runs
-- Ordinary pieces of the game with their own stats and levels, without augments. Tuning happens here.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_augments')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

xi.roguelite.enemyAccessoryChance = 3  -- Of an accessory from each ordinary enemy, in percent
xi.roguelite.sideAccessoryOdds    = 33 -- Of an accessory in place of armor from a side objective, in percent
xi.roguelite.hqChance             = 25 -- Of the HQ version when a piece has one, in percent
xi.roguelite.levelsAhead          = 5  -- Pieces up to this far above the level of a member can be found

local neck  = { xi.slot.NECK }
local waist = { xi.slot.WAIST }
local back  = { xi.slot.BACK }
local ears  = { xi.slot.EAR1, xi.slot.EAR2 }
local rings = { xi.slot.RING1, xi.slot.RING2 }

-- The first item is the normal version, the second one the HQ version.
-- lastLevel is the highest level in the party at which it can still be found. Without one it never stops.
xi.roguelite.accessories =
{
    { slots = neck,  items = { xi.item.PILE_CHAIN                                 }, lastLevel = 30 },
    { slots = neck,  items = { xi.item.JUSTICE_BADGE                              }, lastLevel = 30 },
    { slots = neck,  items = { xi.item.RABBIT_CHARM                               }, lastLevel = 30 },
    { slots = neck,  items = { xi.item.ARMIGERS_LACE                              }, lastLevel = 30 },
    { slots = neck,  items = { xi.item.RANGERS_NECKLACE                           }, lastLevel = 30 },
    { slots = neck,  items = { xi.item.FOCUS_COLLAR, xi.item.FOCUS_COLLAR_P1      }, lastLevel = 30 },
    { slots = waist, items = { xi.item.BLOOD_STONE, xi.item.BLOOD_STONE_P1        }, lastLevel = 30 },
    { slots = waist, items = { xi.item.HEKO_OBI, xi.item.HEKO_OBI_P1              }, lastLevel = 15 },
    { slots = waist, items = { xi.item.FRIARS_ROPE                                }, lastLevel = 30 },
    { slots = waist, items = { xi.item.WARRIORS_BELT, xi.item.WARRIORS_BELT_P1    }, lastLevel = 30 },
    { slots = waist, items = { xi.item.BARBARIANS_BELT, xi.item.BRAVE_BELT        }, lastLevel = 30 },
    { slots = waist, items = { xi.item.PURPLE_BELT                                }, lastLevel = 30 },
    { slots = back,  items = { xi.item.RABBIT_MANTLE, xi.item.RABBIT_MANTLE_P1    }, lastLevel = 15 },
    { slots = back,  items = { xi.item.CAPE, xi.item.CAPE_P1                      }, lastLevel = 15 },
    { slots = back,  items = { xi.item.MIST_SILK_CAPE                             }, lastLevel = 30 },
    { slots = back,  items = { xi.item.TRAVELERS_MANTLE                           }, lastLevel = 30 },
    { slots = back,  items = { xi.item.BESIEGER_MANTLE                            }, lastLevel = 30 },
    { slots = ears,  items = { xi.item.OPAL_EARRING, xi.item.HOPE_EARRING         }, lastLevel = 30 },
    { slots = ears,  items = { xi.item.ONYX_EARRING, xi.item.ENERGY_EARRING       }, lastLevel = 30 },
    { slots = ears,  items = { xi.item.OPTICAL_EARRING                            }, lastLevel = 30 },
    { slots = ears,  items = { xi.item.SILVER_EARRING, xi.item.SILVER_EARRING_P1  }, lastLevel = 30 },
    { slots = ears,  items = { xi.item.BONE_EARRING, xi.item.BONE_EARRING_P1      }, lastLevel = 30 },
    { slots = rings, items = { xi.item.SAN_DORIAN_RING                            }, lastLevel = 30 },
    { slots = rings, items = { xi.item.BASTOKAN_RING                              }, lastLevel = 30 },
    { slots = rings, items = { xi.item.WINDURSTIAN_RING                           }, lastLevel = 30 },
    { slots = rings, items = { xi.item.SAINTLY_RING, xi.item.SAINTLY_RING_P1      }, lastLevel = 30 },
    { slots = rings, items = { xi.item.EREMITES_RING, xi.item.EREMITES_RING_P1    }, lastLevel = 30 },
    { slots = rings, items = { xi.item.SARDONYX_RING, xi.item.COURAGE_RING        }, lastLevel = 30 },
    { slots = rings, items = { xi.item.AMETHYST_RING, xi.item.BALANCE_RING        }, lastLevel = 30 },
    { slots = rings, items = { xi.item.AMBER_RING, xi.item.STAMINA_RING           }, lastLevel = 30 },
    { slots = rings, items = { xi.item.TOURMALINE_RING, xi.item.REFLEX_RING       }, lastLevel = 30 },
    { slots = rings, items = { xi.item.ONYX_RING, xi.item.ENERGY_RING             }, lastLevel = 30 },
    { slots = rings, items = { xi.item.LEATHER_RING, xi.item.LEATHER_RING_P1      }, lastLevel = 15 },
    { slots = rings, items = { xi.item.BONE_RING, xi.item.BONE_RING_P1            }, lastLevel = 30 },
    { slots = rings, items = { xi.item.BOMB_RING                                  }, lastLevel = 30 },
}

-- What is shown and rated. augment is the one in xi.roguelite.augments with the same stat, which knows its worth and who
-- it is useful for. scale is for stats that the server counts in smaller steps.
local stats =
{
    { mod = xi.mod.DEF,                   text = 'DEF:%d',                     worth = 1                                         },
    { mod = xi.mod.HP,                    text = 'HP%+d',                      augment = 'HP'                                    },
    { mod = xi.mod.MP,                    text = 'MP%+d',                      augment = 'MP'                                    },
    { mod = xi.mod.STR,                   text = 'STR%+d',                     augment = 'STR'                                   },
    { mod = xi.mod.DEX,                   text = 'DEX%+d',                     augment = 'DEX'                                   },
    { mod = xi.mod.VIT,                   text = 'VIT%+d',                     augment = 'VIT'                                   },
    { mod = xi.mod.AGI,                   text = 'AGI%+d',                     augment = 'AGI'                                   },
    { mod = xi.mod.INT,                   text = 'INT%+d',                     augment = 'INT'                                   },
    { mod = xi.mod.MND,                   text = 'MND%+d',                     augment = 'MND'                                   },
    { mod = xi.mod.ACC,                   text = 'Accuracy%+d',                augment = 'ACCURACY'                              },
    { mod = xi.mod.ATT,                   text = 'Attack%+d',                  augment = 'ATTACK'                                },
    { mod = xi.mod.RACC,                  text = 'Ranged Accuracy%+d',         augment = 'RANGED_ACCURACY'                       },
    { mod = xi.mod.RATT,                  text = 'Ranged Attack%+d',           augment = 'RANGED_ATTACK'                         },
    { mod = xi.mod.EVA,                   text = 'Evasion%+d',                 augment = 'EVASION'                               },
    { mod = xi.mod.MACC,                  text = 'Magic Accuracy%+d',          augment = 'MAGIC_ACCURACY'                        },
    { mod = xi.mod.MATT,                  text = 'Magic Attack%+d',            augment = 'MAGIC_ATTACK'                          },
    { mod = xi.mod.CURE_POTENCY,          text = 'Cure potency%+d%%',          augment = 'CURE_POTENCY'                          },
    { mod = xi.mod.COUNTER,               text = 'Counter%+d',                 augment = 'COUNTER'                               },
    { mod = xi.mod.DOUBLE_ATTACK,         text = 'Double Attack%+d%%',         augment = 'DOUBLE_ATTACK'                         },
    { mod = xi.mod.HASTE_GEAR,            text = 'Haste%+d%%',                 augment = 'HASTE', scale = 100                    },
    { mod = xi.mod.STEAL,                 text = 'Steal%+d',                   worth = 0.5                                       },
    { mod = xi.mod.SPELLINTERRUPT,        text = 'Spell interruption rate -%d%%', worth = 0.2                                    },
}

local pieceOfItem

-- The entry of the list for each item, normal and HQ
---@return table<integer, table>
xi.roguelite.getAccessoryOfItem = function()
    if not pieceOfItem then
        pieceOfItem = {}
        for _, piece in ipairs(xi.roguelite.accessories) do
            for _, itemId in ipairs(piece.items) do
                pieceOfItem[itemId] = piece
            end
        end

        -- Ammunition has no augments either, so it is given and taken back in the same way
        for _, lists in pairs(xi.roguelite.ammunition) do
            for _, items in pairs(lists) do
                for _, itemId in ipairs(items) do
                    pieceOfItem[itemId] = { slots = { xi.slot.AMMO }, items = { itemId }, quantity = 99 }
                end
            end
        end

        for _, itemId in ipairs(xi.roguelite.shurikens) do
            pieceOfItem[itemId] = { slots = { xi.slot.AMMO }, items = { itemId }, quantity = 99 }
        end

        for _, jug in ipairs(xi.job_utils.beastmaster.jugs) do
            pieceOfItem[jug.item] = { slots = { xi.slot.AMMO }, items = { jug.item } }
        end

        for _, itemId in ipairs(xi.roguelite.instruments) do
            pieceOfItem[itemId] = { slots = { xi.slot.RANGED }, items = { itemId } }
        end
    end

    return pieceOfItem
end

---@param itemId integer
---@return string
xi.roguelite.describeAccessory = function(itemId)
    local item  = GetReadOnlyItem(itemId)
    local texts = {}
    for _, stat in ipairs(stats) do
        local value = item:getMod(stat.mod)
        if value ~= 0 then
            table.insert(texts, string.format(stat.text, value / (stat.scale or 1)))
        end
    end

    return table.concat(texts, ', ')
end

-- How good it is for this job, where a point of defense is 1. Stats that the job has no use for don't count.
---@param job xi.job
---@param itemId integer
---@return number
xi.roguelite.getAccessoryWorth = function(job, itemId)
    local item   = GetReadOnlyItem(itemId)
    local useful = xi.roguelite.getUsefulAugments(job)
    local worth  = 0
    for _, stat in ipairs(stats) do
        local value = item:getMod(stat.mod) / (stat.scale or 1)
        if stat.worth then
            worth = worth + stat.worth * value
        elseif useful[stat.augment] then
            worth = worth + xi.roguelite.augments[stat.augment].worth * value
        end
    end

    return worth
end

-- How many of these slots are in use, or will be with what the party has found
local function countFilled(member, piece, found)
    local worn = 0
    for _, slot in ipairs(piece.slots) do
        if member:getEquipID(slot) ~= 0 then
            worn = worn + 1
        end
    end

    local pieces = {}
    local amount = 0
    for _, entry in ipairs(found) do
        local other = xi.roguelite.getAccessoryOfItem()[entry.item]
        if
            other and
            other.slots == piece.slots and
            not pieces[other] and
            member:canEquipItem(entry.item) and
            xi.roguelite.getAccessoryWorth(member:getMainJob(), entry.item) > 0
        then
            pieces[other] = true
            amount        = amount + 1
        end
    end

    return math.max(worn, amount)
end

-- A piece that is of use to someone in the party now or soon. Those for an empty slot come first.
---@param members CBaseEntity[]
---@param found table[] What the party has, and what is in the same chest
---@return table? entry For run.found
xi.roguelite.rollAccessory = function(members, found)
    local have     = {}
    local maxLevel = 0
    for _, entry in ipairs(found) do
        have[entry.item] = true
    end

    for _, member in ipairs(members) do
        maxLevel = math.max(maxLevel, member:getMainLvl())
    end

    local filling, others = {}, {}
    for _, piece in ipairs(xi.roguelite.accessories) do
        local normal, hq = unpack(piece.items)
        local isPossible = not have[hq or normal] and maxLevel <= (piece.lastLevel or maxLevel)
        local isUseful   = false
        local fills      = false
        for _, member in ipairs(isPossible and members or {}) do
            if
                member:canEquipItem(normal) and
                GetReadOnlyItem(normal):getReqLvl() <= member:getMainLvl() + xi.roguelite.levelsAhead and
                xi.roguelite.getAccessoryWorth(member:getMainJob(), normal) > 0
            then
                isUseful = true
                fills    = fills or (not have[normal] and countFilled(member, piece, found) < #piece.slots)
            end
        end

        if isUseful then
            table.insert(fills and filling or others, piece)
        end
    end

    local pool = #filling > 0 and filling or others
    if #pool == 0 then
        return nil
    end

    local piece      = pool[math.randomInt(1, #pool)]
    local normal, hq = unpack(piece.items)
    local isHQ       = hq and (have[normal] or math.randomInt(1, 100) <= xi.roguelite.hqChance)
    local itemId     = isHQ and hq or normal

    return
    {
        item     = itemId,
        slot     = piece.slots[1],
        level    = GetReadOnlyItem(itemId):getReqLvl(),
        augments = {},
        text     = xi.roguelite.describeAccessory(itemId),
        rated    = {},
        name     = xi.roguelite.getItemName(itemId),
    }
end

-----------------------------------
-- Giving and taking back
-- Without augments they look like a piece that somebody owned before, so it is written down who got what
-----------------------------------

local givenVar = '[Run]Given%d'
local countVar = '[Run]Given'

-- Nobody gets a second one of what they own
---@param member CBaseEntity
---@param itemId integer
---@return boolean hasIt
xi.roguelite.giveAccessory = function(member, itemId)
    xi.roguelite.allowGear(member, itemId)
    if member:hasItem(itemId, xi.inv.INVENTORY) then
        return true
    end

    if
        member:getFreeSlotsCount() == 0 or
        member:hasItem(itemId) or
        not member:addItem({ id = itemId, quantity = xi.roguelite.getAccessoryOfItem()[itemId].quantity or 1, silent = true })
    then
        return false
    end

    member:setCharVar(string.format(givenVar, itemId), 1)
    member:setCharVar(countVar, member:getCharVar(countVar) + 1)

    return true
end

-- Their own stays
---@param member CBaseEntity
---@param itemId integer
xi.roguelite.takeAccessory = function(member, itemId)
    local varName = string.format(givenVar, itemId)
    if member:getCharVar(varName) == 0 then
        return
    end

    for _, slot in ipairs(xi.roguelite.getAccessoryOfItem()[itemId].slots) do
        if member:getEquipID(slot) == itemId then
            member:unequipItem(slot)
        end
    end

    local item = member:findItems(itemId)[1]
    if item then
        member:delItemAt(itemId, item:getQuantity(), item:getLocationID(), item:getSlotID())
    end

    member:setCharVar(varName, 0)
    member:setCharVar(countVar, member:getCharVar(countVar) - 1)
end

---@param member CBaseEntity
xi.roguelite.takeAccessories = function(member)
    if member:getCharVar(countVar) == 0 then
        return
    end

    for itemId in pairs(xi.roguelite.getAccessoryOfItem()) do
        xi.roguelite.takeAccessory(member, itemId)
    end
end
