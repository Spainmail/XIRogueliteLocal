-----------------------------------
-- Companions when someone in the party is knocked out: fighting on, staying down and raising
-----------------------------------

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
        for _, member in ipairs(player:getParty()) do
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

    local function startFight()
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

    -- Companions come after the player
    local function enterZone(zoneId)
        player:gotoZone(zoneId)
        assert(pass(20, function()
            local list = members()

            return #list > 0 and list[1]:getZoneID() == zoneId
        end), 'did not follow')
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
        knockOut(member)

        pass(400)
        assert(#members() == 1, 'left the party')
        assert(member:isDead(), 'got up alone')

        member:sendRaise(3)
        pass(3)
        assert(member:isAlive(), 'was not raised')
        assert(not member:hasStatusEffect(xi.effect.WEAKNESS), 'is weakened')
        assert(member:getHPP() >= 45, string.format('HP is %d%%', member:getHPP()))

        -- And fights again. The enemy may have walked off by now.
        player.entities:moveTo(mob:getID())
        startFight()
        assert(pass(15, function()
            return member:isEngaged()
        end), 'does not fight')
    end)

    it('catches up when the fight starts far away from it', function()
        local member = call('Mira', xi.job.WAR, 30)
        member:setPos(player:getXPos() + 35, player:getYPos(), player:getZPos(), 0)
        startFight()
        assert(pass(15, function()
            return member:isEngaged()
        end), 'does not fight')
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

    it('earns nothing while it is down', function()
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(member)
        mob:setUnkillable(false)
        mob:setMobLevel(75)
        player:claimAndKillMob(mob)
        assert(assert(xi.companion.find(player, 'Mira')).exp == 0, 'earned experience')
    end)

    it('gets up when the player returns to the home point', function()
        player:setHomePoint()
        local member = call('Mira', xi.job.WAR, 30)
        knockOut(player)
        knockOut(member)
        pass(270)
        assert(player:isDead(), 'the time is up too early')
        assert(pass(60, function()
            local list = members()

            return player:isAlive() and #list == 1 and list[1]:isAlive() and list[1]:checkDistance(player) < 10
        end), 'is not back with the player')

        assert(members()[1]:getHPP() == 100, 'is not rested')
    end)

    it('heals the party without a fight, and rests after it', function()
        local member = call('Mira', xi.job.WHM, 30)
        player:addStatusEffect(xi.effect.POISON, { power = 1, duration = 300, origin = player })
        player:setHP(math.floor(player:getMaxHP() / 3))

        local spells = {}
        member:addListener('MAGIC_USE', 'KNOCKOUT_TEST', function(_, _, spell)
            table.insert(spells, spell:getID())
        end)

        assert(pass(60, function()
            return not player:hasStatusEffect(xi.effect.POISON) and player:getHPP() >= 75
        end), string.format('did not heal, HP %d%%', player:getHPP()))

        assert(spells[1] == xi.magic.spell.POISONA, 'cured first')
        assert(pass(20, function()
            return member:getAnimation() == xi.animation.HEALING
        end), 'does not rest')
    end)

    it('keeps resting while it has little MP', function()
        local member = call('Mira', xi.job.WHM, 30)
        member:setMP(8)
        player:setHP(player:getMaxHP())
        assert(pass(15, function()
            return member:getAnimation() == xi.animation.HEALING
        end), 'does not rest')

        player:setHP(math.floor(player:getMaxHP() / 3))
        for _ = 1, 10 do
            pass(1)
            assert(member:getAnimation() == xi.animation.HEALING, 'got up')
        end
    end)

    it('rests after a fight, and gets up to follow', function()
        local member = call('Mira', xi.job.WHM, 30)
        member:setHP(10)
        member:setMP(0)
        assert(pass(15, function()
            return member:getAnimation() == xi.animation.HEALING
        end), 'does not rest')

        assert(pass(60, function()
            return member:getHP() > 10 and member:getMP() > 0
        end), 'did not recover')

        player:setPos(player:getXPos() + 12, player:getYPos(), player:getZPos(), 0)
        pass(2)
        assert(member:getAnimation() ~= xi.animation.HEALING, 'did not get up')
    end)

    it('costs the player no experience', function()
        player:setCharVar('expLost', 0)
        player:setLevel(50)
        knockOut(player)
        assert(player:getMainLvl() == 50, 'lost a level')
        assert(player:getCharVar('expLost') == 0, 'lost experience')
    end)
end)
