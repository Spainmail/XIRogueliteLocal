-----------------------------------
-- Companions in the party: calling, stats, fighting and experience
-----------------------------------

local ffi          = require('ffi')
local packetReader = require('scripts.tests.helpers.packet_reader')
local zoning       = require('scripts.tests.helpers.zoning')

ffi.cdef [[
    #pragma pack(push, 1)
    typedef struct {
        uint8_t  header[4];
        uint32_t SendFlg;
    } GP_CLI_COMMAND_TRACKING_LIST;
    #pragma pack(pop)
]]

describe('Companion party', function()
    ---@type CClientEntityPair
    local player
    local mob

    -- Leaves no enmity or claim behind for the next test
    local keepAlive = xi.test.helpers.useUnkillableMob(function(target)
        for _, companion in ipairs(player:getCompanions()) do
            player:dismissCompanion(companion.id)
        end

        DespawnMob(target:getID())
        xi.test.world:skipTime(5)
    end)

    local jobs =
    {
        'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG',
        'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN',
    }

    local function expectEqual(expected, actual, what)
        assert(actual == expected, string.format('%s: expected %s, got %s', what or 'value', tostring(expected), tostring(actual)))
    end

    local function make(name, job, level)
        player:unlockJob(job)
        local success, reason = xi.companion.create(player, name, xi.race.HUME_M, job, 0)
        assert(success, reason)

        local companion = assert(xi.companion.find(player, name))
        expectEqual(xi.companion.result.OK, player:setCompanionLevel(companion.id, level))
        return companion
    end

    -- They have to be there for it
    local function equip(companion, slot, itemId)
        player:addItem(itemId)
        expectEqual(xi.companion.result.OK, player:equipCompanion(companion.id, slot, itemId))
    end

    local function members()
        local list = {}
        for _, member in ipairs(player:getParty()) do
            if member:isCompanion() then
                table.insert(list, member)
            end
        end

        return list
    end

    local function call(companion)
        local success, reason = xi.companion.call(player, companion)
        assert(success, reason)
        xi.test.world:skipTime(1)

        for _, member in ipairs(members()) do
            if member:getID() == companion.id then
                return member
            end
        end

        error('the companion did not join the party')
    end

    -- Runs the world for some seconds, or until the condition holds
    local function pass(seconds, condition)
        local finish = xi.test.world:getSteadyTime() + seconds
        while xi.test.world:getSteadyTime() < finish do
            if condition and condition() then
                return true
            end

            xi.test.world:skipTime(1)
        end

        return condition ~= nil and condition()
    end

    local function dismiss(companion)
        assert(player:dismissCompanion(companion.id), 'did not leave')
        pass(3)
    end

    -- Companions come after the player
    local function enterZone(zoneId)
        local count = #members()
        player:gotoZone(zoneId)
        assert(pass(30, function()
            if #members() < count then
                return false
            end

            for _, member in ipairs(members()) do
                if member:getZoneID() ~= zoneId or member:checkDistance(player) > 15 then
                    return false
                end
            end

            return true
        end), string.format('did not follow to zone %d', zoneId))
    end

    local function fight(seconds)
        mob:updateClaim(player)
        mob:updateEnmity(player)

        -- The mob can need a moment after respawning
        for _ = 1, 5 do
            if not player:isEngaged() then
                player.actions:engage(mob)
                xi.test.world:skipTime(1)
                xi.test.world:tick()
            end
        end

        assert(player:isEngaged(), 'precondition: the player is fighting')

        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick()
        end
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75 })
        mob    = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
    end)

    it('shows nobody as a new adventurer', function()
        call(make('Aldo', xi.job.WHM, 75))
        pass(3)
        expectEqual(false, player:getNewPlayer(), 'the player')
        expectEqual(false, members()[1]:getNewPlayer(), 'the companion')
    end)

    it('goes into the fight with the player, before the first swing', function()
        local member = call(make('Aldo', xi.job.WAR, 75))
        pass(3)
        player.actions:engage(mob)
        assert(player:isEngaged(), 'precondition: the player is fighting')

        assert(pass(1, function()
            return member:isEngaged()
        end), 'waits')
    end)

    it('lets the player draw the weapon at once, also right after another fight', function()
        for _ = 1, 2 do
            player.packets:clear()
            player.actions:engage(mob)
            assert(player:isEngaged(), 'has to wait')

            local received = {}
            for _, packet in ipairs(player.packets:getIncoming()) do
                received[packet.type] = true
            end

            assert(received[0x058] and received[0x037], 'the game is not told before the next tick')
            player:disengage()
            pass(1)
            assert(not player:isEngaged(), 'precondition: the fight is over')
        end
    end)

    it('tells the game the state of each member once, and answers an attack first', function()
        call(make('Aldo', xi.job.WAR, 10))
        call(make('Mira', xi.job.WHM, 10))
        pass(3)
        player.packets:clear()
        call(make('Nola', xi.job.THF, 10))
        call(make('Rilo', xi.job.MNK, 10))
        player:setLevel(74)
        player:setLevel(75)
        pass(1)

        player.actions:engage(mob)

        local packets = player.packets:getIncoming()
        local seen    = {}
        for _, packet in ipairs(packets) do
            if packet.type == 0x0C8 or packet.type == 0x062 then
                seen[packet.type] = (seen[packet.type] or 0) + 1
            elseif packet.type == 0x0DD then
                local id = packetReader.readU32(packet.data, 0x04)
                assert(not seen[id], 'the same member twice')
                seen[id] = 1
            end
        end

        assert(seen[0x0C8] == 1 and seen[0x062] == 1, string.format('%s times the party, %s times the skills', seen[0x0C8], seen[0x062]))
        assert(packets[1].type == 0x058 and packets[2].type == 0x037, 'the answer to the attack waits')
    end)

    it('joins with its own name, jobs and level', function()
        local companion = make('Mira', xi.job.WHM, 40)
        player:setCompanionJobs(companion.id, xi.job.WHM, xi.job.BLM)

        local member = call(companion)
        expectEqual('Mira', member:getName())
        expectEqual(xi.job.WHM, member:getMainJob())
        expectEqual(xi.job.BLM, member:getSubJob())
        expectEqual(40, member:getMainLvl())
        expectEqual(1, member:getSubLvl())
        assert(member:getMP() > 0, 'a white mage has no MP')
    end)

    it('has the stats of a player like them', function()
        local companion = make('Mira', xi.job.WAR, 75)
        local member    = call(companion)
        local twin      = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75, race = xi.race.HUME_M })
        twin:capAllSkills()

        for _, name in ipairs({ 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR' }) do
            expectEqual(twin:getStat(xi.mod[name]), member:getStat(xi.mod[name]), name)
        end

        expectEqual(twin:getMaxHP(), member:getMaxHP(), 'HP')
        expectEqual(twin:getSkillLevel(xi.skill.GREAT_AXE), member:getSkillLevel(xi.skill.GREAT_AXE), 'skill')
    end)

    it('wears its gear', function()
        local companion = make('Mira', xi.job.WAR, 10)
        local member    = call(companion)
        local defense   = member:getStat(xi.mod.DEF)

        equip(companion, xi.slot.MAIN, xi.item.BRONZE_AXE)
        equip(companion, xi.slot.SUB, xi.item.LAUAN_SHIELD)
        equip(companion, xi.slot.BODY, xi.item.BRONZE_HARNESS)

        assert(member:getStat(xi.mod.DEF) > defense, 'armor gives no defense')
        expectEqual(xi.skill.AXE, member:getWeaponSkillType(xi.slot.MAIN))
        expectEqual(8, member:getWeaponDmg())
        assert(member:getShieldSize() > 0, 'the shield is not worn')
    end)

    it('can not be called twice, and leaves when dismissed', function()
        local companion = make('Mira', xi.job.WAR, 10)
        call(companion)
        assert(not xi.companion.call(player, companion), 'called twice')
        expectEqual(1, #members())

        assert(player:dismissCompanion(companion.id), 'was not dismissed')
        xi.test.world:skipTime(5)
        expectEqual(0, #members())
        assert(not player:dismissCompanion(companion.id), 'dismissed twice')
    end)

    it('fills the party up to six', function()
        local names = { 'Mira', 'Tolo', 'Bren', 'Sella', 'Garo', 'Nim' }
        for index = 1, 5 do
            call(make(names[index], xi.job.WAR, 10))
        end

        expectEqual(5, #members())
        assert(not xi.companion.call(player, make(names[6], xi.job.WAR, 10)), 'a seventh member joined')
    end)

    it('follows the player to the next zone as it was', function()
        local first  = make('Mira', xi.job.WHM, 40)
        local second = make('Tolo', xi.job.WAR, 40)
        call(second)
        local member = call(first)
        equip(first, xi.slot.MAIN, xi.item.BRONZE_MACE)
        member:setHP(100)
        member:setMP(50)
        member:setTP(700)
        player:setTP(900)
        member:addStatusEffect(xi.effect.PROTECT, { power = 10, duration = 600, origin = member })
        member:addStatusEffect(xi.effect.POISON, { power = 1, duration = 600, tick = 3, origin = member })
        member:addRecast(xi.recast.ABILITY, xi.recastID.MEDITATE, 600)

        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(2, #members(), 'companions in the new zone')

        local arrived = members()[2]
        if arrived:getName() ~= 'Mira' then
            arrived = members()[1]
        end

        expectEqual('Mira', arrived:getName())
        assert(arrived:getHP() <= 120 and arrived:getHP() > 70, string.format('HP is %d', arrived:getHP()))
        assert(arrived:getMP() >= 50 and arrived:getMP() < 80, string.format('MP is %d', arrived:getMP()))
        expectEqual(700, arrived:getTP(), 'TP')
        expectEqual(900, player:getTP(), 'TP of the player')
        expectEqual(xi.item.BRONZE_MACE, arrived:getEquipID(xi.slot.MAIN), 'weapon')
        assert(arrived:hasStatusEffect(xi.effect.PROTECT), 'Protect was lost')
        assert(arrived:hasStatusEffect(xi.effect.POISON), 'zoning cured poison')
        assert(arrived:hasRecast(xi.recast.ABILITY, xi.recastID.MEDITATE), 'a recast was reset')

        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(2, #members(), 'companions after a second zone change')
    end)

    it('goes everywhere as a full party, also into towns', function()
        for index, job in ipairs({ xi.job.WAR, xi.job.MNK, xi.job.WHM, xi.job.BLM, xi.job.THF }) do
            call(make(({ 'Mira', 'Tolo', 'Bren', 'Sella', 'Garo' })[index], job, 10))
        end

        for _, zoneId in ipairs({ xi.zone.METALWORKS, xi.zone.NASHMAU, xi.zone.EASTERN_ADOULIN, xi.zone.WEST_RONFAURE }) do
            enterZone(zoneId)
            expectEqual(5, #members(), 'companions')
        end

        expectEqual(player:getID(), player:getPartyLeader():getID(), 'leader')
    end)

    it('does not follow once it is dismissed', function()
        local companion = make('Mira', xi.job.WAR, 10)
        call(companion)
        dismiss(companion)
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(0, #members(), 'companions')
        expectEqual(0, assert(xi.companion.find(player, 'Mira')).position)
    end)

    it('comes back rested when it is called again', function()
        local companion = make('Mira', xi.job.WAR, 10)
        local member    = call(companion)
        member:setHP(0)
        xi.test.world:skipTime(3)
        assert(member:isDead(), 'precondition: is knocked out')
        dismiss(companion)

        member = call(companion)
        assert(member:isAlive(), 'is still down')
        expectEqual(member:getMaxHP(), member:getHP(), 'HP')
    end)

    it('leaves when it is no longer in the party, until the next zone', function()
        call(make('Mira', xi.job.WAR, 10))
        player.actions:leaveParty()
        pass(10)
        expectEqual(0, #members(), 'companions')

        player:gotoZone(xi.zone.EAST_RONFAURE)
        pass(5)
        expectEqual(1, #members(), 'companions in the next zone')
    end)

    it('is beside the player after a warp inside the zone', function()
        local member = call(make('Mira', xi.job.WAR, 30))
        fight(3)
        player:setPos(-100, -60, 270, 0)
        pass(3)
        assert(member:checkDistance(player) < 10, string.format('is %d yalms away', member:checkDistance(player)))
    end)

    it('shares its Wide Scan with the player', function()
        local member = call(make('Mira', xi.job.RNG, 30))

        local function scan()
            -- The server only takes one a second
            pass(2)
            local packet   = ffi.new('GP_CLI_COMMAND_TRACKING_LIST')
            packet.SendFlg = 1
            player.packets:clear()
            player.packets:send(0x0F4, packet, assert(ffi.sizeof(packet)))

            local found = 0
            for _, received in ipairs(player.packets:getIncoming()) do
                if received.type == 0x0F4 then
                    found = found + 1
                end
            end

            return found
        end

        -- Off the enemy it stands on, which would be in range even then
        player:setPos(mob:getXPos() + 5, mob:getYPos(), mob:getZPos())
        player:setRunBonuses({})
        member:setRunBonuses({})
        expectEqual(0, scan(), 'enemies without Wide Scan')

        member:setRunBonuses({ wideScan = 150 })
        assert(scan() > 0, 'found nothing')

        player:dismissCompanion(member:getID())
        pass(3)
        expectEqual(0, scan(), 'enemies without the companion')
    end)

    it('runs as fast as the player', function()
        -- Always over the same ground
        local start = { x = -278, y = -50, z = 283 }
        player:setPos(start.x, start.y, start.z, 0)

        local member = call(make('Mira', xi.job.WAR, 30))
        local last   = member:getPos()
        local ran    = 0
        local slow   = {}
        for step = 1, 40 do
            -- A client moves 5 yalms per second, and the server runs every 0.4 seconds
            player:setPos(start.x + step * 2, start.y, start.z, 0)
            xi.test.world:tick()

            local pos   = member:getPos()
            local moved = math.sqrt((pos.x - last.x) ^ 2 + (pos.z - last.z) ^ 2)
            if moved < 1.5 then
                table.insert(slow, string.format('%d (%.1f %.1f %.1f, animation %d)', step, pos.x, pos.y, pos.z, member:getAnimation()))
            end

            ran  = ran + moved
            last = pos
        end

        -- It may have to run around things that the player was put through
        assert(ran > 68, string.format('ran %.1f of 80 yalms, slow in steps %s', ran, table.concat(slow, ', ')))
    end)

    it('is in the party list again once the client has settled in', function()
        call(make('Mira', xi.job.WAR, 30))
        player.network:drain()
        zoning.zoneOut(player, xi.zone.EAST_RONFAURE)
        player.network:zoneIn()

        -- It arrives before the client has settled in
        for _ = 1, 4 do
            xi.test.world:tick()
        end

        player.network:drain()
        expectEqual(1, #members(), 'companions')
        player.network:clearReceived()

        for _ = 1, 4 do
            xi.test.world:skipTime(1)
            player.network:drain()
        end

        local lists = 0
        for _, packet in ipairs(player.network:received()) do
            if packet.type == 0x0DD and packet.accepted then
                lists = lists + 1
            end
        end

        assert(lists >= 2, string.format('%d members listed', lists))
    end)

    it('is never listed in the last zone', function()
        local memberId = call(make('Mira', xi.job.WAR, 30)):getID()
        player.network:drain()
        for _, zoneId in ipairs({ xi.zone.RULUDE_GARDENS, xi.zone.LA_THEINE_PLATEAU }) do
            zoning.zoneOut(player, zoneId)
            player.network:clearReceived()
            player.network:zoneIn()
            for _ = 1, 10 do
                xi.test.world:tick()
                player.network:drain()
            end

            local lists = 0
            for _, packet in ipairs(player.network:received()) do
                if packet.type == 0x0DD and packet.entityId == memberId then
                    lists = lists + 1
                    expectEqual(0, packet.zoneId, 'listed zone')
                end
            end

            assert(lists >= 2, string.format('listed %d times', lists))
        end
    end)

    it('rests as soon as the player does, and both keep their TP', function()
        local member = call(make('Mira', xi.job.WAR, 30))
        member:setHP(10)
        player:setHP(10)
        member:setTP(1000)
        player:setTP(1000)
        player:addStatusEffect(xi.effect.HEALING, { duration = 0, tick = 10, origin = player })
        xi.test.world:tick()
        xi.test.world:tick()
        expectEqual(xi.animation.HEALING, member:getAnimation(), 'animation')

        assert(pass(40, function()
            return member:getHP() > 10 and player:getHP() > 10
        end), 'did not recover')

        expectEqual(1000, member:getTP(), 'TP')
        expectEqual(1000, player:getTP(), 'TP of the player')
    end)

    it('takes on a gained level at once', function()
        local member = call(make('Mira', xi.job.WAR, 14))
        local skill  = member:getSkillLevel(xi.skill.GREAT_AXE)
        member:addExp(5000)
        xi.test.world:skipTime(2)
        assert(member:getMainLvl() >= 15, 'is still at the old level')
        assert(member:getSkillLevel(xi.skill.GREAT_AXE) > skill, 'its skills stayed behind')

        fight(5)
        assert(member:hasStatusEffect(xi.effect.BERSERK), 'did not learn Berserk')
    end)

    it('fights with weapon skills', function()
        local companion = make('Mira', xi.job.WAR, 30)
        local member       = call(companion)
        equip(companion, xi.slot.MAIN, xi.item.BRONZE_AXE)
        local weaponSkills = 0
        member:addListener('WEAPONSKILL_USE', 'TEST_WS', function()
            weaponSkills = weaponSkills + 1
        end)

        fight(5)
        expectEqual(mob:getID(), member:getTarget() and member:getTarget():getID())
        assert(member:hasStatusEffect(xi.effect.BERSERK), 'did not use Berserk')

        member:setTP(3000)
        fight(10)
        assert(weaponSkills > 0, 'did not use a weapon skill')
    end)

    it('only uses abilities of its level', function()
        local companion = make('Mira', xi.job.WAR, 10)
        local member = call(companion)
        fight(10)
        assert(not member:hasStatusEffect(xi.effect.BERSERK), 'used Berserk below level 15')
    end)

    it('shoots with a bow and one arrow that never runs out', function()
        local companion = make('Mira', xi.job.RNG, 10)
        local member    = call(companion)
        equip(companion, xi.slot.RANGED, xi.item.SHORTBOW)
        equip(companion, xi.slot.AMMO, xi.item.WOODEN_ARROW)

        local shots = 0
        member:addListener('RANGE_STATE_EXIT', 'TEST_RANGED', function()
            shots = shots + 1
        end)

        -- It would not move back from an enemy that is after it
        local farthest = 0
        for _ = 1, 8 do
            mob:addEnmity(player, 5000, 5000)
            fight(5)
            farthest = math.max(farthest, member:checkDistance(mob))
        end

        assert(shots > 1, string.format('shot %d times', shots))
        expectEqual(xi.item.WOODEN_ARROW, member:getEquipID(xi.slot.AMMO), 'ammo')
        assert(farthest > 5, 'did not keep its distance')
    end)

    it('keeps a shooter in place while the enemy is after it', function()
        local companion = make('Mira', xi.job.RNG, 30)
        local member    = call(companion)
        equip(companion, xi.slot.RANGED, xi.item.LONGBOW)
        equip(companion, xi.slot.AMMO, xi.item.WOODEN_ARROW)
        fight(3)

        mob:addEnmity(member, 20000, 20000)
        assert(pass(20, function()
            return mob:getTarget() ~= nil and mob:getTarget():getID() == member:getID() and member:checkDistance(mob) < 4
        end), 'precondition: the enemy did not come')

        local shots = 0
        member:addListener('RANGE_STATE_EXIT', 'TEST_RANGED', function()
            shots = shots + 1
        end)

        local x = member:getXPos()
        local z = member:getZPos()
        for _ = 1, 20 do
            mob:addEnmity(member, 20000, 20000)
            pass(1)
            local moved = math.max(math.abs(member:getXPos() - x), math.abs(member:getZPos() - z))
            assert(moved < 0.5, string.format('moved %.1f', moved))
        end

        assert(shots > 0, 'stopped shooting')

        mob:resetEnmity(member)
        mob:addEnmity(player, 20000, 20000)
        assert(pass(20, function()
            return member:checkDistance(mob) > 5
        end), string.format('did not move back, at %.1f', member:checkDistance(mob)))
    end)

    local rangedWeapons =
    {
        { name = 'shortbow', weapon = xi.item.SHORTBOW,       ammo = xi.item.WOODEN_ARROW  },
        { name = 'longbow',  weapon = xi.item.LONGBOW,        ammo = xi.item.WOODEN_ARROW  },
        { name = 'crossbow', weapon = xi.item.LIGHT_CROSSBOW, ammo = xi.item.CROSSBOW_BOLT },
        { name = 'gun',      weapon = xi.item.TANEGASHIMA,    ammo = xi.item.BULLET        },
    }

    for _, ranged in ipairs(rangedWeapons) do
        it(string.format('shoots from the sweet spot of a %s', ranged.name), function()
            local companion = make('Mira', xi.job.RNG, 30)
            local member    = call(companion)
            equip(companion, xi.slot.RANGED, ranged.weapon)
            equip(companion, xi.slot.AMMO, ranged.ammo)

            local shots     = 0
            local penalties = 0
            member:addListener('RANGE_STATE_EXIT', 'TEST_RANGED', function()
                shots = shots + 1
                if xi.combat.ranged.attackDistancePenalty(member, mob) > 0 then
                    penalties = penalties + 1
                end
            end)

            -- The player keeps the enemy, or it would follow the companion around
            for _ = 1, 12 do
                mob:addEnmity(player, 5000, 5000)
                fight(5)
            end

            assert(shots > 3, string.format('shot %d times', shots))
            assert(penalties <= shots / 4, string.format('%d of %d shots from a bad distance, now at %.1f', penalties, shots, member:checkDistance(mob)))
        end)
    end

    it('uses up ammunition when the settings say so', function()
        xi.test.world:setSetting('map.CONSUME_AMMO', true)
        local companion = make('Mira', xi.job.RNG, 10)
        local member    = call(companion)
        equip(companion, xi.slot.RANGED, xi.item.SHORTBOW)
        equip(companion, xi.slot.AMMO, xi.item.WOODEN_ARROW)
        member:removeAmmo(1)
        expectEqual(0, member:getEquipID(xi.slot.AMMO), 'ammo')
    end)

    it('heals the party', function()
        local companion = make('Mira', xi.job.WHM, 30)
        local member = call(companion)
        player:setHP(math.floor(player:getMaxHP() / 5))
        local hurt = player:getHP()
        fight(12)
        assert(player:getHP() > hurt, 'the player was not healed')
        assert(member:getMP() < member:getMaxMP(), 'no MP was spent')
    end)

    for _, jobName in ipairs(jobs) do
        for _, level in ipairs({ 1, 75 }) do
            it(string.format('fights as %s at level %d', jobName, level), function()
                call(make('Mira', xi.job[jobName], level))
                fight(20)
                expectEqual(1, #members(), 'companions left')
            end)
        end
    end

    it('shares the experience, and leaves gil to the player', function()
        local member = call(make('Mira', xi.job.WAR, 75))
        local gil    = player:getGil()
        xi.test.world:setSetting('map.ALL_MOBS_GIL_BONUS', 10)

        local companion = assert(xi.companion.find(player, 'Mira'))
        mob:setUnkillable(false)
        mob:setMobLevel(75)
        player:claimAndKillMob(mob)

        assert(assert(xi.companion.find(player, 'Mira')).exp > companion.exp, 'no experience was gained')
        assert(player:getGil() > gil, 'the player got no gil')
        expectEqual(0, member:getGil(), 'gil of the companion')
    end)

    it('goes into a battlefield and out again', function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.MONARCH_LINN, job = xi.job.WAR, level = 60 })
        player:addMission(xi.mission.log_id.COP, xi.mission.id.cop.ANCIENT_VOWS)
        player:setCharVar('Mission[6][248]Status', 2)
        local member = call(make('Mira', xi.job.WAR, 60))

        player.bcnm:enter('SD_Entrance', xi.battlefield.id.ANCIENT_VOWS)
        local battlefield = assert(player:getBattlefield(), 'precondition: the player entered')
        assert(pass(10, function()
            return member:getBattlefield() ~= nil
        end), 'did not enter')

        expectEqual(2, #battlefield:getPlayers(), 'participants')
        assert(member:checkDistance(player) < 10, 'is not in the arena')
        expectEqual(player:getMainLvl(), member:getMainLvl(), 'level cap')

        player:leaveBattlefield(xi.battlefield.leaveCode.EXIT)
        assert(pass(40, function()
            return player:getBattlefield() == nil and #members() == 1 and members()[1]:getBattlefield() == nil and members()[1]:checkDistance(player) < 10
        end), 'did not leave with the player')
    end)
end)
