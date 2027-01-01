-----------------------------------
-- Boons that need more than a modifier, and the gear from before a run, see docs/roguelite_runs.md
-----------------------------------

local ffi = require('ffi')

describe('Roguelite boons', function()
    ---@type CClientEntityPair
    local player
    local companions = {}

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

    -- Those of the run that don't fall at once
    local function getEnemies()
        local enemies = {}
        local place   = player:getInstance() or player:getZone()
        for _, mob in pairs(place:getMobs()) do
            if mob:isAlive() and mob:getLocalVar('RogueliteRun') == player:getID() then
                mob:setMaxHP(50000)
                mob:setHP(50000)
                table.insert(enemies, mob)
            end
        end

        return enemies
    end

    -- The first room with the player as this job
    local function start(job, level)
        player:changeJob(job)
        local success, reason = xi.roguelite.start(player, companions)
        assert(success, reason)
        wait(12)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(level)
            member:setHP(member:getMaxHP())
        end

        wait(2)
    end

    local function getUpgrade(id)
        for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
            if upgrade.id == id then
                return upgrade
            end
        end
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 1 })
        stub('xi.roguelite.openMenu')
        stub('xi.roguelite.openStartMenu')
        for _, companion in ipairs(player:getCompanions()) do
            player:deleteCompanion(companion.id)
        end

        xi.companion.create(player, 'Boona', xi.race.HUME_M, xi.job.WAR, 1)
        xi.companion.create(player, 'Boonb', xi.race.HUME_M, xi.job.MNK, 1)
        companions = player:getCompanions()
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
    end)

    it('tells what the party would have with one more copy', function()
        local run = { copies = {} }
        assert(xi.roguelite.describeUpgrade(run, getUpgrade('vigor')) == 'Max HP +5%')
        for id, texts in pairs(
            {
                second_wind   = { 'In each zone, the first member to fall gets up at once with half HP', 'In each zone, the first 2 members to fall get up at once with half HP' },
                endless_chain = { 'Every skillchain gives everyone 300 TP', 'Every skillchain gives everyone 400 TP' },
                mana_echo     = { 'A magic burst gives back 50% of its MP, and its recast is 25% shorter', 'A magic burst gives back 100% of its MP, and its recast is 50% shorter' },
                close_ranks   = { 'Damage taken -3% for each enemy that fights you, up to 15%', 'Damage taken -4% for each enemy that fights you, up to 20%' },
                bloodlust     = { 'Attack and Magic Attack +3% for each enemy defeated in this zone, up to 15%', 'Attack and Magic Attack +4% for each enemy defeated in this zone, up to 20%' },
                volley        = { 'Ranged attacks have a 20% chance to fire twice', 'Ranged attacks have a 30% chance to fire twice' },
                economizer  = { 'Spells cost no MP in the first 30 seconds of each fight', 'Spells cost no MP in the first 40 seconds of each fight' },
            })
        do
            for copies, text in ipairs(texts) do
                run.copies[id] = copies - 1
                local told     = xi.roguelite.describeUpgrade(run, getUpgrade(id))
                assert(told == text, told)
            end
        end
    end)

    it('offers Volley only to a party with someone who shoots', function()
        start(xi.job.WAR, 10)
        local run = getRun()
        run.upgrades.chest_options = 2
        stub('math.randomInt', function(low, high)
            return low -- Always legendary
        end)

        -- All others are at their limit
        for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
            if upgrade.rarity == xi.roguelite.rarity.LEGENDARY and upgrade.id ~= 'volley' then
                run.copies[upgrade.id] = upgrade.most or 0
            end
        end

        local function isOffered()
            for _, upgrade in ipairs(xi.roguelite.rollChest(player, run, { rare = 0, legendary = 100 })) do
                if upgrade.id == 'volley' then
                    return true
                end
            end

            return false
        end

        assert(not isOffered(), 'nobody shoots')
        player:changeJob(xi.job.RNG)
        assert(isOffered(), 'not for a ranger')
    end)

    it('takes Haggler off every price, down to half', function()
        start(xi.job.WAR, 10)
        local run   = getRun()
        local ring  = { item = xi.item.SAN_DORIAN_RING, augments = {}, name = 'Ring' }
        local lists = xi.roguelite.shopLists
        run.shop    = { visit = run.visit, stock = {} }
        for copies, percent in pairs({ [0] = 100, [1] = 90, [3] = 70, [5] = 50, [7] = 50 }) do
            run.copies.haggler = copies
            local potion       = lists.seller[2].getEntries(run)[1]
            assert(potion.price == xi.roguelite.gil.potion * percent / 100, string.format('%d gil for a Potion', potion.price))
            assert(xi.roguelite.getRerollPrice(run, { rerolls = 1 }) == 500 * percent / 100, 'the smith takes another price')
            local _, price = lists.seller[1].describe(run, ring, player)
            assert(price == xi.roguelite.gil.accessory * percent / 100, string.format('%d gil for a ring', price))
            local _, worth = lists.seller[3].describe(run, ring, player)
            assert(worth == xi.roguelite.gil.accessory / 10, 'sells for another price')
        end

        -- What is shown is what is paid
        player:setGil(1000)
        run.shop.stock = { ring }
        assert(xi.roguelite.buyGear(player, run, ring) and player:getGil() == 850, string.format('%d gil left', player:getGil()))
    end)

    it('gets the first member of each room up with Second Wind', function()
        start(xi.job.WAR, 10)
        local run              = getRun()
        run.copies.second_wind = 1
        player:setHP(0)
        wait(1)
        assert(player:getHP() == math.ceil(player:getMaxHP() / 2), string.format('%d of %d HP', player:getHP(), player:getMaxHP()))
        assert(not player:hasStatusEffect(xi.effect.WEAKNESS), 'is weak')
        wait(4)
        assert(player:isAlive() and getRun() == run and run.secondWinds == 1, 'still down')

        -- Only one in each room
        local companion
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            companion = member:isCompanion() and member or companion
        end

        companion:setHP(0)
        wait(3)
        assert(companion:getHP() <= 0, 'a second one got up')

        run.copies.second_wind = 2
        wait(4)
        assert(companion:isAlive(), 'the second copy does nothing')
    end)

    it('gives everyone TP for a skillchain with Endless Chain', function()
        start(xi.job.WAR, 10)
        getRun().copies.endless_chain = 2
        local mob = getEnemies()[1]
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setTP(0)
        end

        mob:triggerListener('SKILLCHAIN_TAKE', player, mob, 10)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            assert(member:getTP() == 400, string.format('%d TP', member:getTP()))
        end
    end)

    for _, isPrivate in ipairs({ true, false }) do
        it(string.format('gives MP and recast back for a magic burst with Mana Echo in %s zone', isPrivate and 'a private' or 'an open'), function()
            start(xi.job.BLM, 30)

            -- To the first small area of this kind, in place of a random one
            local plan = getRun().plans[1]
            for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
                if (area.instance ~= nil) == isPrivate then
                    plan.area = area
                    break
                end
            end

            xi.roguelite.planSmallRoom(plan)
            getRun().state = xi.roguelite.state.TRAVEL
            player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
            wait(20)
            assert((player:getInstance() ~= nil) == isPrivate, 'the wrong kind of zone')

            player:addSpell(xi.magic.spell.STONE_II)
            local mob = getEnemies()[1]
            mob:setMobMod(xi.mobMod.NO_MOVE, 1)
            mob:setAutoAttackEnabled(false)
            mob:clearPath()
            mob:setPos(player:getXPos() + 3, player:getYPos(), player:getZPos())
            player:lookAt(mob:getPos())

            local function cast(copies, isBurst)
                getRun().copies.mana_echo = copies
                player:resetRecasts()
                player:setMP(player:getMaxMP() - 50)
                local before = player:getMP()
                if isBurst then
                    mob:addStatusEffect(xi.effect.SKILLCHAIN, { power = xi.skillchainType.SCISSION, tier = 1, duration = 60, subPower = 1, origin = player })
                end

                player.actions:useSpell(mob, xi.magic.spell.STONE_II)
                local recast = 0
                for _ = 1, 60 do
                    xi.test.world:skipTime(0.1)
                    xi.test.world:tick()
                    recast = math.max(recast, player:getRecastLeft(xi.recast.MAGIC, xi.magic.spell.STONE_II))
                end

                mob:delStatusEffect(xi.effect.SKILLCHAIN)

                return before - player:getMP(), recast
            end

            local cost, recast = cast(1, false)
            assert(cost > 0 and recast > 0, string.format('%d MP, %d seconds', cost, recast))
            local costOne, recastOne = cast(1, true)
            assert(costOne == cost - math.floor(cost / 2), string.format('%d of %d MP', costOne, cost))
            assert(recastOne < recast, string.format('%d of %d seconds', recastOne, recast))
            local costTwo, recastTwo = cast(2, true)
            assert(costTwo == 0 and recastTwo <= recastOne, string.format('%d MP, %d seconds', costTwo, recastTwo))
        end)
    end

    it('counts enemies for Close Ranks and Bloodlust, and the time for Economizer', function()
        start(xi.job.WAR, 10)
        local run = getRun()
        local att = player:getMod(xi.mod.ATTP)
        local dmg = player:getMod(xi.mod.DMG)
        run.copies.close_ranks = 1
        run.copies.bloodlust   = 1
        run.copies.economizer  = 1

        local enemies = getEnemies()
        wait(1)
        assert(player:getMod(xi.mod.DMG) == dmg and player:getMod(xi.mod.NO_SPELL_MP_DEPLETION) == 0, 'without a fight')

        for i = 1, 2 do
            enemies[i]:updateEnmity(player)
        end

        wait(2)
        local fighting = 0
        for _, mob in ipairs(enemies) do
            fighting = fighting + (mob:isEngaged() and 1 or 0)
        end

        assert(fighting >= 2, 'no fight')
        assert(player:getMod(xi.mod.DMG) == dmg - 300 * math.min(fighting, 5), string.format('%d for %d enemies', player:getMod(xi.mod.DMG), fighting))
        assert(player:getMod(xi.mod.NO_SPELL_MP_DEPLETION) == 100, 'spells cost MP')

        run.fightStarted = run.fightStarted - 31
        wait(1)
        assert(player:getMod(xi.mod.NO_SPELL_MP_DEPLETION) == 0, 'free for too long')

        enemies[1]:setHP(0)
        wait(1)
        assert(player:getMod(xi.mod.ATTP) == att + 3, string.format('%d%% attack', player:getMod(xi.mod.ATTP) - att))
        run.roomKills = 20
        wait(1)
        assert(player:getMod(xi.mod.ATTP) == att + 15, 'more than the most')

        -- The next room starts over
        run.state = xi.roguelite.state.CLEARED
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        assert(player:getMod(xi.mod.ATTP) == att, string.format('%d%% attack in the next room', player:getMod(xi.mod.ATTP) - att))
    end)

    it('fires twice with Volley', function()
        start(xi.job.RNG, 10)
        local run = getRun()
        local mob = getEnemies()[1]
        mob:setMobMod(xi.mobMod.NO_MOVE, 1)
        mob:setAutoAttackEnabled(false)
        mob:clearPath()
        mob:setPos(player:getXPos() + 3, player:getYPos(), player:getZPos())
        player:lookAt(mob:getPos())
        player:addMod(xi.mod.RACC, 1000)

        local function shoot(copies)
            run.copies.volley = copies
            wait(1)
            local most = 0
            for _ = 1, 4 do -- A shot can miss, and other enemies can interrupt it
                player:setTP(0)
                player:setHP(player:getMaxHP())
                mob:setHP(50000)
                player.actions:rangedAttack(mob)
                wait(6)
                most = math.max(most, player:getTP())
            end

            return most
        end

        local once = shoot(nil)
        assert(once > 0, 'did not shoot')
        local twice = shoot(9) -- Always
        assert(twice > once * 1.5, string.format('%d TP instead of %d', twice, once))
    end)

    it('keeps gear from before the run off', function()
        player:changeJob(xi.job.WAR)
        player:setLevel(10)
        player:addItem({ id = xi.item.SAN_DORIAN_RING, silent = true })
        player:addItem({ id = xi.item.BRONZE_CAP, silent = true })
        start(xi.job.WAR, 10)
        local function putOn(itemId, slot, isSet)
            local item = player:findItems(itemId, xi.inv.INVENTORY)[1]
            player.packets:send(0x050, ffi.new('uint8_t[8]', { 0, 0, 0, 0, item:getSlotID(), slot, xi.inv.INVENTORY, 0 }), 8)
            xi.test.world:tick()

            return player:getEquipID(slot) == itemId
        end

        player:unequipItem(xi.slot.MAIN)
        assert(putOn(xi.item.BRONZE_AXE, xi.slot.MAIN), 'the starting gear stays off')
        assert(not putOn(xi.item.BRONZE_CAP, xi.slot.HEAD), 'put on older gear')
        player.actions:equipSet({ { index = player:findItems(xi.item.BRONZE_CAP, xi.inv.INVENTORY)[1]:getSlotID(), kind = xi.slot.HEAD } })
        xi.test.world:tick()
        assert(player:getEquipID(xi.slot.HEAD) == 0, 'put on older gear with a set')

        -- The same piece, found in the run
        xi.roguelite.findGear(player, getRun(), { item = xi.item.SAN_DORIAN_RING, slot = xi.slot.RING1, name = 'Ring', rated = {}, augments = {}, text = 'a ring' })
        assert(putOn(xi.item.SAN_DORIAN_RING, xi.slot.RING1), 'the found one stays off')

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        assert(player:getItemCount(xi.item.BRONZE_CAP) == 0, 'the older gear is still there')
    end)
end)
