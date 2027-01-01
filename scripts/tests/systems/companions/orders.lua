-----------------------------------
-- What companions do in the party, and what players tell them.
-- See scripts/globals/companion_roles.lua and companion_orders.lua
-----------------------------------

describe('Companion orders and roles', function()
    ---@type CClientEntityPair
    local player
    local mob

    -- Level ground without rocks or trees
    local openPlace = { x = -397.3, y = -20, z = -198.8, rot = 0 }

    -- Leaves no enmity or claim behind for the next test
    local keepAlive = xi.test.helpers.useUnkillableMob(function(target)
        for _, companion in ipairs(player:getCompanions()) do
            player:dismissCompanion(companion.id)
        end

        DespawnMob(target:getID())
        xi.test.world:skipTime(5)
    end)

    local function wait(seconds, condition)
        for _ = 1, seconds do
            if condition and condition() then
                return true
            end

            xi.test.world:skipTime(1)
            xi.test.world:tick()
        end

        return condition ~= nil and condition()
    end

    local function call(name, job, level, gear)
        player:unlockJob(job)
        assert(xi.companion.create(player, name, xi.race.HUME_M, job, 0))

        local companion = assert(xi.companion.find(player, name))
        player:setCompanionLevel(companion.id, level)
        assert(xi.companion.call(player, companion))
        wait(1)

        for _, worn in ipairs(gear or {}) do
            player:addItem(worn[2])
            assert(player:equipCompanion(companion.id, worn[1], worn[2]) == xi.companion.result.OK, string.format('can not wear item %d', worn[2]))
        end

        for _, member in ipairs(xi.companion.orders.listMembers(player)) do
            if member:getID() == companion.id then
                return member
            end
        end
    end

    local function order(text)
        require('scripts/commands/order').onTrigger(player, text)
    end

    -- The enemy is after the given member all the time, without hurting anyone
    local function fight(holder, seconds, condition)
        mob:updateClaim(player)
        mob:addEnmity(holder, 10000, 10000)

        for _ = 1, 5 do
            if not player:isEngaged() then
                player.actions:engage(mob)
                wait(1)
            end
        end

        assert(player:isEngaged(), 'precondition: the player is fighting')
        for _ = 1, seconds do
            mob:addEnmity(holder, 10000, 10000)
            if wait(1, condition) then
                return true
            end
        end

        return condition ~= nil and condition()
    end

    -- Degrees between where the enemy looks and where the member stands
    local function angleOf(member)
        local center  = mob:getPos()
        local at      = member:getPos()
        local looking = center.rot * 2 * math.pi / 256
        local towards = math.atan2(-(at.z - center.z), at.x - center.x)

        return math.deg(math.acos(math.cos(looking - towards)))
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75 })
        mob    = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        mob:setPos(openPlace)
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
    end)

    it('gives each job its role', function()
        local paladin = call('Mira', xi.job.PLD, 75)
        local ninja   = call('Nora', xi.job.NIN, 75)
        local healer  = call('Otto', xi.job.WHM, 75)

        assert(xi.companion.roles.get(paladin) == xi.companion.role.TANK)
        assert(xi.companion.roles.get(ninja) == xi.companion.role.OFFTANK)
        assert(xi.companion.roles.get(healer) == xi.companion.role.HEALER)

        -- Only until the paladin gets up again
        paladin:setHP(0)
        wait(2)
        assert(xi.companion.roles.get(ninja) == xi.companion.role.TANK, 'nobody takes over')
    end)

    it('follows an order for another role, and refuses one that does not fit', function()
        local paladin = call('Mira', xi.job.PLD, 75)
        local warrior = call('Nora', xi.job.WAR, 75)
        local healer  = call('Otto', xi.job.WHM, 75)

        order('nora role tank')
        assert(xi.companion.roles.get(warrior) == xi.companion.role.TANK)
        assert(xi.companion.roles.get(paladin) == xi.companion.role.OFFTANK)

        order('otto role tank')
        assert(xi.companion.orders.describe(healer).role == 'auto')
    end)

    it('lets only the tank provoke', function()
        local warrior = call('Mira', xi.job.WAR, 75)
        local second  = call('Nora', xi.job.WAR, 75)
        local used    = {}
        for _, member in ipairs({ warrior, second }) do
            member:addListener('ABILITY_USE', 'COMPANION_ORDERS', function(user, _, ability)
                if ability:getID() == xi.jobAbility.PROVOKE then
                    used[user:getID()] = true
                end
            end)
        end

        fight(player, 30)
        local tank  = assert(xi.companion.roles.getTank(warrior))
        local other = tank:getID() == warrior:getID() and second or warrior
        assert(used[tank:getID()], 'the tank did not')
        assert(not used[other:getID()], 'the other one did too')
    end)

    it('puts the tank nearest to the enemy and fighters at its sides', function()
        local tank  = call('Mira', xi.job.PLD, 75)
        local left  = call('Nora', xi.job.MNK, 75)
        local right = call('Otto', xi.job.DRK, 75)

        assert(fight(tank, 40, function()
            for _, member in ipairs({ left, right }) do
                if
                    angleOf(member) < 55 or
                    angleOf(member) > 145 or
                    member:checkDistance(mob) <= tank:checkDistance(mob)
                then
                    return false
                end
            end

            return true
        end), string.format('at %d and %d degrees', angleOf(left), angleOf(right)))
    end)

    it('uses Trick Attack behind the tank and Sneak Attack behind the enemy', function()
        local tank  = call('Mira', xi.job.PLD, 75)
        local thief = call('Nora', xi.job.THF, 75)
        local used  = {}
        thief:addListener('ABILITY_USE', 'COMPANION_ORDERS', function(user, _, ability)
            used[ability:getID()] =
            {
                angle  = angleOf(user),
                inLine = xi.companion.roles.isInLine(user, tank, mob),
            }
        end)

        assert(fight(tank, 90, function()
            return used[xi.jobAbility.TRICK_ATTACK] ~= nil and used[xi.jobAbility.SNEAK_ATTACK] ~= nil
        end), string.format('used Trick Attack: %s, Sneak Attack: %s', used[xi.jobAbility.TRICK_ATTACK] ~= nil, used[xi.jobAbility.SNEAK_ATTACK] ~= nil))

        assert(used[xi.jobAbility.TRICK_ATTACK].inLine, 'Trick Attack out of line')
        assert(used[xi.jobAbility.SNEAK_ATTACK].angle > 130, string.format('Sneak Attack at %d degrees', used[xi.jobAbility.SNEAK_ATTACK].angle))
    end)

    local shotCases =
    {
        { what = 'at the sweet spot against a common enemy', isBoss = false, min = 3,  max = 19 },
        { what = 'far away from a boss',                     isBoss = true,  min = 12, max = 25 },
    }

    for _, case in ipairs(shotCases) do
        it(string.format('puts a ranger with Decoy Shot behind the tank, %s', case.what), function()
            local tank   = call('Mira', xi.job.PLD, 75)
            local ranger = call('Nora', xi.job.RNG, 75, { { xi.slot.RANGED, xi.item.SHORTBOW }, { xi.slot.AMMO, xi.item.WOODEN_ARROW } })
            ranger:addStatusEffect(xi.effect.DECOY_SHOT, { power = 50, duration = 600, origin = ranger })
            if case.isBoss then
                xi.companion.roles.markBoss(mob)
            end

            local shots = 0
            ranger:addListener('RANGE_STATE_EXIT', 'COMPANION_ORDERS', function()
                shots = shots + 1
            end)

            local function isInPlace()
                local apart = ranger:checkDistance(mob)
                return angleOf(ranger) < 35 and apart >= case.min and apart <= case.max
            end

            assert(fight(tank, 60, isInPlace), string.format('at %d degrees, %.1f away', angleOf(ranger), ranger:checkDistance(mob)))

            shots = 0
            wait(20)
            assert(shots > 0, 'does not shoot from there')
        end)
    end

    it('lets the off-tank take another enemy that attacks the party', function()
        call('Mira', xi.job.PLD, 75)
        local offTank = call('Nora', xi.job.NIN, 75)
        local second  = player.entities:get('Carrion_Worm') or player.entities:get('Forest_Hare')
        second:respawn()
        second:setMobMod(xi.mobMod.NO_MOVE, 1)
        second:setPos(mob:getXPos() + 3, mob:getYPos(), mob:getZPos())
        second:setUnkillable(true)

        fight(player, 5)
        second:updateClaim(player)
        second:addEnmity(player, 100, 100)
        second:engage(player:getTargID())

        assert(wait(20, function()
            local target = offTank:getTarget()
            return target ~= nil and target:getID() == second:getID()
        end), 'stays at the first enemy')

        second:setUnkillable(false)
        DespawnMob(second:getID())
    end)

    it('holds weapon skills, uses one when told, and keeps to a chosen one', function()
        local warrior = call('Mira', xi.job.WAR, 75, { { xi.slot.MAIN, xi.item.BRONZE_AXE } })
        local used    = {}
        warrior:addListener('WEAPONSKILL_USE', 'COMPANION_ORDERS', function(_, _, skill)
            table.insert(used, skill:getID())
        end)

        local skills = xi.companion.orders.describe(warrior).skills
        assert(#skills > 1, 'precondition: knows weapon skills')

        order('mira ws hold')
        assert(xi.companion.orders.describe(warrior).ws == 'hold')
        fight(player, 5)
        warrior:setTP(3000)
        wait(10)
        assert(#used == 0, 'did not hold')

        order('mira ws now')
        assert(wait(10, function()
            return #used == 1
        end), 'did not use one')

        order(string.format('mira ws %s', skills[1].name))
        assert(xi.companion.orders.describe(warrior).ws == skills[1].id, 'did not take the name')
        warrior:setTP(3000)
        assert(wait(10, function()
            return #used == 2
        end), 'stopped using them')

        assert(used[2] == skills[1].id, string.format('used %d', used[2]))
    end)

    it('uses the two-hour ability once when told', function()
        local warrior = call('Mira', xi.job.WAR, 75)
        assert(xi.companion.orders.describe(warrior).twoHour.recast == 0)

        order('mira 2hr')
        assert(wait(10, function()
            return warrior:hasStatusEffect(xi.effect.MIGHTY_STRIKES)
        end), 'did not use it')

        wait(3)
        local recast = xi.companion.orders.describe(warrior).twoHour.recast
        assert(recast > 3000 and recast <= 3600, string.format('%d seconds left', recast))
    end)

    it('shoots Eagle Eye Shot and goes on with Searing Light when told', function()
        local ranger   = call('Mira', xi.job.RNG, 75, { { xi.slot.RANGED, xi.item.SHORTBOW }, { xi.slot.AMMO, xi.item.WOODEN_ARROW } })
        local summoner = call('Nora', xi.job.SMN, 19)
        local used     = {}
        for _, member in ipairs({ ranger, summoner }) do
            member:addListener('ABILITY_USE', 'COMPANION_ORDERS', function(_, _, ability)
                used[ability:getID()] = true
            end)
        end

        fight(player, 20, function()
            return summoner:getPet() ~= nil
        end)

        order('all 2hr')
        assert(wait(20, function()
            return used[xi.jobAbility.EAGLE_EYE_SHOT] and used[xi.jobAbility.SEARING_LIGHT]
        end), string.format('Eagle Eye Shot: %s, Searing Light: %s', used[xi.jobAbility.EAGLE_EYE_SHOT], used[xi.jobAbility.SEARING_LIGHT]))
    end)

    -- Both fight the same enemy. Returns what was used on it in the next seconds, in order.
    local function listSkills(first, second)
        local used = {}
        for _, member in ipairs({ first, second }) do
            member:addListener('WEAPONSKILL_USE', 'COMPANION_ORDERS', function(user, _, skill)
                table.insert(used, { user = user:getID(), skill = skill:getID() })
            end)
        end

        return used
    end

    it('makes skillchains with another companion', function()
        local opener = call('Mira', xi.job.WAR, 75, { { xi.slot.MAIN, xi.item.BRONZE_AXE } })
        local closer = call('Nora', xi.job.WAR, 75, { { xi.slot.MAIN, xi.item.BRONZE_AXE } })
        local used   = listSkills(opener, closer)

        order('nora chain close mira')
        assert(xi.companion.orders.describe(closer).chain.partner == 'Mira')
        assert(xi.companion.orders.describe(opener).chain.mode == 'open', 'the other one did not get its part')

        -- Only forms at least three seconds after the first one, and both can miss
        assert(fight(player, 90, function()
            opener:setTP(1200)
            closer:setTP(3000)
            local effect = mob:getStatusEffect(xi.effect.SKILLCHAIN)
            return effect and effect:getTier() > 0
        end), string.format('no skillchain with %d weapon skills', #used))

        assert(used[1].user == opener:getID(), 'the closer went first')
    end)

    it('waits with the opening until the player has TP, and leaves the closing to the player', function()
        local opener = call('Mira', xi.job.WAR, 75, { { xi.slot.MAIN, xi.item.BRONZE_AXE } })
        local other  = call('Nora', xi.job.WAR, 75, { { xi.slot.MAIN, xi.item.BRONZE_AXE } })
        local used   = listSkills(opener, other)

        order(string.format('mira chain open %s', player:getName()))
        order('nora ws hold')
        fight(player, 3)
        player:setTP(0)
        opener:setTP(1600)
        wait(4)
        assert(#used == 0, 'did not wait')

        player:setTP(1000)
        assert(wait(10, function()
            return #used == 1
        end), 'did not open')

        order('nora ws auto')
        other:setTP(2000)
        player:setTP(1000)
        opener:setTP(1600)
        wait(5)
        assert(#used == 1, 'did not leave it to the player')

        order('mira chain off')
        assert(not xi.companion.orders.describe(opener).chain)
        assert(wait(15, function()
            return #used >= 3
        end), 'stopped using them')
    end)

    it('only makes skillchains with others in the party', function()
        local first  = call('Mira', xi.job.WAR, 75)
        local second = call('Nora', xi.job.WAR, 75)
        local third  = call('Otto', xi.job.WAR, 75)

        order('mira chain open mira')
        order('mira chain open nobody')
        order('mira chain open')
        assert(not xi.companion.orders.describe(first).chain)

        -- The one without a partner any more is free again
        order('mira chain open nora')
        order('mira chain open otto')
        assert(not xi.companion.orders.describe(second).chain)
        assert(xi.companion.orders.describe(third).chain.mode == 'close')

        -- Three who wait for each other
        order('nora chain close otto')
        assert(not xi.companion.orders.describe(second).chain)
    end)
end)
