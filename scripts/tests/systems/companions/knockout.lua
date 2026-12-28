-----------------------------------
-- Companions when someone in the party is knocked out: fighting on, staying down and raising
-----------------------------------

local ffi = require('ffi')

describe('Companion knockouts', function()
    ---@type CClientEntityPair
    local player
    local mob

    -- Leaves no enmity or claim behind for the next test
    local keepAlive = xi.test.helpers.useUnkillableMob(function(target)
        for _, companion in ipairs(player:getCompanions()) do
            player:dismissCompanion(companion.id)
        end

        target:setAutoAttackEnabled(true)
        target:setMobAbilityEnabled(true)
        DespawnMob(target:getID())
        xi.test.world:skipTime(5)
    end)

    local function members()
        local list = {}
        for _, member in ipairs(player:getPartyWithTrusts()) do
            if member:isCompanion() then
                table.insert(list, member)
            end
        end

        return list
    end

    local function call(name, job, level)
        assert(xi.companion.create(player, name, xi.race.HUME_M, job, 0))
        local companion = assert(xi.companion.find(player, name))
        player:setCompanionLevel(companion.id, level)
        assert(xi.companion.call(player, companion))
        xi.test.world:skipTime(1)

        for _, member in ipairs(members()) do
            if member:getCompanionId() == companion.id then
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

    local function startFight()
        player:setCharVar('TrustEngageType', 1)
        mob:updateClaim(player)
        mob:updateEnmity(player)
        pass(5, function()
            player.actions:engage(mob)
            return player:isEngaged()
        end)

        assert(player:isEngaged(), 'precondition: the player is fighting')
        pass(4)
    end

    local function makeHarmless()
        mob:setAutoAttackEnabled(false)
        mob:setMobAbilityEnabled(false)
    end

    local function knockOut(entity)
        entity:setHP(0)
        pass(2)
        assert(entity:isDead(), 'precondition: is knocked out')
    end

    local function enterZone(zoneId)
        player:gotoZone(zoneId)
        local gameOk = ffi.new('uint8_t[12]')
        player.packets:send(0x00C, gameOk, assert(ffi.sizeof(gameOk)))
        xi.test.world:skipTime(1)
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75 })
        mob    = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
    end)

    it('fights on when the player falls', function()
        local member = call('Mira', xi.job.WAR, 30)
        startFight()
        assert(member:isEngaged(), 'precondition: is fighting')

        knockOut(player)
        pass(10)
        assert(#members() == 1, 'left the party')
        assert(member:isEngaged(), 'stopped fighting')
        assert(member:getTarget() and member:getTarget():getID() == mob:getID(), 'has another target')
    end)

    it('turns on an enemy that attacks the party while the player is down', function()
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(player)
        assert(not member:isEngaged(), 'precondition: is not fighting')

        mob:addEnmity(member, 100, 100)
        mob:engage(member:getTargID())
        assert(pass(10, function()
            return member:isEngaged()
        end), 'did not fight back')
    end)

    it('stops with the fight', function()
        local member = call('Mira', xi.job.WAR, 30)
        startFight()
        knockOut(player)
        mob:setUnkillable(false)
        mob:setHP(0)
        pass(4)
        assert(not member:isEngaged(), 'is still fighting')
    end)

    it('stays down until it is raised', function()
        local member = call('Mira', xi.job.WAR, 30)
        member:setTP(1500)
        knockOut(member)

        pass(400)
        assert(#members() == 1, 'left the party')
        assert(member:isDead(), 'got up alone')
        assert(member:getTP() == 0, 'kept its TP')

        member:sendRaise(3)
        pass(3)
        assert(member:isAlive(), 'was not raised')
        assert(not member:hasStatusEffect(xi.effect.WEAKNESS), 'is weakened')
        assert(member:getHPP() >= 45, string.format('HP is %d%%', member:getHPP()))

        -- And fights again
        startFight()
        assert(member:isEngaged(), 'does not fight')
    end)

    it('is weakened when the settings say so', function()
        xi.test.world:setSetting('map.RAISE_WEAKNESS', true)
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(member)
        member:sendRaise(1)
        pass(2)
        assert(member:hasStatusEffect(xi.effect.WEAKNESS), 'is not weakened')

        knockOut(member)
        member:sendRaise(1)
        pass(2)
        local effect = assert(member:getStatusEffect(xi.effect.WEAKNESS))
        assert(effect:getPower() == 2, 'the second defeat does not weaken more')
    end)

    it('can not be healed while it is down', function()
        local member = call('Mira', xi.job.WAR, 30)
        player:changeJob(xi.job.WHM)
        player:setLevel(75)
        player:addSpell(xi.magic.spell.CURE, { silentLog = true })
        knockOut(member)
        player.actions:useSpell(member, xi.magic.spell.CURE)
        pass(8)
        assert(member:isDead(), 'was healed')
    end)

    it('can be raised by the player', function()
        local member = call('Mira', xi.job.WAR, 30)
        player:changeJob(xi.job.WHM)
        player:setLevel(75)
        player:setMP(player:getMaxMP())
        player:addSpell(xi.magic.spell.RAISE, { silentLog = true })
        knockOut(member)
        player.actions:useSpell(member, xi.magic.spell.RAISE)
        assert(pass(25, function()
            return member:isAlive()
        end), 'was not raised')
    end)

    it('raises the player after the fight', function()
        call('Mira', xi.job.WHM, 40)
        knockOut(player)
        assert(pass(40, function()
            return player:hasRaiseTractorMenu()
        end), 'did not raise the player')

        pass(10)
        player.actions:acceptRaise()
        pass(4)
        assert(player:isAlive(), 'the player did not get up')
        assert(not player:hasStatusEffect(xi.effect.WEAKNESS), 'the player is weakened')
    end)

    it('raises the player during the fight', function()
        call('Tolo', xi.job.WAR, 75)
        call('Mira', xi.job.WHM, 75)
        startFight()
        makeHarmless()
        knockOut(player)
        assert(pass(60, function()
            return player:hasRaiseTractorMenu()
        end), 'did not raise the player')

        assert(members()[1]:isEngaged(), 'the fight is over')
    end)

    it('does not raise with the enemy on it', function()
        local healer = call('Mira', xi.job.WHM, 75)
        startFight()
        makeHarmless()
        mob:addEnmity(healer, 10000, 10000)
        knockOut(player)
        pass(20)
        assert(healer:isEngaged(), 'precondition: is fighting')
        assert(not player:hasRaiseTractorMenu(), 'cast Raise')
    end)

    it('walks up to a fallen companion and raises it', function()
        local fallen = call('Tolo', xi.job.WAR, 40)
        call('Mira', xi.job.WHM, 40)
        knockOut(fallen)
        fallen:setPos(player:getXPos() + 22, player:getYPos(), player:getZPos(), 0)
        assert(fallen:checkDistance(player) > 20, 'precondition: is out of range')
        assert(pass(60, function()
            return fallen:isAlive()
        end), 'did not raise the companion')
    end)

    it('can not raise before it learns the spell', function()
        call('Mira', xi.job.WHM, 24)
        knockOut(player)
        pass(40)
        assert(not player:hasRaiseTractorMenu(), 'raised the player')
    end)

    it('is still down in the next zone', function()
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(member)
        enterZone(xi.zone.EAST_RONFAURE)
        pass(3)
        assert(#members() == 1, 'did not come along')
        assert(members()[1]:isDead(), 'got up by changing zones')
        members()[1]:sendRaise(1)
        pass(3)
        assert(members()[1]:isAlive(), 'can not be raised there')
    end)

    it('keeps a battlefield going while it stands', function()
        local member   = call('Mira', xi.job.WAR, 30)
        local wipeTime = 0
        local fake     =
        {
            getWipeTime          = function()
                return wipeTime
            end,

            setWipeTime          = function(_, time)
                wipeTime = time
            end,

            getTimeInside        = function()
                return 100
            end,

            getPlayersAndTrusts  = function()
                return { player, member }
            end,
        }
        local content = Battlefield:new({ zoneId = xi.zone.HORLAIS_PEAK, battlefieldId = 1, maxPlayers = 6, timeLimit = 1800, index = 0 })

        knockOut(player)
        content:handleWipe(fake, {})
        assert(wipeTime == 0, 'the companion does not count')

        knockOut(member)
        content:handleWipe(fake, {})
        assert(wipeTime == 100, 'everyone is down')
    end)

    it('earns nothing while it is down', function()
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(member)
        local before = assert(xi.companion.find(player, 'Mira')).exp
        player:triggerListener('EXPERIENCE_POINTS', player, mob, 100)
        assert(assert(xi.companion.find(player, 'Mira')).exp == before, 'earned experience')
    end)

    it('stays behind when nobody raises the player in time', function()
        player:setHomePoint()
        call('Mira', xi.job.WAR, 30)
        knockOut(player)
        pass(270)
        assert(player:isDead(), 'the time is up too early')
        pass(40)
        assert(player:isAlive(), 'the player still waits')
        assert(#members() == 0, 'companions came along')
        assert(assert(xi.companion.find(player, 'Mira')).position == 0, 'would come back later')
    end)

    it('costs the player no experience', function()
        player:setCharVar('expLost', 0)
        player:setLevel(50)
        knockOut(player)
        assert(player:getMainLvl() == 50, 'lost a level')
        assert(player:getCharVar('expLost') == 0, 'lost experience')
    end)
end)
