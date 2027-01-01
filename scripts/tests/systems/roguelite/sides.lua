-----------------------------------
-- Side objectives of open areas in roguelite runs, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite side objective', function()
    ---@type CClientEntityPair
    local player
    local kind        = xi.roguelite.sideKind
    local areas       = xi.roguelite.areas[xi.roguelite.roomType.OPEN]
    local enemyCounts = {}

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

    local function getEnemies(group)
        local enemies = {}
        for _, mob in pairs(player:getZone():getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID() and
                mob:getLocalVar('RogueliteGroup') == group
            then
                table.insert(enemies, mob)
            end
        end

        return enemies
    end

    local function kill(enemies)
        for _, mob in ipairs(enemies) do
            mob:setHP(0)
        end
    end

    local function getNpcs(name)
        local npcs = {}
        for _, npc in pairs(player:getZone():getNPCs()) do
            if
                npc:getName() == string.format('DE_%s', name) and
                npc:getStatus() ~= xi.status.DISAPPEAR
            then
                table.insert(npcs, npc)
            end
        end

        return npcs
    end

    -- The first open area of a run is its third room
    local function enter(kinds, area)
        stub('xi.roguelite.planSides', function()
            return kinds
        end)

        assert(xi.roguelite.start(player, player:getCompanions()))
        wait(12)

        local plan     = getRun().plans[3]
        plan.area      = area or areas[1]
        plan.start     = plan.area.entrances[1].start
        plan.objective = plan.area.entrances[2].objective
        getRun().room  = 2
        getRun().state = xi.roguelite.state.CLEARED
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(10)
        player.assert:inZone(plan.area.zone)

        -- They can wear the first sets, and nobody falls while a test waits
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(30)
        end

        return plan
    end

    local function leaveRun()
        xi.roguelite.runs[player:getID()] = nil
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(12)
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu') -- Needs a game client
        stub('xi.roguelite.openStartMenu')
        for i, area in ipairs(areas) do
            enemyCounts[i] = area.enemies
            area.enemies   = 12 -- A zone only has 512 ids for enemies, and tests don't free them
        end
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        for i, area in ipairs(areas) do
            area.enemies = enemyCounts[i]
        end
    end)

    it('always has a notorious monster, and the others at most once', function()
        local seen = {}
        for _ = 1, 60 do
            local count = {}
            local kinds = xi.roguelite.planSides()
            assert(#kinds == 3, 'not three')
            for _, side in ipairs(kinds) do
                count[side] = (count[side] or 0) + 1
                seen[side]  = true
            end

            assert(count[kind.NOTORIOUS] and (count[kind.CAPTIVE] or 0) <= 1 and (count[kind.OUTPOST] or 0) <= 1, 'the wrong mix')
        end

        assert(seen[kind.CAPTIVE] and seen[kind.OUTPOST], 'one never comes')
    end)

    it('has a key for a coffer on each notorious monster, in every area', function()
        for _, area in ipairs(areas) do
            enter({ kind.NOTORIOUS, kind.NOTORIOUS, kind.NOTORIOUS }, area)
            assert(#getNpcs('Run_Coffer') == 0, 'a coffer without a key')

            local seen = {}
            for id = 2, 4 do
                local mob = assert(getEnemies(id)[1], 'no notorious monster')
                local pos = mob:getPos()
                player:setPos(pos.x, pos.y, pos.z)
                local chests = #getRun().gearChests
                kill({ mob })
                wait(3)

                local objective = assert(getRun().objectives[id + 4], 'no objective')
                assert(getRun().objectives[id].done and not objective.done and objective.isWaiting, 'done too early')
                assert(#getRun().gearChests == chests, 'a gear chest beside the key')
                assert(player:checkDistance(objective.npc) >= xi.roguelite.sides.cofferDistance - 5, 'right beside the player')
                for _, other in ipairs(seen) do
                    assert(objective.npc:checkDistance(other) > 15, 'two at the same place')
                end

                table.insert(seen, objective.npc)
            end

            assert(#getNpcs('Run_Coffer') == 3, string.format('%d coffers', #getNpcs('Run_Coffer')))
            leaveRun()
        end
    end)

    it('gives two pieces of gear from a coffer, once', function()
        enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
        kill(getEnemies(2))
        wait(3)

        local objective = getRun().objectives[6]
        local points    = getRun().points
        local found     = #getRun().found
        local npc       = objective.npc
        player:setPos(npc:getXPos() + 1, npc:getYPos(), npc:getZPos())
        wait(1)
        player.entities:gotoAndTrigger(npc)
        wait(3)
        assert(objective.done and #getNpcs('Run_Coffer') == 0, 'still closed')
        assert(#getRun().found == found + 2, string.format('%d pieces', #getRun().found - found))
        assert(getRun().points >= points + math.floor(xi.roguelite.rooms[3].optional / 2), 'no job points')
        assert(getRun().state == xi.roguelite.state.FIGHT, 'the room was cleared')
    end)

    it('tells the distance to what has to be touched', function()
        enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
        local goals = assert(xi.roguelite.getGoals(getRun(), {}, 3), 'nothing to find')
        assert(#goals == 1 and goals[1]:getName() == 'DE_Run_Banner', 'not the banner')
        assert(xi.roguelite.findNearest(player, goals), 'no distance')
        assert(not xi.roguelite.getGoals(getRun(), {}, 2), 'a dead enemy')
        xi.roguelite.printStatus(player)
    end)

    it('sends four or five enemies at once to an outpost, only when asked', function()
        for _, case in ipairs({ { 1, 4 }, { 5, 5 } }) do
            enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
            assert(#getEnemies(3) == 0 and not getRun().objectives[3].done, 'it began by itself')

            local banner = assert(getNpcs('Run_Banner')[1], 'no banner')
            local visit  = getRun().visit
            player:setPos(banner:getXPos() + 1, banner:getYPos(), banner:getZPos())
            wait(4)

            local largeParty              = xi.roguelite.sides.largeParty
            xi.roguelite.sides.largeParty = case[1] == 1 and largeParty or 1
            assert(not xi.roguelite.startOutpost(player, visit - 1, 3), 'from an earlier zone')
            assert(xi.roguelite.startOutpost(player, visit, 3), 'did not start')
            assert(not xi.roguelite.startOutpost(player, visit, 3), 'started twice')
            xi.roguelite.sides.largeParty = largeParty
            wait(3)

            local attackers = getEnemies(3)
            assert(#attackers == case[2], string.format('%d enemies', #attackers))
            for _, mob in ipairs(attackers) do
                assert(mob:isEngaged(), string.format('%s only watches', mob:getName()))
            end

            local chests = #getRun().gearChests
            kill({ attackers[1] })
            wait(2)
            assert(not getRun().objectives[3].done, 'one was enough')
            kill(attackers)
            wait(3)
            assert(getRun().objectives[3].done and #getRun().gearChests == chests + 1, 'no gear chest')
            leaveRun()
        end
    end)

    it('tells which job a captive teaches, and only teaches it once the guards fell', function()
        local plan      = enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
        local boss      = xi.roguelite.bosses[plan.captive.boss]
        local objective = getRun().objectives[4]
        local npc       = assert(getNpcs('Run_Captive')[1], 'no captive')
        local mira      = xi.roguelite.getMembers(player)[2]
        assert(string.find(objective.text, boss.jobName, 1, true) and string.find(objective.text, boss.name, 1, true), objective.text)
        assert(#getEnemies(4) == xi.roguelite.sides.guards, string.format('%d guards', #getEnemies(4)))
        assert(not xi.roguelite.giveSupportJob(player, getRun().visit, npc, mira:getID()), 'taught while captive')

        local member
        for _, candidate in ipairs(xi.roguelite.getMembers(player)) do
            if candidate:getMainJob() ~= boss.master then
                member = candidate
            end
        end

        kill(getEnemies(4))
        wait(3)
        assert(objective.done and getRun().state == xi.roguelite.state.FIGHT, 'not free')
        assert(xi.roguelite.giveSupportJob(player, getRun().visit, npc, member:getID()), 'refused')
        assert(member:getSubJob() == boss.master, 'not taught')
        assert(#getNpcs('Run_Captive') == 0, 'still there')
        assert(not xi.roguelite.giveSupportJob(player, getRun().visit, npc, member:getID()), 'taught twice')
        assert(not player:getRogueliteUpgrades()[string.format('support_job_%d', boss.master)], 'won for good without a fight')
    end)

    it('has guards that fight together', function()
        enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
        local guards = getEnemies(4)
        local pos    = guards[1]:getPos()
        player:setPos(pos.x + 1, pos.y, pos.z)
        wait(1)
        xi.roguelite.sendBoss(guards[1], player)
        wait(4)
        for _, mob in ipairs(guards) do
            assert(not mob:isAlive() or mob:isEngaged(), 'one only watches')
        end
    end)

    it('never offers a captive who is in the run already, or whom nobody can learn from', function()
        enter({ kind.NOTORIOUS, kind.NOTORIOUS, kind.NOTORIOUS })
        local run     = getRun()
        local numbers = xi.roguelite.listCaptives(player, run)
        assert(#numbers > 10, 'hardly anyone')

        run.plans[8].boss    = numbers[1]
        run.plans[6].captive = { boss = numbers[2] }
        local later          = xi.roguelite.listCaptives(player, run)
        assert(not utils.contains(numbers[1], later) and not utils.contains(numbers[2], later), 'twice in a run')

        stub('xi.roguelite.getMembers', function()
            return { player }
        end)

        for _, number in ipairs(xi.roguelite.listCaptives(player, run)) do
            assert(xi.roguelite.bosses[number].master ~= xi.job.WAR, 'the job of the only member')
        end
    end)

    it('has everything back after a detour', function()
        enter({ kind.NOTORIOUS, kind.OUTPOST, kind.CAPTIVE })
        kill(getEnemies(2))
        wait(3)
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(25)
        player.assert:inZone(areas[1].zone)
        for _, name in ipairs({ 'Run_Coffer', 'Run_Banner', 'Run_Captive' }) do
            assert(#getNpcs(name) == 1, string.format('%d of %s', #getNpcs(name), name))
        end

        local banner = getNpcs('Run_Banner')[1]
        assert(xi.roguelite.getGoals(getRun(), {}, 3)[1]:getID() == banner:getID(), 'the old banner')
    end)
end)
