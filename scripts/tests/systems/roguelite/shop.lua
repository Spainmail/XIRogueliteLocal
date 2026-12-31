-----------------------------------
-- Gil and the shops of a run, see docs/roguelite_runs.md
-----------------------------------

local ffi          = require('ffi')
local packetReader = require('scripts.tests.helpers.packet_reader')
local protocol     = require('launcher/addons/roguelite/protocol') -- Of the run window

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
        player:setGil(5000)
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

    it('gives food to a companion, who eats it once there is room for it', function()
        goToShop()
        local run      = getRun()
        local memberId = getCompanion():getID()
        local jerky    = xi.item.STRIP_OF_MEAT_JERKY
        local crab     = xi.item.BOILED_CRAB
        local pie      = xi.item.APPLE_PIE
        for _, itemId in ipairs({ jerky, crab, pie }) do
            while player:getItemCount(itemId) > 0 do -- From the enemies before
                player:delItem(itemId, 1)
            end

            player:addItem(itemId)
        end

        local function getEaten()
            local effect = getCompanion():getStatusEffect(xi.effect.FOOD)

            return effect and effect:getSourceTypeParam()
        end

        assert(not xi.roguelite.feed(player, memberId, xi.item.POTION), 'ate a potion')
        assert(not xi.roguelite.feed(player, player:getID(), jerky), 'the player eats from the bag')
        assert(xi.roguelite.feed(player, memberId, jerky) and getEaten() == jerky and player:getItemCount(jerky) == 0, 'did not eat')

        -- The second one waits, and comes back for the third
        assert(xi.roguelite.feed(player, memberId, crab) and getEaten() == jerky and player:getItemCount(crab) == 0, 'the crab does not wait')
        assert(xi.roguelite.feed(player, memberId, pie) and run.meals[memberId] == pie and player:getItemCount(crab) == 1, 'the crab did not come back')

        getCompanion():delStatusEffect(xi.effect.FOOD)
        wait(2)
        assert(getEaten() == pie and not run.meals[memberId], 'did not eat the pie')
        assert(not xi.roguelite.feed(player, memberId, pie), 'gave a pie that is gone')
    end)

    it('pays for enemies and for the zone, with the bonus of the merit upgrade', function()
        assert(xi.roguelite.start(player, companions))
        wait(12)
        local run = getRun()
        assert(player:getGil() == 0, string.format('%d gil at the start', player:getGil()))
        run.upgrades = { gil = 10 }
        killAll()
        wait(20)

        local expected = math.floor((prices.enemy * run.kills + prices.room[xi.roguelite.roomType.SMALL]) * 1.3)
        assert(run.kills > 0 and player:getGil() == expected, string.format('%d gil instead of %d', player:getGil(), expected))

        -- One enemy each time adds up, although 5 gil have no whole bonus
        player:setGil(0)
        run.gilPart  = 0
        run.upgrades = { gil = 1 }
        for _ = 1, 100 do
            xi.roguelite.earnGil(player, run, 5)
        end

        assert(player:getGil() == 515, string.format('%d after 100 enemies', player:getGil()))
    end)

    it('gives gil in place of a boon, but not after the last zone', function()
        goToShop()
        local run     = getRun()
        local chest   = run.roomChest
        local options = xi.roguelite.getOptions(run, chest)
        assert(options[#options].name == string.format('%d gil', prices.boon) and #options == #chest.options + 1, 'not offered')
        assert(xi.roguelite.pickUpgrade(player, 1, #options), 'not taken')
        assert(player:getGil() == 5000 + prices.boon and chest.taken and next(run.copies) == nil, 'wrong reward')
        assert(not xi.roguelite.pickUpgrade(player, 1, #options), 'taken twice')

        -- It tells what it really pays
        run.upgrades = { gil = 1 }
        options      = xi.roguelite.getOptions(run, chest)
        assert(options[#options].name == '206 gil', options[#options].name)

        run.room = #run.plans
        assert(#xi.roguelite.getOptions(run, chest) == #chest.options, 'gil without a shop')
    end)

    it('sells gear once, and not without gil', function()
        goToShop()
        local run = getRun()
        xi.roguelite.stockShop(player, run, {})
        local stock = run.shop.stock
        assert(#stock == prices.armorStock + prices.weaponStock + prices.accessoryStock, string.format('%d in stock', #stock))

        local armor = stock[1]
        player:setGil(prices.armor - 1)
        assert(not xi.roguelite.buyGear(player, run, armor) and #run.found == 0, 'bought without gil')

        player:setGil(prices.armor)
        assert(xi.roguelite.buyGear(player, run, armor), 'not bought')
        assert(run.found[1] == armor and player:getGil() == 0, 'not in the gear')
        assert(not utils.contains(armor, stock), 'still in stock')
        player:setGil(5000)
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
        assert(player:getGil() == 5000 + prices.armor / 10, string.format('%d gil', player:getGil()))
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
            local before = player:getGil()
            assert(xi.roguelite.rerollFound(player, run, vest), 'no new augments')
            assert(before - player:getGil() == prices.reroll * 2 ^ i, string.format('paid %d', before - player:getGil()))
            wait(2)
            assert(#vest.augments == 1, string.format('%d augments', #vest.augments))
            for _, member in ipairs({ player, companion }) do
                local worn   = assert(member:getEquippedItem(xi.slot.BODY), 'wears nothing')
                local packed = xi.roguelite.packAugments(vest.augments).augments[1]
                assert(worn:getID() == vest.item and worn:getAugment(0)[1] == packed.id and worn:getAugment(0)[2] == packed.value, string.format('%s has the old one', member:getName()))
                assert(member:getItemCount(vest.item) == 1, 'has two')
            end
        end

        player:setGil(1)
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
        assert(player:getGil() == 5000 - prices.upgradeToHQ, 'wrong price')
        wait(2)
        assert(player:getEquipID(xi.slot.RING2) == ring.item and not player:hasItem(xi.item.LEATHER_RING), 'the player has the old one')

        -- An enemy can have dropped another ring, which takes the first finger
        local worn = set({ companion:getEquipID(xi.slot.RING1), companion:getEquipID(xi.slot.RING2) })
        assert(worn[ring.item] and not companion:hasItem(xi.item.LEATHER_RING), 'the companion has the old one')
        assert(not xi.roguelite.upgradeFound(player, run, ring), 'twice')
        assert(not xi.roguelite.getHQVersion(run, findRing(xi.item.BOMB_RING)), 'has no HQ version')
    end)

    it('takes back potions and food that are left, but not those from before', function()
        player:addItem({ id = xi.item.POTION, silent = true })
        goToShop()
        for _ = 1, 2 do
            assert(xi.roguelite.buyRemedy(player, xi.item.POTION, prices.potion), 'no potion')
        end

        assert(player:getGil() == 5000 - 2 * prices.potion, 'wrong price')
        assert(player:getItemCount(xi.item.POTION) == 3, string.format('%d potions', player:getItemCount(xi.item.POTION)))

        local foods = { xi.item.STRIP_OF_MEAT_JERKY, xi.item.BOILED_CRAB, xi.item.APPLE_PIE }
        stub('math.randomInt', 1)
        xi.roguelite.dropFood(player)

        assert(player:hasItem(foods[1]), 'no food')
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        assert(player:getItemCount(xi.item.POTION) == 1, string.format('%d potions left', player:getItemCount(xi.item.POTION)))
        assert(not player:hasItem(foods[1]), 'food is left')
    end)

    it('leaves no gil after a run', function()
        player:setGil(777)
        local success = xi.roguelite.start(player, companions)
        assert(success and player:getGil() == 0, string.format('%d gil at the start', player:getGil()))
        player:setGil(50)
        wait(12)
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        assert(player:getGil() == 0, string.format('%d gil after the run', player:getGil()))
    end)

    it('shows whole lines, because the game cuts off long menus', function()
        goToShop()
        local run   = getRun()
        local entry = { item = xi.item.TRAVELERS_MANTLE, slot = xi.slot.BACK, name = xi.roguelite.getItemName(xi.item.TRAVELERS_MANTLE), rated = {}, augments = {}, text = '' }
        run.shop.stock = { entry, entry, entry, entry, entry, entry }

        local menus = {}
        stub('xi.roguelite.openLater', function(_, menu)
            table.insert(menus, menu)
        end)

        local seller
        stub('CBaseEntity.customMenu', function(_, menu)
            seller = menu
        end)

        xi.roguelite.openSeller(player, run.visit)
        seller.options[2][2](player)
        local listed = 0
        while #menus > 0 do
            local menu   = table.remove(menus)
            local length = #menu.title + 2
            for _, option in ipairs(menu.options) do
                length = length + #option[1] + 2
                listed = listed + (string.find(option[1], 'gil') and 1 or 0)
            end

            assert(length <= 150, string.format('%d characters', length))
            local last = menu.options[#menu.options]
            if last[1] == 'More' then
                last[2](player)
            end
        end

        assert(listed == 6, string.format('%d of 6 in the lists', listed))
    end)

    it('is not the only source: enemies drop accessories and food', function()
        local chances = { xi.roguelite.enemyAccessoryChance, xi.roguelite.gil.foodChance }
        xi.roguelite.enemyAccessoryChance = 100
        xi.roguelite.gil.foodChance       = 100
        assert(xi.roguelite.start(player, companions))
        wait(12)
        local before = #getRun().found
        player.packets:clear()
        killAll()
        wait(2)
        xi.roguelite.enemyAccessoryChance = chances[1]
        xi.roguelite.gil.foodChance       = chances[2]

        local accessories = 0
        for _, entry in ipairs(getRun().found) do
            accessories = accessories + (xi.roguelite.getAccessoryOfItem()[entry.item] and 1 or 0)
        end

        local food = 0
        for _, itemId in ipairs({ xi.item.STRIP_OF_MEAT_JERKY, xi.item.BOILED_CRAB, xi.item.APPLE_PIE }) do
            food = food + player:getItemCount(itemId)
        end

        assert(#getRun().found > before and accessories > 0, 'no accessory')
        assert(food > 0, 'no food')
        assert(packetReader.saidMessage(player, zones[player:getZoneID()].text.ITEM_OBTAINED), 'not in a message of the game')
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
        assert(#menus[1].options > 2 and menus[1].options[#menus[1].options][1] == 'More', string.format('%d options', #menus[1].options))
        menus[1].options[2][2](player)
        assert(run.found[2] == entry, 'bought another one')
        opened[2].options[4][2](player)
        assert(#menus[#menus].options == 2, 'no HQ to buy')

        -- An old menu does nothing in the next zone
        local amount = #menus
        run.visit    = run.visit + 1
        opened[1].options[2][2](player)
        assert(#menus == amount, 'still open')
    end)

    it('shows a window in place of the menus, when the game has one', function()
        goToShop()
        local run    = getRun()
        local opened = 0
        stub('CBaseEntity.customMenu', function()
            opened = opened + 1
        end)

        local function send(command)
            local bytes = protocol.pack_command(command)
            player.packets:send(protocol.chat_id, ffi.new('uint8_t[?]', #bytes, bytes), #bytes)
            xi.test.world:tick()
        end

        -- The newest shop since the last call
        local follow = protocol.new_state()
        local function readShop()
            local read = protocol.new_reader()
            local shop
            for _, packet in ipairs(player.packets:getIncoming()) do
                if packet.type == protocol.packet_id then
                    local text = read(string.char(unpack(packet.data, 0, packet.size - 1)))
                    local news = text and follow(text)
                    shop       = news and news.shop or shop
                end
            end

            player.packets:clear()

            return shop
        end

        xi.roguelite.openSeller(player, run.visit)
        assert(opened == 1 and not readShop(), 'a window that the game does not have')

        send('!run ui 1')
        xi.roguelite.openSeller(player, run.visit)
        assert(opened == 1, 'the menu as well')
        local shop  = assert(readShop(), 'no window')
        local entry = run.shop.stock[2]
        local good  = shop.lists[1].goods[2]
        assert(shop.gil == 5000 and #shop.lists == 3 and #shop.lists[1].goods == #run.shop.stock, 'wrong stock')
        assert(good.item == entry.item and good.slot == entry.slot and good.text == xi.roguelite.describeAugments(entry.augments), good.name)
        assert(shop.lists[2].goods[1].item == xi.item.POTION and shop.lists[2].goods[1].price == prices.potion, 'no potions')

        send(string.format('!run shop 1 2 %d', shop.number))
        send(string.format('!run shop 1 2 %d', shop.number)) -- A click on what the window showed before
        assert(#run.found == 1 and run.found[1] == entry and player:getGil() == 5000 - good.price, string.format('%d pieces, %d gil', #run.found, player:getGil()))
        shop = assert(readShop(), 'nothing new after buying')
        assert(shop.gil == player:getGil() and #shop.lists[3].goods == 1, 'not to sell')

        send(string.format('!run shop 3 1 %d', shop.number))
        assert(#run.found == 0, 'not sold')
        send(string.format('!run shop 9 9 %d', shop.number + 1))
        send('!run shop 0')
        readShop()
        send(string.format('!run shop 1 1 %d', shop.number + 2))
        assert(#run.found == 0, 'bought in a closed shop')

        findRing(xi.item.LEATHER_RING)
        xi.roguelite.openSmith(player, run.visit)
        shop = assert(readShop(), 'no smith')
        good = shop.lists[3].goods[1]
        assert(good.item == xi.roguelite.getHQVersion(run, run.found[1]) and good.note ~= '', 'not the HQ version')

        player:setPos(player:getXPos() + 30, player:getYPos(), player:getZPos())
        wait(2)
        shop = assert(readShop(), 'nothing after walking away')
        assert(not shop.name and not run.shopWindow, 'still open')
    end)

    it('sells jugs and ammunition with the potions', function()
        goToShop()
        local run   = getRun()
        local lists = xi.roguelite.shopLists.seller
        player:changeJob(xi.job.RNG)
        player:setLevel(30)
        player:addItem(xi.item.SELF_BOW)
        player:equipItem(xi.item.SELF_BOW, nil, xi.slot.RANGED)
        xi.roguelite.stockShop(player, run, {})
        assert(#lists[2].getEntries(run) == 3, 'no arrows for the archer')

        player:changeJob(xi.job.BST)
        player:setLevel(30)
        xi.roguelite.stockShop(player, run, {})
        for _, entry in ipairs(lists[1].getEntries(run)) do
            assert(entry.slot ~= xi.slot.AMMO, string.format('%s is with the gear', entry.name))
        end

        local supplies = lists[2].getEntries(run)
        assert(#supplies == 3, string.format('%d supplies', #supplies))
        local jug = nil
        for _, entry in ipairs(supplies) do
            local text, price = lists[2].describe(run, entry, player)
            assert(text ~= '' and price > 0, entry.name)
            if xi.roguelite.getJug(entry.item) then
                jug = entry
            end
        end

        assert(jug, 'no jug for the beastmaster')
        player:setGil(5000)
        assert(lists[2].onPick(player, run, jug), 'not bought')
        assert(run.found[1] == jug and player:getGil() == 5000 - prices.weapon, 'not found, or a wrong price')
        assert(#lists[2].getEntries(run) == 2, 'still for sale')
    end)

    it('lets a thief mug for the purse', function()
        assert(xi.roguelite.start(player, companions))
        wait(12)
        local target
        for _, mob in pairs((player:getInstance() or player:getZone()):getMobs()) do
            if mob:isAlive() and mob:getLocalVar('RogueliteRun') == player:getID() then
                target = mob
            end
        end

        player:changeJob(xi.job.THF)
        player:setLevel(35)
        stub('math.randomInt', 1)
        local function ignore()
            return
        end

        local action  = { setAnimation = ignore }
        local ability = { setMsg = ignore }
        assert(xi.job_utils.thief.useMug(player, target, ability, action) == prices.mug, 'nothing taken')
        assert(player:getGil() == prices.mug, 'not in the bag')
        assert(xi.job_utils.thief.useMug(player, target, ability, action) == 0, 'taken twice')
    end)
end)
