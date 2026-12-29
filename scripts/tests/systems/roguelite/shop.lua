-----------------------------------
-- Gil and the shops of a run, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite shop', function()
    ---@type CClientEntityPair
    local player
    local companions = {}
    local prices     = xi.roguelite.gil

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
        getRun().gil   = 5000
    end

    local function getCompanion()
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:isCompanion() then
                return member
            end
        end
    end

    -- Everyone can wear these
    local function findRing(itemId)
        local entry = { item = itemId, slot = xi.slot.RING1, name = xi.roguelite.getItemName(itemId), rated = {}, augments = {}, text = xi.roguelite.describeAccessory(itemId) }
        xi.roguelite.findGear(player, getRun(), entry)
        wait(2)

        return entry
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 1 })
        stub('xi.roguelite.openMenu')
        stub('xi.roguelite.openStartMenu')
        for _, companion in ipairs(player:getCompanions()) do
            player:deleteCompanion(companion.id)
        end

        xi.companion.create(player, 'Shopa', xi.race.HUME_M, xi.job.WAR, 1)
        xi.companion.create(player, 'Shopb', xi.race.HUME_M, xi.job.WHM, 1)
        companions = player:getCompanions()
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
    end)

    it('pays for enemies and for the zone, with the bonus of the merit upgrade', function()
        assert(xi.roguelite.start(player, companions))
        wait(12)
        local run = getRun()
        assert(run.gil == 0, string.format('%d gil at the start', run.gil))
        run.upgrades = { gil = 10 }
        killAll()
        wait(20)

        local expected = math.floor((prices.enemy * run.kills + prices.room[xi.roguelite.roomType.SMALL]) * 1.3)
        assert(run.kills >= 6 and xi.roguelite.getGil(run) == expected, string.format('%d gil instead of %d', xi.roguelite.getGil(run), expected))
        assert(player:getGil() == 0 or not run.results, 'touched the gil of the player')

        -- One enemy each time adds up, although 5 gil have no whole bonus
        run.gil      = 0
        run.upgrades = { gil = 1 }
        for _ = 1, 100 do
            xi.roguelite.earnGil(run, 5)
        end

        assert(xi.roguelite.getGil(run) == 515, string.format('%d after 100 enemies', xi.roguelite.getGil(run)))
    end)

    it('gives gil in place of a boon, but not after the last zone', function()
        goToShop()
        local run     = getRun()
        local chest   = run.roomChest
        local options = xi.roguelite.getOptions(run, chest)
        assert(options[#options] == xi.roguelite.gilBoon and #options == #chest.options + 1, 'not offered')
        assert(xi.roguelite.pickUpgrade(player, 1, #options), 'not taken')
        assert(xi.roguelite.getGil(run) == 5000 + prices.boon and chest.taken and next(run.copies) == nil, 'wrong reward')
        assert(not xi.roguelite.pickUpgrade(player, 1, #options), 'taken twice')

        run.room = #run.plans
        assert(#xi.roguelite.getOptions(run, chest) == #chest.options, 'gil without a shop')
    end)

    it('sells gear once, and not without gil', function()
        goToShop()
        local run = getRun()
        xi.roguelite.stockShop(player, run, {})
        local stock = run.shop.stock
        assert(#stock == prices.armorStock + prices.accessoryStock, string.format('%d in stock', #stock))

        local armor = stock[1]
        run.gil     = prices.armor - 1
        assert(not xi.roguelite.buyGear(player, run, armor) and #run.found == 0, 'bought without gil')

        run.gil = prices.armor
        assert(xi.roguelite.buyGear(player, run, armor), 'not bought')
        assert(run.found[1] == armor and xi.roguelite.getGil(run) == 0, 'not in the gear')
        assert(not utils.contains(armor, stock), 'still in stock')
        run.gil = 5000
        assert(not xi.roguelite.buyGear(player, run, armor), 'bought twice')
    end)

    it('takes a sold piece from everyone, and leaves nobody without clothes', function()
        goToShop()
        local run       = getRun()
        local companion = getCompanion()
        local vest      = { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', level = 7, rated = {}, augments = { { name = 'HP', value = 5 } } }
        local other     = { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', level = 7, rated = {}, augments = { { name = 'HP', value = 4 } } }
        local clothes   = companion:getEquipID(xi.slot.BODY)
        xi.roguelite.findGear(player, run, vest)
        xi.roguelite.findGear(player, run, other)
        wait(2)
        assert(xi.roguelite.getWornFound(companion, run, xi.slot.BODY) == vest, 'not worn')
        assert(player:getItemCount(vest.item) == 2, 'not in the bag')

        assert(xi.roguelite.sellFound(player, run, vest), 'not sold')
        assert(xi.roguelite.getGil(run) == 5000 + prices.armor / 10, string.format('%d gil', xi.roguelite.getGil(run)))
        assert(player:getItemCount(vest.item) == 1, 'took the wrong amount')
        assert(player:findItems(vest.item)[1]:getAugment(0)[2] == 3, 'took the other one')
        assert(xi.roguelite.getWornFound(companion, run, xi.slot.BODY) == other, 'does not wear the other one')

        assert(xi.roguelite.sellFound(player, run, other) and not xi.roguelite.sellFound(player, run, other), 'sold twice')
        assert(companion:getEquipID(xi.slot.BODY) == clothes, 'has no clothes')
    end)

    it('rolls new augments for armor, for twice as much each time', function()
        goToShop()
        local run       = getRun()
        local companion = getCompanion()
        local vest      = { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', level = 7, rated = {}, augments = { { name = 'HP', value = 5 } } }
        xi.roguelite.findGear(player, run, vest)
        wait(2)
        player:equipItem(vest.item, xi.inv.INVENTORY, xi.slot.BODY)

        for i = 0, 1 do
            local before = xi.roguelite.getGil(run)
            assert(xi.roguelite.rerollFound(player, run, vest), 'no new augments')
            assert(before - xi.roguelite.getGil(run) == prices.reroll * 2 ^ i, string.format('paid %d', before - xi.roguelite.getGil(run)))
            assert(#vest.augments == 1, string.format('%d augments', #vest.augments))
            for _, member in ipairs({ player, companion }) do
                local worn   = assert(member:getEquippedItem(xi.slot.BODY), 'wears nothing')
                local packed = xi.roguelite.packAugments(vest.augments).augments[1]
                assert(worn:getID() == vest.item and worn:getAugment(0)[1] == packed.id and worn:getAugment(0)[2] == packed.value, string.format('%s has the old one', member:getName()))
                assert(member:getItemCount(vest.item) == 1, 'has two')
            end
        end

        run.gil = 1
        assert(not xi.roguelite.rerollFound(player, run, vest) and vest.rerolls == 2, 'for nothing')
    end)

    it('turns an accessory into its HQ version for everyone', function()
        goToShop()
        local run       = getRun()
        local companion = getCompanion()
        local ring      = findRing(xi.item.LEATHER_RING)
        player:equipItem(ring.item, xi.inv.INVENTORY, xi.slot.RING2)
        assert(xi.roguelite.upgradeFound(player, run, ring), 'not upgraded')
        assert(ring.item == xi.item.LEATHER_RING_P1 and ring.text == 'DEF:2', ring.text)
        assert(xi.roguelite.getGil(run) == 5000 - prices.upgradeToHQ, 'wrong price')
        assert(player:getEquipID(xi.slot.RING2) == ring.item and not player:hasItem(xi.item.LEATHER_RING), 'the player has the old one')
        assert(companion:getEquipID(xi.slot.RING1) == ring.item and not companion:hasItem(xi.item.LEATHER_RING), 'the companion has the old one')
        assert(not xi.roguelite.upgradeFound(player, run, ring), 'twice')
        assert(not xi.roguelite.getHQVersion(run, findRing(xi.item.BOMB_RING)), 'has no HQ version')
    end)

    it('sells potions that are gone after the run, and a meal that lasts into the next zone', function()
        player:addItem({ id = xi.item.POTION, silent = true })
        goToShop()
        local run = getRun()
        for _ = 1, 2 do
            assert(xi.roguelite.buyRemedy(player, run, xi.item.POTION, prices.potion), 'no potion')
        end

        assert(xi.roguelite.buyMeal(player, run), 'no meal')
        assert(xi.roguelite.getGil(run) == 5000 - 2 * prices.potion - prices.meal, 'wrong price')
        assert(player:getItemCount(xi.item.POTION) == 3, string.format('%d potions', player:getItemCount(xi.item.POTION)))

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            assert(member:hasStatusEffect(xi.effect.FOOD), string.format('%s has not eaten', member:getName()))
            local isFighter = member:getMainJob() == xi.job.WAR
            assert(member:getMod(xi.mod.FOOD_ATTP) == (isFighter and 23 or 0), string.format('%s ate the wrong thing', member:getName()))
        end

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        assert(player:getItemCount(xi.item.POTION) == 1, string.format('%d potions left', player:getItemCount(xi.item.POTION)))
    end)

    it('is there after each zone, and its menus go on', function()
        goToShop()
        local run = getRun()
        for _, name in ipairs({ 'DE_Run_Gear_Seller', 'DE_Run_Gear_Smith' }) do
            assert(player:getInstance() or player:getZone():queryEntitiesByName(name)[1], name)
        end

        findRing(xi.item.LEATHER_RING)
        local menus = {}
        stub('xi.roguelite.openLater', function(_, menu)
            table.insert(menus, menu)
        end)

        local entry
        xi.roguelite.stockShop(player, run, run.found)
        entry = run.shop.stock[1]

        local opened = {}
        stub('CBaseEntity.customMenu', function(_, menu)
            table.insert(opened, menu)
        end)

        xi.roguelite.openSeller(player, run.visit)
        xi.roguelite.openSmith(player, run.visit)
        assert(#opened == 2, string.format('%d menus', #opened))
        opened[1].options[2][2](player)
        assert(#menus[1].options == 7, string.format('%d options', #menus[1].options)) -- Close, five pieces, more
        menus[1].options[2][2](player)
        assert(run.found[2] == entry, 'bought another one')
        opened[2].options[3][2](player)
        assert(#menus[#menus].options == 2, 'no HQ to buy')

        -- An old menu does nothing in the next zone
        local amount = #menus
        run.visit    = run.visit + 1
        opened[1].options[2][2](player)
        assert(#menus == amount, 'still open')
    end)

    it('lets a thief mug for the purse', function()
        assert(xi.roguelite.start(player, companions))
        wait(12)
        local run = getRun()
        local target
        for _, mob in pairs((player:getInstance() or player:getZone()):getMobs()) do
            if mob:isAlive() and mob:getLocalVar('RogueliteRun') == player:getID() then
                target = mob
            end
        end

        player:changeJob(xi.job.THF)
        player:setLevel(35)
        stub('math.randomInt', 1)
        local action  = { setAnimation = function() end }
        local ability = { setMsg = function() end }
        local own     = player:getGil()
        assert(xi.job_utils.thief.useMug(player, target, ability, action) == prices.mug, 'nothing taken')
        assert(run.gil == prices.mug and player:getGil() == own, 'the wrong purse')
        assert(xi.job_utils.thief.useMug(player, target, ability, action) == 0, 'taken twice')
    end)
end)
