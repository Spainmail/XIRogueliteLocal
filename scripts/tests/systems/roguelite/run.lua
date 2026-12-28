-----------------------------------
-- Roguelite runs, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite run', function()
    ---@type CClientEntityPair
    local player
    local companions
    local startMenu

    local function getRun()
        return xi.roguelite.runs[player:getID()]
    end

    -- Zone changes, companions following and the ticks of the run
    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function getEnemies(group)
        local enemies = {}
        local place   = player:getInstance() or player:getZone()
        for _, mob in pairs(place:getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID() and
                (not group or mob:getLocalVar('RogueliteGroup') == group)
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

    local function start()
        local success, reason = xi.roguelite.start(player, companions)
        assert(success, reason)
        wait(12)
        player.assert:inZone(getRun().plans[1].area.zone)
    end

    local function goToRoom(room)
        start()
        getRun().room = room - 1
        getRun().state = 3 -- Cleared
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(10)
        player.assert:inZone(getRun().plans[room].area.zone)
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu') -- Needs a game client
        startMenu = stub('xi.roguelite.openStartMenu')
        companions = player:getCompanions()
        assert(#companions == 2, 'the companions were not made')
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
    end)

    it('starts at level 1 with companions and enemies', function()
        start()

        assert(player:getMainLvl() == 1, 'the player is not level 1')
        assert(#player:getPartyWithTrusts() == 3, string.format('%d in the party', #player:getPartyWithTrusts()))
        for _, companion in ipairs(player:getCompanions()) do
            assert(companion.mainLevel == 1, 'a companion is not level 1')
        end

        assert(#getEnemies() == xi.roguelite.rooms[1].enemies, string.format('%d enemies', #getEnemies()))
        player.assert:hasLocalVar('RogueliteRoom', 1)
    end)

    it('pays for kills and for the room, and gets everyone up', function()
        start()
        player:addRogueliteMerits(1)
        local merits = player:getRogueliteMerits()
        local room   = xi.roguelite.rooms[1]

        for _, member in ipairs(player:getPartyWithTrusts()) do
            if member:isCompanion() then
                member:setHP(0)
            end
        end

        kill(getEnemies())
        wait(20)

        assert(player:getRogueliteMerits() == merits + room.merits, 'wrong merits')
        assert(getRun().points == room.points + room.enemies, string.format('%d job points', getRun().points))
        assert(player:getMainLvl() == room.levelAfter, string.format('level %d', player:getMainLvl()))

        for _, member in ipairs(player:getPartyWithTrusts()) do
            assert(member:getHPP() == 100, string.format('%s has %d%% HP', member:getName(), member:getHPP()))
            assert(member:getMainLvl() == player:getMainLvl(), string.format('%s is level %d', member:getName(), member:getMainLvl()))
        end
    end)

    it('takes the party made in the launcher along', function()
        xi.test.world:saveLauncherParty(player:getID(), {
            { name = 'Mira', race = xi.race.MITHRA, job = xi.job.MNK, position = 1 },
            { name = 'Tora', race = xi.race.TARU_F, job = xi.job.WHM, position = 2 },
        }, 0)
        player:gotoZone(xi.zone.EAST_RONFAURE)
        wait(5)

        companions = { assert(xi.companion.find(player, 'Mira')) }
        start()
        wait(5)

        local names = {}
        for _, member in ipairs(player:getPartyWithTrusts()) do
            table.insert(names, member:getName())
            assert(member:getMainLvl() == 1, string.format('%s is level %d', member:getName(), member:getMainLvl()))
        end

        assert(#names == 2 and names[2] == 'Mira', table.concat(names, ', '))

        -- Private zones too
        getRun().state = 3 -- Cleared
        getRun().room  = 1
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            if area.instance and area ~= getRun().plans[1].area then
                getRun().plans[2].area  = area
                getRun().plans[2].start = area.start
            end
        end

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        assert(player:getInstance(), 'not in a private zone')
        assert(#player:getPartyWithTrusts() == 2, string.format('%d in the party', #player:getPartyWithTrusts()))
        assert(player:getPartyWithTrusts()[2]:getInstance(), 'the companion is not in the private zone')
    end)

    it('offers a run after logging in, and again after a run', function()
        wait(5)
        startMenu:called(1)

        startMenu:clear()
        player:gotoZone(xi.zone.EAST_RONFAURE)
        wait(5)
        startMenu:called(0)

        start()
        startMenu:called(0)
        xi.roguelite.endRun(player)
        wait(8)
        player.assert:inZone(xi.zone.EAST_RONFAURE)
        startMenu:called(1)
    end)

    it('goes through every room and back', function()
        start()

        for number = 1, #xi.roguelite.rooms do
            player.assert:inZone(getRun().plans[number].area.zone)
            assert(not xi.roguelite.nextRoom(player), 'went on before the room was cleared')
            assert(#getEnemies(1) > 0, string.format('no enemies in room %d', number))
            kill(getEnemies(1))
            wait(20)
            assert(xi.roguelite.nextRoom(player), string.format('could not go on from room %d', number))
            wait(12)
        end

        assert(not getRun(), 'the run did not end')
        player.assert:inZone(xi.zone.WEST_RONFAURE)
    end)

    it('pays for optional objectives', function()
        goToRoom(3)
        local points = getRun().points
        kill(getEnemies(2))
        wait(3)
        assert(getRun().points == points + xi.roguelite.pointsPerKill + xi.roguelite.rooms[3].optional, 'wrong job points')
        assert(getRun().state == 2, 'the room was cleared without its main objective')
    end)

    it('is over when everyone is down, but not before', function()
        start()
        player:setHP(0)
        wait(5)
        assert(getRun(), 'over while companions were up')

        for _, member in ipairs(player:getPartyWithTrusts()) do
            member:setHP(0)
        end

        wait(8)
        assert(not getRun(), 'still going')
        assert(player:isAlive(), 'the player is still down')
        assert(player:getCharVar('[Run]Room') == 0)
    end)

    it('uses purchased upgrades', function()
        local success, reason = xi.roguelite.start(player, companions)
        assert(success, reason)
        getRun().upgrades = { max_hp = 3, str = 2 }
        wait(12)

        assert(#player:getPartyWithTrusts() == 3, 'the companions are missing')
        for _, member in ipairs(player:getPartyWithTrusts()) do
            assert(member:getMod(xi.mod.HP) >= xi.roguelite.gearMods[xi.mod.HP] + 30, string.format('%s has %d extra HP', member:getName(), member:getMod(xi.mod.HP)))
            assert(member:getMod(xi.mod.STR) >= 2, string.format('%s has no STR', member:getName()))
        end
    end)

    it('reads what the launcher sold', function()
        assert(xi.roguelite.companionLimit(player) == 2, 'more than two companions without an upgrade')
        xi.test.world:saveLauncherParty(player:getID(), {}, 1)
        assert(player:getRogueliteUpgrades().party_size == 1, 'the rank was not read')
        assert(xi.roguelite.companionLimit(player) == 3, 'no place for a third companion')
    end)

    it('brings back a player who leaves the room', function()
        start()
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(20)
        player.assert:inZone(getRun().plans[1].area.zone)
        assert(#getEnemies() == xi.roguelite.rooms[1].enemies, string.format('%d enemies', #getEnemies()))
    end)

    it('keeps enemies and the player out of closed passages', function()
        start()

        local area
        for _, other in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            if other.blocked then
                area = other
            end
        end

        getRun().plans[1].area  = area
        getRun().plans[1].start = area.start
        getRun().state          = 1 -- On the way
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(20)
        player.assert:inZone(area.zone)

        local passage = area.blocked[2]
        local enemy   = assert(getEnemies()[1], 'no enemies')
        enemy:setPos(passage[1], area.start[2], passage[2])
        player:setPos(passage[1], area.start[2], passage[2])
        wait(2)

        for _, entity in ipairs({ enemy, player }) do
            local pos = entity:getPos()
            assert(math.sqrt((pos.x - passage[1]) ^ 2 + (pos.z - passage[2]) ^ 2) > passage[3], string.format('%s is in the passage', entity:getName()))
        end
    end)

    it('has every enemy on ground that can be reached', function()
        local problems = {}

        for _, areas in pairs(xi.roguelite.areas) do
            for _, area in ipairs(areas) do
                player:gotoZone(area.zone)

                local zone  = GetZone(area.zone)
                local spots = { unpack(area.spots) }
                if area.start then
                    table.insert(spots, area.start)
                end

                for _, entrance in ipairs(area.entrances or {}) do
                    table.insert(spots, entrance.start)
                    table.insert(spots, entrance.objective)
                end

                for _, spot in ipairs(spots) do
                    if not zone:isNavigablePoint({ x = spot[1], y = spot[2], z = spot[3] }) then
                        table.insert(problems, string.format('%s: %.1f, %.1f, %.1f', zone:getName(), spot[1], spot[2], spot[3]))
                    end
                end
            end
        end

        assert(#problems == 0, table.concat(problems, '\n'))
    end)
end)
