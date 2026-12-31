-----------------------------------
-- Mini-bosses of roguelite runs, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite mini-boss', function()
    ---@type CClientEntityPair
    local player
    local bossRoom        = 5
    local lastRoom        = #xi.roguelite.rooms
    local arenas          = xi.roguelite.areas[xi.roguelite.roomType.MINI_BOSS]
    local bonusObjectives = xi.roguelite.bonusObjectives

    local function getRun()
        return xi.roguelite.runs[player:getID()]
    end

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function getBosses()
        local bosses = {}
        for _, mob in pairs(player:getZone():getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID()
            then
                table.insert(bosses, mob)
            end
        end

        return bosses
    end

    local function findBoss(name)
        for number, boss in ipairs(xi.roguelite.bosses) do
            if boss.name == name then
                return number, boss
            end
        end
    end

    -- Goes to an arena with this boss, also if the boss belongs to a later room
    local function meet(name, arena, room)
        if not getRun() then
            assert(xi.roguelite.start(player, player:getCompanions()))
            wait(12)
        end

        local run  = getRun()
        local plan = run.plans[room or bossRoom]
        plan.boss  = findBoss(name)
        plan.area  = arena or xi.roguelite.areas[plan.room.type][1]
        for _, area in ipairs(xi.roguelite.areas[plan.room.type]) do
            if area.boss == name then
                plan.area = area
            end
        end

        plan.start = plan.area.start

        -- On the way
        run.room  = room or bossRoom
        run.state = 1
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(20)
        player.assert:inZone(plan.area.zone)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(15)
            member:setAutoAttackEnabled(false)
        end

        return getBosses()
    end

    -- Stays alive next to a boss
    local function fight(boss, seconds, check)
        local pos = boss:getPos()
        player:setPos(pos.x + 2, pos.y, pos.z, 128)
        boss:updateEnmity(player)
        for _ = 1, seconds do
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                member:setHP(member:getMaxHP())
            end

            wait(1)
            if check and check() then
                return true
            end
        end

        return false
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu') -- Needs a game client
        stub('xi.roguelite.openStartMenu')
        xi.roguelite.bonusObjectives = {} -- Only where a test is about them
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        xi.roguelite.bonusObjectives = bonusObjectives
    end)

    it('is drawn for its rooms, and once in a run', function()
        local function has(numbers, name)
            return utils.contains((findBoss(name)), numbers)
        end

        local early = xi.roguelite.listBosses(5, {})
        assert(has(early, 'Maat') and has(early, 'Shiva') and has(early, 'Colo-colo') and has(early, 'Bitoso'), 'one is missing in room 5')
        assert(not has(early, 'Dragon') and not has(early, 'Apis'), 'room 5 has a boss of room 8')

        local late = xi.roguelite.listBosses(8, { [findBoss('Shiva')] = true })
        assert(#xi.roguelite.listBosses(lastRoom, {}) == #xi.roguelite.areas[xi.roguelite.roomType.BOSS] and not has(late, 'Shadow Lord') and not has(early, 'Shadow Lord'), 'the boss of the chapter is not at the end')
        assert(has(late, 'Maat') and has(late, 'Dragon') and has(late, 'Snoll Tzar') and has(late, 'Bitoso'), 'one is missing in room 8')
        assert(not has(late, 'Gessho') and not has(late, 'Shiva'), 'room 8 has a boss of room 5 or an earlier one')
    end)

    for _, boss in ipairs(xi.roguelite.bosses) do
        it(string.format('stands in the middle of every arena: %s', boss.name), function()
            local isLast = boss.rooms and utils.contains(lastRoom, boss.rooms)
            local room   = isLast and lastRoom or bossRoom
            local places = {}
            for _, area in ipairs(xi.roguelite.areas[xi.roguelite.rooms[room].type]) do
                if not area.boss or area.boss == boss.name then
                    table.insert(places, area)
                end
            end

            assert(#places > 0, 'no arena')
            for _, arena in ipairs(places) do
                local bosses   = meet(boss.name, arena, room)
                local kinds    = xi.roguelite.listBossEnemies(player, boss, arena.zone)
                local expected = #kinds
                local hp       = 0
                local share    = 0
                for _, kind in ipairs(kinds) do
                    share = share + (kind.hp or 100) / 100
                end

                assert(#bosses == expected, string.format('%d of %d in zone %d', #bosses, expected, arena.zone))

                local x, _, z = unpack(arena.spots[1])
                wait(30)
                for _, mob in ipairs(bosses) do
                    local pos      = mob:getPos()
                    local distance = math.sqrt((pos.x - x) ^ 2 + (pos.z - z) ^ 2)
                    hp = hp + mob:getMaxHP()
                    assert(distance < (expected > 1 and 5.5 or 0.5), string.format('%s is %.1f away from the center in zone %d', mob:getName(), distance, arena.zone))
                    assert(player:getZone():isNavigablePoint(pos), string.format('%s stands outside of zone %d', mob:getName(), arena.zone))
                    assert(not mob:isEngaged(), 'attacks first')
                end

                -- Some jobs have a trait for more
                local wanted = xi.roguelite.rooms[room].bossHP * share / (1 - (boss.givesUp or 0) / 100)
                assert(math.abs(hp - wanted) <= wanted * 0.1, string.format('%d HP in place of %d', hp, wanted))
            end
        end)
    end

    it('has the dragon of the arena', function()
        for _, arena in ipairs({ arenas[1], arenas[2], arenas[3] }) do
            local _, boss = findBoss('Dragon')
            local enemies = xi.roguelite.listBossEnemies(player, boss, arena.zone)
            assert(#enemies == 2 and enemies[1].zone == arena.zone and enemies[2].zone == arena.zone, 'a dragon of another arena')
        end
    end)

    it('fights together, and is done once all have fallen', function()
        local bosses = meet('Colo-colo')
        bosses[1]:updateEnmity(player)
        wait(2)
        for _, mob in ipairs(bosses) do
            assert(mob:isEngaged(), string.format('%s does not help', mob:getName()))
        end

        local objective = getRun().objectives[1]
        bosses[1]:setHP(0)
        wait(3)
        assert(objective.needed == 2 and not objective.done, 'done too early')

        bosses[2]:setHP(0)
        bosses[3]:setHP(0)
        wait(3)
        assert(objective.done and getRun().state == 3, 'not done')
    end)

    it('counts a weapon skill only on the last of several', function()
        for _, bonus in ipairs(bonusObjectives) do
            if bonus.id == 'finish' then
                xi.roguelite.bonusObjectives = { bonus }
            end
        end

        meet('Colo-colo')
        local objectives = getRun().objectives
        local fallen     =
        {
            getHP = function()
                return 0
            end,

            getStatusEffect = function()
            end,
        }

        xi.roguelite.checkWeaponskill(getRun(), fallen)
        assert(not objectives[5].made, 'the first one counted')

        objectives[1].needed = 1
        xi.roguelite.checkWeaponskill(getRun(), fallen)
        assert(objectives[5].made, 'the last one did not count')
    end)

    it('counts the damage of a skillchain as the last hit', function()
        for _, bonus in ipairs(bonusObjectives) do
            if bonus.id == 'finish' then
                xi.roguelite.bonusObjectives = { bonus }
            end
        end

        local boss = meet('Titan')[1]
        boss:triggerListener('SKILLCHAIN_TAKE', player, boss, 10)
        assert(not getRun().objectives[5].made, 'done before the last hit')

        boss:setHP(0)
        boss:triggerListener('SKILLCHAIN_TAKE', player, boss, 10)
        wait(2)
        assert(getRun().objectives[5].done, 'not done')
    end)

    it('has shorter effects than on retail', function()
        local dragon = meet('Dragon', arenas[3])[1]
        if not string.find(dragon:getName(), 'Dragon') then
            dragon = getBosses()[2]
        end

        local effect
        player:addMod(xi.mod.PETRIFYRES, -100)
        local petrified = fight(dragon, 120, function()
            player:lookAt(dragon:getPos())
            if
                not dragon:isEngaged() or
                dragon:getCurrentAction() == xi.action.category.MOBABILITY_START
            then
                return false
            end

            effect = player:getStatusEffect(xi.effect.PETRIFICATION)
            if not effect then
                dragon:useMobAbility(xi.mobSkill.PETRO_EYES)
            end

            return effect ~= nil
        end)

        assert(petrified, 'never petrified')
        assert(effect:getDuration() <= 8000, string.format('%d ms', effect:getDuration()))
    end)

    it('has a snoll that grows, explodes without an end, and starts small again', function()
        local snoll = meet('Snoll Tzar')[1]
        local sizes = {}
        local seen  = 0
        assert(snoll:getAnimationSub() == 4, 'not small')
        local exploded = fight(snoll, 150, function()
            local size = snoll:getAnimationSub()
            seen       = math.max(seen, size)
            sizes[size] = true
            return seen == 7 and size == 4
        end)

        assert(exploded, 'never exploded')
        assert(sizes[5] and sizes[6], 'grew too fast')
        assert(snoll:isAlive() and getRun().state == 2, 'the fight is over')
    end)

    it('has a buffalo that changes its stance, and always takes damage', function()
        local apis    = meet('Apis')[1]
        local stances = {}
        fight(apis, 200, function()
            stances[apis:getLocalVar('stance')] = true
            assert(apis:getMod(xi.mod.UDMGPHYS) > -10000 and apis:getMod(xi.mod.UDMGMAGIC) > -10000, 'takes no damage')
            return stances[1] and stances[2] and stances[3]
        end)

        assert(stances[1] and stances[2] and stances[3], 'a stance is missing')
    end)

    it('has a goobbue that counters once it is weak', function()
        local kid = meet('The Waughroon Kid')[1]
        assert(not fight(kid, 10, function()
            return kid:hasStatusEffect(xi.effect.COUNTERSTANCE)
        end), 'counters too early')

        kid:setHP(math.floor(kid:getMaxHP() * 0.3))
        assert(fight(kid, 40, function()
            return kid:hasStatusEffect(xi.effect.COUNTERSTANCE)
        end), 'never counters')
    end)

    it('has a crawler that heals itself only when it is hurt', function()
        local bitoso = meet('Bitoso')[1]
        bitoso:setHP(math.floor(bitoso:getMaxHP() * 0.4))
        local before = bitoso:getHP()
        assert(fight(bitoso, 200, function()
            return bitoso:getHP() > before + 30
        end), 'never heals')
    end)

    describe('Maat', function()
        local petJobs = { xi.job.BST, xi.job.SMN, xi.job.PUP }

        for name, job in pairs(xi.job) do
            if xi.roguelite.maats[job] then
                it(string.format('has the job of the player, and stops the fight (%s)', name), function()
                    player:changeJob(job)
                    local bosses = meet('Maat')
                    local maat   = bosses[1]
                    for _, mob in ipairs(bosses) do
                        if mob:getPacketName() == 'Maat' then
                            maat = mob
                        end
                    end

                    assert(maat:getPacketName() == 'Maat' and maat:getModelId() == 762, string.format('%s with model %d', maat:getPacketName(), maat:getModelId()))
                    assert(maat:getMainJob() == job, string.format('has job %d', maat:getMainJob()))
                    assert((#bosses == 2) == utils.contains(job, petJobs), string.format('%d enemies', #bosses))

                    fight(maat, 5)
                    maat:setHP(math.floor(maat:getMaxHP() * 0.15))
                    wait(3)
                    assert(getRun().objectives[1].done, 'does not stop')
                    assert(#getBosses() == 0, 'someone is left')
                end)
            end
        end

        for _, case in ipairs({ { 'corsair', xi.job.COR }, { 'dragoon', xi.job.DRG } }) do
            local name, job = unpack(case)
            it(string.format('uses moves of his job (%s)', name), function()
                player:changeJob(job)
                local maat = meet('Maat')[1]
                local used = false
                maat:addListener('WEAPONSKILL_STATE_EXIT', 'TEST_MOVES', function(_, skillId, wasExecuted)
                    used = used or wasExecuted and utils.contains(skillId, xi.roguelite.maats[job].moves)
                end)

                assert(fight(maat, 90, function()
                    maat:setTP(3000)
                    return used
                end), 'never')
            end)
        end
    end)

    for _, name in ipairs({ 'Genbu', 'Suzaku', 'Seiryu', 'Byakko', 'Kirin' }) do
        it(string.format('has a god who casts and uses special moves, and can be defeated (%s)', name), function()
            local god = meet(name, nil, lastRoom)[1]
            assert(getRun().plans[lastRoom].area.boss == name, 'not at home')
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                member:setLevel(45) -- Nobody falls in a single second
            end

            local hasCast, hasMoved = false, false
            god:addListener('MAGIC_STATE_EXIT', 'TEST_CAST', function()
                hasCast = true
            end)

            god:addListener('WEAPONSKILL_STATE_EXIT', 'TEST_MOVE', function(_, skillId, wasExecuted)
                hasMoved = hasMoved or wasExecuted
            end)

            assert(fight(god, 180, function()
                god:setTP(3000)
                return hasCast and hasMoved
            end), string.format('casts: %s, moves: %s', hasCast, hasMoved))

            god:setHP(0)
            wait(4)
            assert(getRun().state == 3, 'not cleared')
        end)

        it(string.format('has an island or a room that nobody leaves (%s)', name), function()
            meet(name, nil, lastRoom)
            local area  = getRun().plans[lastRoom].area
            local x, y, z, rotation = unpack(area.start)
            assert(player:getZone():isNavigablePoint({ x = x, y = y, z = z }), 'starts outside')
            local spotX, _, spotZ = unpack(area.spots[1])
            assert(math.sqrt((x - spotX) ^ 2 + (z - spotZ) ^ 2) > 45, 'starts beside the boss')

            player:setPos(x, y, z, rotation)
            wait(2)
            assert(math.abs(player:getXPos() - x) < 1, 'put back too early')

            player:setPos(spotX + 70, y, spotZ, 0)
            wait(2)
            assert(math.abs(player:getXPos() - x) < 1, 'not put back')
        end)
    end

    it('has a Shadow Lord who ignores magic or weapons below half of his HP, but never for long', function()
        local lord = meet('Shadow Lord', nil, lastRoom)[1]
        assert(not fight(lord, 10, function()
            return lord:hasStatusEffect(xi.effect.MAGIC_SHIELD)
        end), 'too early')

        lord:setHP(math.floor(lord:getMaxHP() * 0.45))
        local first = fight(lord, 5, function()
            return lord:hasStatusEffect(xi.effect.MAGIC_SHIELD)
        end)

        assert(first, 'never ignores magic')

        local second = fight(lord, 90, function()
            return lord:hasStatusEffect(xi.effect.PHYSICAL_SHIELD) and not lord:hasStatusEffect(xi.effect.MAGIC_SHIELD)
        end)

        assert(second, 'never ignores weapons')

        lord:setHP(math.floor(lord:getMaxHP() * 0.3))
        local third = fight(lord, 10, function()
            return lord:hasStatusEffect(xi.effect.MAGIC_SHIELD) and not lord:hasStatusEffect(xi.effect.PHYSICAL_SHIELD)
        end)

        assert(third, 'does not change after losing HP')
    end)

    it('has a Shadow Lord who comes back once, and falls by himself', function()
        meet('Shadow Lord', nil, lastRoom)[1]:setHP(0)
        wait(3)
        local lord = assert(getBosses()[1], 'did not come back')

        local lords = 0
        for _, mob in pairs(player:getZone():getMobs()) do
            lords = lords + (mob:isSpawned() and mob:getLocalVar('RogueliteRun') == player:getID() and 1 or 0)
        end

        assert(lords == 1, 'the fallen one is still there')
        assert(getRun().state == 2, 'completed too early')
        assert(lord:isEngaged(), 'waits')

        local hp      = player:getMaxHP()
        local imploded = fight(lord, 30, function()
            return player:getHP() < hp
        end)

        assert(imploded, 'never uses Implosion')

        lord:setHP(1)
        assert(not fight(lord, 4, function()
            return not lord:isAlive()
        end), 'fell at once')

        fight(lord, 30, function()
            return getRun().state == 3
        end)

        assert(getRun().state == 3, 'never falls')
    end)
end)
