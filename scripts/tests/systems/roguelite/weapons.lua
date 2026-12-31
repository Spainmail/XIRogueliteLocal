-----------------------------------
-- Weapons, shields and ammunition of a run, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite weapons', function()
    ---@type CClientEntityPair
    local player
    local companions = {}
    local weaponType = xi.roguelite.weaponType

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function getRun()
        return xi.roguelite.runs[player:getID()]
    end

    local function killAll()
        local place = player:getInstance() or player:getZone()
        for _, mob in pairs(place:getMobs()) do
            if mob:isAlive() and mob:getLocalVar('RogueliteRun') == player:getID() then
                mob:setHP(0)
            end
        end
    end

    -- A completed first room, where everyone can wear the first sets
    local function goToShop()
        local success, reason = xi.roguelite.start(player, companions)
        assert(success, reason)
        wait(12)
        killAll()
        wait(20)
        assert(getRun().state == 3 and getRun().shop, 'no shop')
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(18)
        end

        getRun().found = {}
        player:setGil(5000)
    end

    local function getCompanion(job)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:isCompanion() and member:getMainJob() == job then
                return member
            end
        end
    end

    local function makeWeapon(itemId, augments)
        local kind = xi.roguelite.getTypeOfItem()[itemId]

        return
        {
            item     = itemId,
            slot     = xi.roguelite.getSlotOfType(kind),
            kind     = kind,
            level    = GetReadOnlyItem(itemId):getReqLvl(),
            stats    = xi.roguelite.describeWeapon(itemId),
            name     = xi.roguelite.getItemName(itemId),
            rated    = {},
            augments = augments or { { name = 'STR', value = 1 } },
        }
    end

    local function find(entry)
        xi.roguelite.findGear(player, getRun(), entry)
        wait(3)

        return entry
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 1 })
        stub('xi.roguelite.openMenu')
        stub('xi.roguelite.openStartMenu')
        for _, companion in ipairs(player:getCompanions()) do
            player:deleteCompanion(companion.id)
        end

        player:unlockJob(xi.job.RNG)
        xi.companion.create(player, 'Weapa', xi.race.HUME_M, xi.job.WAR, 1)
        xi.companion.create(player, 'Weapb', xi.race.HUME_M, xi.job.RNG, 1)
        companions = player:getCompanions()
    end)

    it('has weapons that the jobs which find them can use', function()
        for kind in pairs(xi.roguelite.weapons) do
            local last = 0
            for _, itemId in ipairs(xi.roguelite.weapons[kind]) do
                local level = xi.roguelite.foundFrom[itemId] or GetReadOnlyItem(itemId):getReqLvl()
                assert(level >= last, string.format('%d is not in order', itemId))
                assert(GetReadOnlyItem(itemId):getDamage() > 0 and GetReadOnlyItem(itemId):getDelay() > 0, string.format('%d is no weapon', itemId))
                last = level
            end
        end

        -- Everyone finds something for each of their types, up to the highest level
        for job, types in pairs(xi.roguelite.weaponTypesOfJob) do
            player:changeJob(job)
            player:setLevel(74)
            for _, kind in ipairs(types) do
                for _ = 1, 20 do
                    local entry = assert(xi.roguelite.rollWeaponFor(player, {}, false, kind), string.format('nothing for job %d and type %d', job, kind))
                    assert(player:canEquipItem(entry.item, true), string.format('job %d can not use %s', job, entry.name))
                    assert(entry.slot == xi.slot.AMMO or entry.kind, string.format('%s has no type', entry.name))
                    assert(xi.roguelite.describeFound(entry) ~= '', 'no text')
                    if entry.kind then
                        assert(entry.isStandOut or entry.level >= 45, string.format('%s is too old', entry.name))
                        assert(xi.roguelite.getWeaponWorth(job, entry.item, entry.augments), 'no worth')
                        assert(#entry.augments >= 3 or (entry.isStandOut and #entry.augments <= 2), string.format('%d augments', #entry.augments))
                    end
                end
            end
        end
    end)

    it('gives stand-outs that every skill and job can use, once in a run', function()
        local member = player
        for _, items in pairs(xi.roguelite.standOuts) do
            assert(#items == 4, string.format('%d of a skill', #items))
        end

        for _, lists in ipairs({ xi.roguelite.standOuts, xi.roguelite.jobStandOuts }) do
            for _, items in pairs(lists) do
                for _, itemId in ipairs(items) do
                    local kind   = assert(xi.roguelite.getTypeOfItem()[itemId], string.format('%d has no type', itemId))
                    local finder = false
                    for job, types in pairs(xi.roguelite.weaponTypesOfJob) do
                        member:changeJob(job)
                        member:setLevel(75)
                        finder = finder or (utils.contains(kind, types) and member:canEquipItem(itemId, true))
                    end

                    assert(finder, string.format('nobody finds %s', xi.roguelite.getItemName(itemId)))
                end
            end
        end

        player:changeJob(xi.job.WAR)
        player:setLevel(22)
        stub('math.randomInt', 1)
        local entry = xi.roguelite.rollWeaponFor(player, {}, false, weaponType.GREAT_AXE)
        assert(entry.item == xi.item.MAMMUT and entry.isStandOut, entry.name)
        local again = xi.roguelite.rollWeaponFor(player, { entry }, false, weaponType.GREAT_AXE)
        assert(again.item == xi.item.NECKCHOPPER and not again.isStandOut, again.name)
        local sold = xi.roguelite.rollWeaponFor(player, {}, true, weaponType.GREAT_AXE)
        assert(sold.item == xi.item.NECKCHOPPER, sold.name)
    end)

    it('gives the member with the oldest weapon a newer one', function()
        goToShop()
        local warrior = getCompanion(xi.job.WAR)
        local ranger  = getCompanion(xi.job.RNG)
        local axe     = makeWeapon(xi.item.BONE_AXE)
        local bow     = makeWeapon(xi.item.POWER_BOW)
        for _ = 1, 20 do
            local entry = xi.roguelite.rollWeapon({ warrior, ranger }, { axe }, true)
            assert(ranger:canEquipItem(entry.item, true) and utils.contains(entry.kind, xi.roguelite.weaponTypesOfJob[xi.job.RNG]), string.format('%s is not for the ranger', entry.name))
        end

        -- The ranger has the newest bow now, and the warrior could get nothing newer than their axe
        warrior:setLevel(20)
        for _ = 1, 20 do
            local entry = xi.roguelite.rollWeapon({ warrior, ranger }, { axe, bow }, true)
            assert(utils.contains(entry.kind, xi.roguelite.weaponTypesOfJob[xi.job.WAR]), string.format('%s is not for the warrior', entry.name))
        end
    end)

    it('lets a companion change to a better weapon of the same type, and to others when the player says so', function()
        goToShop()
        local run     = getRun()
        local warrior = getCompanion(xi.job.WAR)
        local voulge  = find(makeWeapon(xi.item.MOTH_AXE))
        assert(warrior:getEquipID(xi.slot.MAIN) == xi.item.BRONZE_AXE, 'changed to another type')

        local axe = find(makeWeapon(xi.item.BONE_AXE))
        assert(warrior:getEquipID(xi.slot.MAIN) == axe.item, 'kept the old axe')
        assert(warrior:getEquipID(xi.slot.SUB) == xi.item.LAUAN_SHIELD, 'lost the shield')

        local shield = { item = xi.item.ELM_SHIELD, slot = xi.slot.SUB, name = 'Elm Shield', level = 13, rated = {}, augments = { { name = 'HP', value = 5 } } }
        find(shield)
        assert(warrior:getEquipID(xi.slot.SUB) == shield.item, 'no new shield')

        assert(xi.roguelite.wearFound(warrior, run, voulge), 'can not wear it')
        assert(warrior:getEquipID(xi.slot.MAIN) == voulge.item and warrior:getEquipID(xi.slot.SUB) == 0, 'not in both hands')
        assert(xi.roguelite.wearFound(warrior, run, axe), 'can not go back')
        assert(warrior:getEquipID(xi.slot.MAIN) == axe.item, 'no axe')
        assert(warrior:getEquipID(xi.slot.SUB) == shield.item, 'the shield is off')

        -- What they started with comes back
        assert(xi.roguelite.sellFound(player, run, axe), 'not sold')
        assert(warrior:getEquipID(xi.slot.MAIN) == xi.item.BRONZE_AXE, 'no weapon')
        assert(player:getGil() == 5000 + xi.roguelite.gil.weapon / 10, 'wrong price')

        assert(player:hasItem(voulge.item) and player:hasItem(shield.item), 'the player has none')
        player:equipItem(voulge.item, xi.inv.INVENTORY, xi.slot.MAIN)
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        for _, itemId in ipairs({ voulge.item, shield.item, axe.item }) do
            assert(not player:hasItem(itemId) and not warrior:hasItem(itemId), string.format('%d is left', itemId))
        end
    end)

    it('trades a weapon for one of a type that the party uses', function()
        goToShop()
        local run  = getRun()
        local used = { weaponType.AXE, weaponType.BOW }
        find(makeWeapon(xi.item.MOTH_AXE))
        for i = 1, 5 do
            player:setGil(5000)
            local old = run.found[#run.found]
            assert(xi.roguelite.tradeFound(player, run, old), 'no trade')
            local new = run.found[#run.found]
            assert(#run.found == 1 and new ~= old, string.format('%d found', #run.found))
            assert(utils.contains(new.kind, used) and not new.isStandOut, string.format('%s at %d', new.name, i))
            assert(player:getGil() == 5000 - xi.roguelite.gil.trade, 'wrong price')
        end
    end)

    it('always has plain ammunition for a ranger, and special kinds when they are found', function()
        goToShop()
        local run    = getRun()
        local ranger = getCompanion(xi.job.RNG)
        wait(2)
        assert(ranger:getEquipID(xi.slot.AMMO) == xi.item.IRON_ARROW, string.format('%d at level 18', ranger:getEquipID(xi.slot.AMMO)))
        assert(ranger:getMod(xi.mod.RECYCLE) >= 100, 'it runs out')

        local function findAmmo(itemId)
            return find({ item = itemId, slot = xi.slot.AMMO, name = 'Ammo', level = 1, rated = {}, augments = {}, text = 'Ammo' })
        end

        findAmmo(xi.item.SLEEP_BOLT)
        findAmmo(xi.item.ACID_BOLT)
        assert(ranger:getEquipID(xi.slot.AMMO) == xi.item.IRON_ARROW, 'bolts for a bow')

        findAmmo(xi.item.FANG_ARROW)
        assert(ranger:getEquipID(xi.slot.AMMO) == xi.item.FANG_ARROW, 'not the special one')

        -- Another weapon has other ammunition
        assert(xi.roguelite.wearFound(ranger, run, find(makeWeapon(xi.item.CROSSBOW))), 'no crossbow')
        wait(3)
        assert(ranger:getEquipID(xi.slot.AMMO) == xi.item.ACID_BOLT, string.format('%d for the crossbow', ranger:getEquipID(xi.slot.AMMO)))

        assert(xi.roguelite.wearFound(ranger, run, find(makeWeapon(xi.item.BANDITS_GUN))), 'no gun')
        wait(2)
        assert(ranger:getEquipID(xi.slot.AMMO) == xi.item.COPPER_BULLET, string.format('%d for the gun', ranger:getEquipID(xi.slot.AMMO)))

        -- Special ones are found once, for what they hold
        stub('math.randomInt', 1)
        ranger:setLevel(30)
        local entry = xi.roguelite.rollWeaponFor(ranger, run.found, false)
        assert(entry.item == xi.item.SPARTAN_BULLET, entry.name)
        assert(xi.roguelite.rollWeaponFor(ranger, { entry }, false).kind, 'found twice')
    end)

    it('keeps what was put on right after zoning', function()
        player:changeJob(xi.job.WAR)
        player:setLevel(20)
        player:addItem(xi.item.BONE_AXE)
        player:unequipItem(xi.slot.MAIN)
        player:gotoZone(xi.zone.EAST_RONFAURE)
        player:equipItem(xi.item.BONE_AXE, nil, xi.slot.MAIN)
        xi.test.world:savePlayers()
        player:gotoZone(xi.zone.WEST_RONFAURE)
        assert(player:getEquipID(xi.slot.MAIN) == xi.item.BONE_AXE, string.format('%d instead of the axe', player:getEquipID(xi.slot.MAIN)))
    end)

    it('has augments that work on weapons', function()
        goToShop()
        local run     = getRun()
        local warrior = getCompanion(xi.job.WAR)
        local ranger  = getCompanion(xi.job.RNG)
        local plain   = find(makeWeapon(xi.item.BONE_AXE, { { name = 'STR', value = 1 } }))
        xi.roguelite.wearFound(warrior, run, plain)
        local before = warrior:getWeaponDmg()
        local better = find(makeWeapon(xi.item.BONE_AXE,
        {
            { name = 'DAMAGE',   value = 3   },
            { name = 'TP_BONUS', value = 100 },
            { name = 'DELAY',    value = 4   },
        }))
        assert(xi.roguelite.getWornSlot(warrior, run, better), 'does not put on the better one')
        assert(warrior:getWeaponDmg() == before + 3, string.format('%d damage, and %d before', warrior:getWeaponDmg(), before))
        assert(warrior:getMod(xi.mod.TP_BONUS) == 100, string.format('%d TP Bonus', warrior:getMod(xi.mod.TP_BONUS)))
        assert(warrior:getMod(xi.mod.DELAYP) == -4, string.format('%d delay', warrior:getMod(xi.mod.DELAYP)))

        assert(xi.roguelite.wearFound(ranger, run, find(makeWeapon(xi.item.POWER_BOW))), 'can not wear the plain bow')
        before = ranger:getRangedDmg()
        local bow = find(makeWeapon(xi.item.POWER_BOW, { { name = 'RANGED_DAMAGE', value = 5 } }))
        assert(xi.roguelite.getWornSlot(ranger, run, bow), 'does not put on the bow')
        assert(ranger:getRangedDmg() == before + 5, string.format('%d damage, and %d before', ranger:getRangedDmg(), before))
    end)
end)
