-----------------------------------
-- Roguelite runs, see docs/roguelite_runs.md
-----------------------------------

local ffi      = require('ffi')
local protocol = require('launcher/addons/roguelite/protocol') -- Of the run window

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

    -- Goes to the first small area that fits, in place of a random one
    local function useSmallArea(fits)
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            if fits(area) then
                getRun().plans[1].area  = area
                getRun().plans[1].start = area.start
                getRun().state          = 1 -- On the way
                player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                wait(20)
                player.assert:inZone(area.zone)
                return area
            end
        end
    end

    -- What the run window does with the packets since the last call. Returns the newest state.
    local function readWindow()
        local read = protocol.new_reader()
        local state
        for _, packet in ipairs(player.packets:getIncoming()) do
            if packet.type == protocol.packet_id then
                local text = read(string.char(unpack(packet.data, 0, packet.size - 1)))
                state      = text and protocol.parse(text) or state
            end
        end

        player.packets:clear()

        return state
    end

    local function sendFromWindow(command)
        local bytes = protocol.pack_command(command)
        player.packets:send(protocol.chat_id, ffi.new('uint8_t[?]', #bytes, bytes), #bytes)
        xi.test.world:tick()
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

    it('leaves a chest and a crystal on open ground, and opens no menu by itself', function()
        local menu = stub('xi.roguelite.openMenu')
        start()
        useSmallArea(function(area)
            return not area.instance
        end)

        kill(getEnemies())
        wait(20)
        menu:called(0)

        for _, name in ipairs({ 'DE_Run_Chest', 'DE_Run_Crystal' }) do
            local npc = assert(player:getZone():queryEntitiesByName(name)[1], string.format('no %s', name))
            assert(player:getZone():isNavigablePoint(npc:getPos()), string.format('%s is in a wall', name))
            assert(player:checkDistance(npc) < 5, string.format('%s is far away', name))
        end
    end)

    it('gives an upgrade from a chest to everyone, once, and in later rooms', function()
        start()
        kill(getEnemies())
        wait(20)

        local chest = assert(getRun().chests[1], 'no chest')
        assert(#chest.options == 3, string.format('%d options', #chest.options))
        assert(chest.options[1] ~= chest.options[2] and chest.options[2] ~= chest.options[3], 'the same option twice')

        local vigor = xi.roguelite.chestUpgrades[1]
        local maxHP = player:getMaxHP()
        assert(xi.roguelite.takeUpgrade(player, chest, vigor), 'could not take it')
        assert(not xi.roguelite.takeUpgrade(player, chest, vigor), 'took it twice')
        assert(player:getMaxHP() > maxHP, 'no more HP')

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        assert(#player:getPartyWithTrusts() == 3, 'the companions are missing')
        for _, member in ipairs(player:getPartyWithTrusts()) do
            assert(member:getMod(xi.mod.HPP) >= 5, string.format('%s lost the upgrade', member:getName()))
            assert(member:getMod(xi.mod.EXP_BONUS) >= xi.roguelite.expPerRoom, string.format('%s has no EXP bonus', member:getName()))
        end
    end)

    it('keeps TP between rooms, but not from before the run', function()
        player:setTP(2000)
        start()
        assert(player:getTP() == 0, string.format('%d TP in the first room', player:getTP()))

        kill(getEnemies())
        wait(20)
        player:setTP(2000)
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        assert(player:getTP() >= 1000, string.format('%d TP in the second room', player:getTP()))
    end)

    it('starts with a chest when an early one was bought', function()
        assert(xi.roguelite.start(player, companions))
        assert(#getRun().chests == 0, 'a chest that nobody bought')
        getRun().earlyChest = true
        wait(12)
        assert(#getRun().chests == 1, string.format('%d chests', #getRun().chests))
        assert(#getEnemies() > 0, 'no enemies')
    end)

    it('leaves a chest for all side objectives, but not for some', function()
        goToRoom(3)
        kill(getEnemies(2))
        kill(getEnemies(3))
        wait(3)
        assert(#getRun().chests == 0, 'a chest too early')
        kill(getEnemies(4))
        wait(5)
        assert(#getRun().chests == 1, string.format('%d chests', #getRun().chests))
    end)

    it('never leaves a treasure casket', function()
        local casket = stub('xi.caskets.spawnCasket')
        goToRoom(3)
        assert(#getEnemies() > 40, string.format('only %d enemies', #getEnemies()))
        for _, mob in ipairs(getEnemies()) do
            mob:setHP(1)
            mob:takeDamage(10, player, xi.attackType.PHYSICAL, xi.damageType.SLASHING)
        end

        wait(3)
        casket:called(0)
    end)

    it('has starting gear that every race and job can wear', function()
        for race = xi.race.HUME_M, xi.race.GALKA do
            for job in pairs(xi.roguelite.startingWeapons) do
                local other = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, race = race, job = job, level = 1 })
                assert(xi.roguelite.giveKit(other), string.format('race %d and job %d lack something', race, job))
                xi.roguelite.takeKit(other)
            end
        end
    end)

    it('dresses everyone for the run, and takes it back', function()
        player:addItem(xi.item.BRONZE_AXE) -- Owned before, so it stays
        start()

        for _ = 1, 2 do
            local party = player:getPartyWithTrusts()
            assert(#party == 3, 'the companions are missing')
            for _, member in ipairs(party) do
                for _, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob())) do
                    assert(member:getEquipID(piece.slot) == piece.item, string.format('%s wears %d in slot %d', member:getName(), member:getEquipID(piece.slot), piece.slot))
                    assert(member:getItemCount(piece.item) == (piece.quantity or 1), string.format('%s has too many of %d', member:getName(), piece.item))
                end
            end

            if getRun().room == 1 then
                kill(getEnemies())
                wait(20)
                assert(xi.roguelite.nextRoom(player), 'could not go on')
                wait(12)
            end
        end

        local party = player:getPartyWithTrusts()
        xi.roguelite.endRun(player)
        for _, member in ipairs(party) do
            for _, piece in ipairs(xi.roguelite.getKit(member:getRace(), member:getMainJob())) do
                if piece.item ~= xi.item.BRONZE_AXE then
                    assert(member:getItemCount(piece.item) == 0, string.format('%s kept %d', member:getName(), piece.item))
                end
            end
        end

        assert(player:getItemCount(xi.item.BRONZE_AXE) == 1, 'took an axe that was there before')
    end)

    it('has defense that is best within the levels of a set', function()
        local clothes = { levels = { 1, 6 }, defense = { 6, 15 } }
        local heavy   = xi.roguelite.armorSets[5]
        for level, defense in pairs({ [1] = 6, [6] = 15, [10] = 15, [11] = 16, [75] = 28 }) do
            assert(xi.roguelite.getSetDefense(clothes, xi.job.WAR, level) == defense, string.format('clothes at level %d', level))
        end

        assert(xi.roguelite.getSetDefense(heavy, xi.job.WAR, 24) == 64, 'the level 15 set at its best')

        -- Each set grows, and all of its pieces are real armor
        for _, set in ipairs(xi.roguelite.armorSets) do
            for _, defense in pairs(set.defenseOf or { set.defense }) do
                assert(defense[1] < defense[2], string.format('%d does not grow', set.items[1]))
            end

            local worn = {}
            for _, itemId in ipairs(set.items) do
                local item = GetReadOnlyItem(itemId)
                assert(item and item:getMod(xi.mod.DEF) > 0, string.format('%d has no defense', itemId))
                assert(not worn[itemId], string.format('%d is in a set twice', itemId))
                worn[itemId] = true
            end
        end
    end)

    it('has the same defense in the item descriptions', function()
        local lines =
        {
            '# Item, lowest and highest defense, first and last of its best levels. The launcher writes them into the game.',
            '# Made by scripts/tests/systems/roguelite/run.lua from scripts/globals/roguelite_armor.lua. Do not edit.',
        }

        local itemIds = {}
        for itemId in pairs(xi.roguelite.getSetOfItem()) do
            table.insert(itemIds, itemId)
        end

        table.sort(itemIds)
        assert(#itemIds > 150, string.format('only %d items', #itemIds))

        for _, itemId in ipairs(itemIds) do
            local entry     = xi.roguelite.getSetOfItem()[itemId]
            local share     = GetReadOnlyItem(itemId):getMod(xi.mod.DEF) / entry.own
            local low, high = math.huge, 0
            for job in pairs(xi.roguelite.archetypeOfJob) do
                local first = xi.roguelite.getSetDefense(entry.set, job, 1)
                if first then
                    low  = math.min(low, first * share)
                    high = math.max(high, xi.roguelite.getSetDefense(entry.set, job, 75) * share)
                end
            end

            table.insert(lines, table.concat({ itemId, math.floor(low + 0.5), math.floor(high + 0.5), entry.set.levels[1], entry.set.levels[2] }, ' '))
        end

        local path     = 'launcher/item_text.txt'
        local expected = string.format('%s\n', table.concat(lines, '\n'))
        local found    = ''
        for line in io.lines(path) do
            found = string.format('%s%s\n', found, line:gsub('\r', ''))
        end

        if found ~= expected then
            io.output(path)
            io.write(expected)
            io.close()
        end

        assert(found == expected, string.format('%s was out of date. It is right now, so commit it.', path))
    end)

    it('raises the defense of worn armor with the level, and only once', function()
        start()
        for _, member in ipairs(player:getPartyWithTrusts()) do
            local before = member:getMod(xi.mod.DEF)
            xi.roguelite.updateArmor(member)
            assert(member:getMod(xi.mod.DEF) == before, string.format('%s gained it twice', member:getName()))
        end

        -- The clothes give 6 defense at level 1
        local bare = player:getMod(xi.mod.DEF)
        player:setLevel(6)
        xi.roguelite.updateArmor(player)
        assert(player:getMod(xi.mod.DEF) == bare + 9, string.format('%d more defense at level 6', player:getMod(xi.mod.DEF) - bare))

        player:unequipItem(xi.slot.BODY)
        xi.roguelite.updateArmor(player)
        assert(player:getMod(xi.mod.DEF) == bare + 9 - 5, string.format('%d more defense without the body', player:getMod(xi.mod.DEF) - bare))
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
            assert(member:getMod(xi.mod.HP) >= 30, string.format('%s has %d extra HP', member:getName(), member:getMod(xi.mod.HP)))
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

        local area = useSmallArea(function(other)
            return other.blocked
        end)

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

    it('shows the run in the window, only once something changes', function()
        sendFromWindow('!run ui 1')
        local state = assert(readWindow(), 'no answer without a run')
        assert(state.idle and string.find(state.party, player:getName(), 1, true), state.party)

        start()
        sendFromWindow('!run ui 1') -- A new zone
        player.packets:clear()
        getRun().upgrades          = { max_hp = 3, exp = 2 }
        getRun().copies.vigor      = 2
        getRun().copies.quickening = 1
        wait(2)

        state = assert(readWindow(), 'no answer in a run')
        assert(string.gsub(state.zone, ' ', '_') == player:getZoneName(), state.zone)
        assert(state.room == 1 and state.rooms == #xi.roguelite.rooms, 'wrong room')
        assert(state.state == protocol.state.FIGHT, 'not in a fight')
        assert(state.objectives[1].left == xi.roguelite.rooms[1].enemies, string.format('%s left', state.objectives[1].left))
        assert(state.objectives[1].point ~= '', 'no direction')
        assert(#state.effects == 2, string.format('%d effects', #state.effects))
        assert(state.effects[1].text == 'Max HP +10%' and state.effects[1].copies == 2, state.effects[1].text)
        assert(state.bought[1] == 'Max HP +30', state.bought[1])
        assert(state.exp == 6, string.format('%s%% EXP', state.exp))
    end)

    it('takes an upgrade and goes on from the window', function()
        start()
        kill(getEnemies())
        wait(20)
        sendFromWindow('!run ui 1')
        wait(2)

        local state = assert(readWindow(), 'no answer')
        assert(state.state == protocol.state.CLEARED and not state.busy, 'not cleared')
        assert(#state.chests == 1 and #state.chests[1].options == 3, 'no chest')

        sendFromWindow('!run pick 1 9')
        assert(not getRun().chests[1].taken, 'took an option that is not there')

        local upgrade = getRun().chests[1].options[2]
        assert(state.chests[1].options[2].name == upgrade.name, 'another option')
        sendFromWindow('!run pick 1 2')
        sendFromWindow('!run pick 1 1')
        wait(2)

        state = assert(readWindow(), 'no news')
        assert(#state.chests == 0, 'the chest is still there')
        assert(#state.effects == 1 and state.effects[1].name == upgrade.name, 'a wrong effect')

        sendFromWindow('!run next')
        assert(getRun().room == 2, 'did not go on')
    end)

    it('sends nothing to a game without the window', function()
        start()
        assert(not readWindow(), 'sent without a window')

        sendFromWindow('!run ui 1')
        wait(2)
        assert(readWindow(), 'nothing sent')
        sendFromWindow('!run ui 0')
        kill(getEnemies())
        wait(5)
        assert(not readWindow(), 'still sent')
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
