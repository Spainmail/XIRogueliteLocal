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
    local bonusObjectives = xi.roguelite.bonusObjectives
    local plateau         = xi.roguelite.areas[xi.roguelite.roomType.OPEN][1] -- La Theine
    local dunes           = xi.roguelite.areas[xi.roguelite.roomType.OPEN][2] -- Valkurm
    local plateauEnemies  = plateau.enemies
    local dunesEnemies    = dunes.enemies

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

    -- openZone is for open areas, in place of a random one
    local function goToRoom(room, openZone)
        start()
        if openZone then
            for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.OPEN]) do
                if area.zone == openZone then
                    getRun().plans[room].area      = area
                    getRun().plans[room].start     = area.entrances[1].start
                    getRun().plans[room].objective = area.entrances[2].objective
                end
            end
        end

        getRun().room = room - 1
        getRun().state = 3 -- Cleared
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(10)
        player.assert:inZone(getRun().plans[room].area.zone)
    end

    -- The other companions can't wear the same as the player
    local function bringThief()
        xi.companion.create(player, 'Rilo', xi.race.HUME_M, xi.job.THF, 1)
        for i, companion in ipairs(player:getCompanions()) do
            if companion.name == 'Rilo' then
                companions = { companion, companions[i == 1 and 2 or 1] }
                return
            end
        end
    end

    -- Goes to the first small area that fits, in place of a random one
    local function useSmallArea(fits)
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            if fits(area) then
                getRun().plans[1].area = area
                xi.roguelite.planSmallRoom(getRun().plans[1])
                getRun().state = 1 -- On the way
                player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                wait(20)
                player.assert:inZone(area.zone)
                return area
            end
        end
    end

    -- What the run window does with the packets since the last call. Returns the newest state, the
    -- big words, the chest whose boon window opened, the place of the arrow, how far away the objectives are, and the long names of enemies.
    local live -- The newest gil, enemies left and who can change. It stays true for the next state.
    local follow -- What the add-on has of the state
    local function readWindow()
        local read = protocol.new_reader()
        local banners = {}
        local state
        local chestIndex
        local mark
        local near = {}
        local names = {}
        for _, packet in ipairs(player.packets:getIncoming()) do
            if packet.type == protocol.packet_id then
                local text = read(string.char(unpack(packet.data, 0, packet.size - 1)))
                local news = text and follow(text)
                if news and news.missing then
                    news = nil -- Lost with a zone. The add-on asks for everything then.
                end

                if news and news.banner then
                    table.insert(banners, news.banner)
                elseif news and news.show then
                    chestIndex = news.show
                elseif news and news.mark then
                    mark = news.mark
                elseif news and news.near then
                    near = news.near
                elseif news and news.live then
                    live = news.live
                elseif news and news.names then
                    names = news.names
                else
                    state = news or state
                end
            end
        end

        player.packets:clear()
        if state then
            protocol.apply(state, live, near)
        end

        return state, table.concat(banners, ' '), chestIndex, mark, near, names
    end

    local function sendFromWindow(command)
        local bytes = protocol.pack_command(command)
        player.packets:send(protocol.chat_id, ffi.new('uint8_t[?]', #bytes, bytes), #bytes)
        xi.test.world:tick()
    end

    before_each(function()
        follow = protocol.new_state()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu') -- Needs a game client
        startMenu = stub('xi.roguelite.openStartMenu')
        companions = player:getCompanions()
        assert(#companions == 2, 'the companions were not made')
        xi.roguelite.bonusObjectives = {} -- Only where a test is about them
        plateau.enemies              = 12 -- A zone only has 512 ids for enemies, and tests don't free them
        dunes.enemies                = 20
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        xi.roguelite.bonusObjectives = bonusObjectives
        plateau.enemies              = plateauEnemies
        dunes.enemies                = dunesEnemies
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, {}, false) -- Later tests can get the same account
    end)

    -- Every room has this one
    local function useBonus(id)
        for _, bonus in ipairs(bonusObjectives) do
            if bonus.id == id then
                xi.roguelite.bonusObjectives = { bonus }
            end
        end
    end

    it('starts at level 1 with companions and enemies', function()
        start()

        assert(player:getMainLvl() == 1, 'the player is not level 1')
        assert(#player:getPartyWithTrusts() == 3, string.format('%d in the party', #player:getPartyWithTrusts()))
        for _, companion in ipairs(player:getCompanions()) do
            assert(companion.mainLevel == 1, 'a companion is not level 1')
        end

        assert(#getEnemies() == xi.roguelite.rooms[1].enemies + xi.roguelite.spareEnemies, string.format('%d enemies', #getEnemies()))
        player.assert:hasLocalVar('RogueliteRoom', 1)
    end)

    it('has no enemies of an earlier run in the same zone', function()
        start()
        local fits = function(area)
            return not area.instance
        end

        local area = useSmallArea(fits)
        assert(#getEnemies() > 0, 'nothing to leave behind')
        xi.roguelite.runs[player:getID()] = nil
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(5)

        start()
        assert(useSmallArea(fits) == area, 'another area')
        assert(#getEnemies() == xi.roguelite.rooms[1].enemies + xi.roguelite.spareEnemies, string.format('%d enemies', #getEnemies()))

        -- Those of a character that is gone would use up the room for new ones
        for _, mob in ipairs(getEnemies()) do
            mob:setLocalVar('RogueliteRun', 1)
        end

        wait(5)
        for _, mob in pairs(player:getZone():getMobs()) do
            assert(not mob:isAlive() or mob:getLocalVar('RogueliteRun') ~= 1, 'still there')
        end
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
        assert(getRun().points == room.points * 1.5 + room.enemies + xi.roguelite.spareEnemies, string.format('%d job points', getRun().points))
        assert(player:getMainLvl() >= room.levelAfter, string.format('level %d', player:getMainLvl()))

        for _, member in ipairs(player:getPartyWithTrusts()) do
            assert(member:getHPP() == 100, string.format('%s has %d%% HP', member:getName(), member:getHPP()))
            assert(member:getMainLvl() >= room.levelAfter, string.format('%s is level %d', member:getName(), member:getMainLvl()))
        end
    end)

    it('leaves HP and MP as they are on the way to the next room', function()
        start()
        kill(getEnemies())
        wait(20)

        local party = player:getPartyWithTrusts()
        for _, member in ipairs(party) do
            member:setHP(member:getMaxHP() - 20)
            member:setMP(0)
        end

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(3) -- Companions rest after that
        for _, member in ipairs(player:getPartyWithTrusts()) do
            assert(member:getHP() < member:getMaxHP(), string.format('%s was healed', member:getName()))
            assert(member:getHP() >= member:getMaxHP() - 20, string.format('%s has %d of %d HP', member:getName(), member:getHP(), member:getMaxHP()))
            assert(member:getMP() == 0, string.format('%s has %d MP', member:getName(), member:getMP()))
        end
    end)

    it('pays more job points for a room that is done fast', function()
        local room  = xi.roguelite.rooms[1]
        local kills = room.enemies + xi.roguelite.spareEnemies
        local limit = 120 + 30 * room.enemies

        -- The share of the time that is over, and the bonus in percent
        for _, case in ipairs({ { 0.2, 50 }, { 0.75, 24 }, { 1.1, 0 } }) do
            start()
            assert(getRun().clock.limit == limit, string.format('%d seconds', getRun().clock.limit))
            getRun().clock.started = getRun().clock.started - limit * case[1]
            kill(getEnemies())
            wait(5)
            local bonus = getRun().points - room.points - kills
            assert(math.abs(bonus - room.points * case[2] / 100) <= 1, string.format('%d more after %d%% of the time', bonus, case[1] * 100))

            -- Nobody has to hurry after that
            local elapsed = xi.roguelite.getElapsed(getRun())
            wait(20)
            assert(xi.roguelite.getElapsed(getRun()) == elapsed, 'the clock goes on')
            xi.roguelite.endRun(player)
            assert(xi.roguelite.confirmResults(player), 'no results')
            wait(5)
        end
    end)

    it('has a bonus objective for the time', function()
        useBonus('clock')
        for _, isFast in ipairs({ true, false }) do
            start()
            local objective = assert(getRun().objectives[5], 'no objective')
            assert(objective.text == 'Beat the clock: finish within 3:20', objective.text)
            getRun().clock.started = getRun().clock.started - (isFast and 100 or 210)
            wait(2)
            kill(getEnemies())
            wait(5)
            assert((objective.done or false) == isFast, isFast and 'not done' or 'done')
            assert((objective.failed or false) ~= isFast, isFast and 'failed' or 'not failed')
            getRun().lastBonus = nil
            xi.roguelite.endRun(player)
            assert(xi.roguelite.confirmResults(player), 'no results')
            wait(5)
        end
    end)

    it('asks for fewer enemies than there are, and the others leave the party alone', function()
        start()
        local enemies = getEnemies()
        local room    = xi.roguelite.rooms[1]
        for _, mob in ipairs(enemies) do
            mob:setMobMod(xi.mobMod.NO_AGGRO, 0)
        end

        for i = 1, room.enemies - 1 do
            enemies[i]:setHP(0)
        end

        wait(3)
        assert(getRun().state == 2 and getRun().objectives[1].needed == 1, 'done too early')
        enemies[room.enemies]:setHP(0)
        wait(3)
        assert(getRun().state == 3, 'not done')

        enemies = getEnemies()
        assert(#enemies == xi.roguelite.spareEnemies, string.format('%d enemies', #enemies))
        for _, mob in ipairs(enemies) do
            assert(mob:getMobMod(xi.mobMod.NO_AGGRO) == 1, 'still attacks')
        end
    end)

    it('gives EXP for a completed room to everyone, also above its lowest level', function()
        start()
        player:setLevel(10)
        kill(getEnemies())
        wait(20)
        assert(player:getMainLvl() >= 10, 'lost levels')
        assert(getRun().expPaid and not getRun().expOwed, 'no EXP')
    end)

    it('has nothing of the zone itself, until the player is gone', function()
        start()
        useSmallArea(function(area)
            return not area.instance
        end)

        local zone = player:getZone()
        local maw
        for _, npc in pairs(zone:getNPCs()) do
            if npc:getName() == 'Seed_Afterglow' then
                maw = npc
            end
        end

        assert(maw:getStatus() == xi.status.DISAPPEAR, 'still there')

        -- They come back after some minutes, but not during a run
        local function countOwn()
            local count = 0
            for _, mob in pairs(zone:getMobs()) do
                if mob:isSpawned() and mob:isAlive() and mob:getLocalVar('RogueliteRun') == 0 then
                    count = count + 1
                end
            end

            return count
        end

        wait(5)
        xi.test.world:skipTime(3600)
        xi.test.world:tick()
        assert(countOwn() == 0, string.format('%d enemies of the zone', countOwn()))

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        wait(10)
        assert(maw:getStatus() == xi.status.NORMAL, 'did not come back')
    end)

    it('shows the results at home after a defeat', function()
        start()
        for _, member in ipairs(player:getPartyWithTrusts()) do
            member:setHP(0)
        end

        wait(12)
        local results = getRun().results
        assert(results and not results.won and results.cleared == 0 and results.zones == #xi.roguelite.rooms, 'wrong results')
        assert(player:isAlive() and player:hasStatusEffect(xi.effect.BIND), 'can walk')
        assert(player:getCharVar('[Run]Room') == 0, 'not safe to leave')

        assert(xi.roguelite.confirmResults(player), 'no way out')
        wait(8)
        assert(not getRun() and not player:hasStatusEffect(xi.effect.BIND), 'still there')
        startMenu:called(1)
    end)

    it('has a bonus objective that fails when someone falls', function()
        useBonus('nobody_falls')
        start()
        local bonus  = getRun().objectives[5]
        local points = getRun().points
        assert(bonus.text == 'Nobody falls', bonus.text)

        kill(getEnemies())
        wait(20)
        assert(bonus.done, 'not done')
        assert(getRun().points == points + 8 + 20 + 10 + 5, string.format('%d job points', getRun().points))
        assert(#getRun().roomChest.options == xi.roguelite.chestOptions + 1, 'no extra option')

        getRun().lastBonus = nil -- Or it isn't picked again
        assert(xi.roguelite.nextRoom(player))
        wait(12)
        bonus = getRun().objectives[5]
        player:getPartyWithTrusts()[2]:setHP(0)
        wait(2)
        assert(bonus.failed and not bonus.done, 'did not fail')
    end)

    it('hides a chest for a bonus objective', function()
        useBonus('secret_chest')
        start()
        local bonus = getRun().objectives[5]
        assert(#getRun().chests == 0, 'not a secret')

        local pos = bonus.chest.npc:getPos()
        player:setPos(pos.x + 12, pos.y, pos.z, 0)
        wait(2)
        assert(string.find(bonus.text, '15 yalms'), bonus.text)
        player:setPos(pos.x + 2, pos.y, pos.z, 0)
        wait(2)
        assert(bonus.done and getRun().chests[1] == bonus.chest, 'not found')
        assert(getRun().state == 2, 'the room was completed')
    end)

    it('asks for a skillchain that the party can make', function()
        useBonus('skillchain')
        goToRoom(2)
        local bonus = assert(getRun().objectives[5], 'no skillchain')
        assert(bonus.text == 'Perform a Detonation skillchain', bonus.text)

        local mob = getEnemies()[1]
        mob:setMaxHP(5000)
        mob:setHP(5000)
        local monk
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            monk = member:getMainJob() == xi.job.MNK and member or monk
        end

        mob:addStatusEffect(xi.effect.SKILLCHAIN, { power = xi.skillchainType.DETONATION, tier = 0, duration = 10, origin = player })
        xi.roguelite.checkWeaponskill(getRun(), mob)
        wait(1)
        assert(not bonus.done, 'done by the first weapon skill')
        mob:delStatusEffect(xi.effect.SKILLCHAIN)

        -- The real thing
        local pos = mob:getPos()
        player:setPos(pos.x + 2, pos.y, pos.z, 128)
        wait(3)
        mob:addStatusEffect(xi.effect.SKILLCHAIN, { power = xi.skillchainType.IMPACTION, tier = 0, duration = 60, origin = monk })
        player:addMod(xi.mod.ACC, 500)
        player:addMod(xi.mod.HP, 500)
        player:setHP(player:getMaxHP())
        player.actions:engage(mob)
        for try = 1, 20 do
            wait(1)
            if not bonus.done then
                -- The enemy walks, and a miss leaves the skillchain unfinished
                if not mob:hasStatusEffect(xi.effect.SKILLCHAIN) then
                    mob:addStatusEffect(xi.effect.SKILLCHAIN, { power = xi.skillchainType.IMPACTION, tier = 0, duration = 60, origin = monk })
                    wait(3)
                end

                -- From either side, in case a wall is in the way
                local side = try % 2 == 0 and 2 or -2
                pos = mob:getPos()
                player:setPos(pos.x + side, pos.y, pos.z, side > 0 and 128 or 0)
                player:setHP(player:getMaxHP())
                player:setTP(3000)
                player.actions:engage(mob)
                player.actions:useWeaponskill(mob, xi.weaponskill.RAGING_AXE)
            end
        end

        assert(bonus.done, 'not seen')
    end)

    it('has a bounty and a room without enemies as bonus objectives', function()
        useBonus('bounty')
        goToRoom(2)
        local bonus  = getRun().objectives[5]
        local bounty = getEnemies(5)
        local room   = xi.roguelite.rooms[2]
        assert(#bounty == 1 and bounty[1]:getMainLvl() == room.levels[2] + 2, 'no bounty')
        local name = string.match(bonus.text, '^Defeat the bounty: (.+)$')
        assert(name and xi.roguelite.shortenName(name) == bounty[1]:getPacketName(), bonus.text)
        kill(bounty)
        wait(3)
        assert(bonus.done and getRun().state == 2, 'not paid')

        useBonus('none_standing')
        kill(getEnemies())
        wait(20)
        assert(xi.roguelite.nextRoom(player))
        getRun().room = 1
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(20)
        bonus = getRun().objectives[5]
        for i, mob in ipairs(getEnemies()) do
            if i > 1 then
                mob:setHP(0)
            end
        end

        wait(3)
        assert(getRun().state == 3 and not bonus.done and bonus.needed == 1, 'done too early')
        kill(getEnemies())
        wait(3)
        assert(bonus.done, 'not done')
    end)

    it('asks for a magic burst only when someone can', function()
        useBonus('magic_burst')
        goToRoom(4)
        assert(not getRun().objectives[5], 'nobody here can cast')

        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        xi.companion.create(player, 'Vivi', xi.race.TARU_M, xi.job.BLM, 1)
        for _, companion in ipairs(player:getCompanions()) do
            if companion.mainJob == xi.job.WHM then
                player:dismissCompanion(companion.id)
            end
        end

        companions = {}
        for _, companion in ipairs(player:getCompanions()) do
            if companion.mainJob ~= xi.job.WHM then
                table.insert(companions, companion)
            end
        end

        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(5)
        start()
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(12) -- Aero comes at level 9
        end

        wait(3)
        getRun().room  = 3
        getRun().state = 3
        assert(xi.roguelite.nextRoom(player))
        wait(10)
        local bonus = assert(getRun().objectives[5], 'nothing for a black mage')

        local mob = getEnemies()[1]
        mob:setMaxHP(5000)
        mob:setHP(5000)
        player:addSpell(xi.magic.spell.AERO)
        local function cast(skillType, element)
            xi.roguelite.checkSpell(getRun(), mob, player, {
                getElement = function()
                    return element
                end,

                getSkillType = function()
                    return skillType
                end,
            })
            wait(1)
        end

        cast(xi.skill.ELEMENTAL_MAGIC, xi.element.WIND)
        assert(not bonus.done, 'no skillchain yet')
        mob:addStatusEffect(xi.effect.SKILLCHAIN, { power = xi.skillchainType.DETONATION, tier = 1, duration = 60, subPower = 1, origin = player })
        cast(xi.skill.ELEMENTAL_MAGIC, xi.element.FIRE)
        cast(xi.skill.ENFEEBLING_MAGIC, xi.element.WIND)
        assert(not bonus.done, 'the wrong spell')
        cast(xi.skill.ELEMENTAL_MAGIC, xi.element.WIND)
        assert(bonus.done, 'not seen')
    end)

    it('has bosses that wait in the middle of each arena, and never the arena of the last run', function()
        local last = 8
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.MINI_BOSS]) do
            start()
            getRun().plans[last].area  = area
            getRun().plans[last].start = area.start
            getRun().plans[last].boss  = 2 -- Shiva. Those that fight together stand around the middle
            getRun().room              = last - 1
            getRun().state             = 3
            assert(xi.roguelite.nextRoom(player), 'could not go on')
            wait(10)
            player.assert:inZone(area.zone)

            local boss    = assert(getEnemies(1)[1], 'no boss')
            local x, _, z = unpack(area.spots[1])
            wait(90)
            local pos = boss:getPos()
            assert(math.abs(pos.x - x) < 0.5 and math.abs(pos.z - z) < 0.5, string.format('%s wandered to %.1f, %.1f', player:getZoneName(), pos.x, pos.z))

            for _ = 1, 20 do
                xi.roguelite.runs[player:getID()] = nil
                player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                wait(2)
                assert(xi.roguelite.start(player, companions))
                assert(getRun().plans[5].area ~= area, 'the arena of the last run')
            end

            xi.roguelite.runs[player:getID()] = nil
            player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
            wait(5)
        end
    end)

    it('has qutrubs with three times the HP, that take twice the damage', function()
        local hard = xi.roguelite.areas[xi.roguelite.roomType.SMALL]
        for _, area in ipairs(hard) do
            for _, name in ipairs(area.hard) do
                if name == 'Qutrub_drk' then
                    goToRoom(4)
                    local run    = getRun()
                    local bounty = xi.roguelite.spawnBounty(player, { room = run.plans[4].room, area = { zone = area.zone, spots = run.plans[4].area.spots, easy = { { zone = area.zone, template = name } }, hard = {} } }, 'Test', 0, 1)
                    assert(bounty:getMaxHP() == bounty:getBaseHP() * 3, string.format('%d HP, %d without the family', bounty:getMaxHP(), bounty:getBaseHP()))
                    assert(bounty:getBaseHP() < 300, string.format('%d HP without the family', bounty:getBaseHP()))
                    assert(bounty:getMod(xi.mod.SLASH_SDT) == 10000, string.format('%d', bounty:getMod(xi.mod.SLASH_SDT)))
                    return
                end
            end
        end

        error('no qutrub')
    end)

    it('has enemies that hit less hard in place of a party that takes less', function()
        start()
        assert(player:getMod(xi.mod.DMG) == 0, 'the party takes less')
        local share = getRun().plans[1].room.enemyDamage
        for _, mob in ipairs(getEnemies()) do
            assert(mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER) == share, string.format('%s has %d', mob:getName(), mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER)))
        end
    end)

    it('has bonus objectives for bosses', function()
        local last = 5
        start()
        getRun().plans[last].boss = 2 -- Shiva
        useBonus('finish')
        getRun().room  = last - 1
        getRun().state = 3
        assert(xi.roguelite.nextRoom(player))
        wait(10)

        local bonus = assert(getRun().objectives[5], 'no objective')
        local boss  = getEnemies(1)[1]
        local pos   = boss:getPos()
        player:setLevel(15)
        player:setPos(pos.x + 2, pos.y, pos.z, 128)
        player:addMod(xi.mod.ACC, 500)
        boss:setMod(xi.mod.UDMGPHYS, 0)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:isCompanion() then
                member:setAutoAttackEnabled(false)
            end
        end

        player.actions:engage(boss)
        for _ = 1, 20 do
            wait(1)
            boss = getEnemies(1)[1]
            if boss and boss:getHP() > 0 then
                boss:setHP(5) -- After the first ordinary hit, which would finish it too
                player:setHP(player:getMaxHP())
                player:setTP(3000)
                player.actions:useWeaponskill(boss, xi.weaponskill.RAGING_AXE)
            end
        end

        assert(getRun().state == 3, 'the boss still stands')
        assert(bonus.done, 'not in style')
    end)

    it('counts what an avatar is weak to', function()
        local last = 5
        useBonus('weakness')
        start()
        player:addSpell(xi.magic.spell.FIRE)
        getRun().plans[last].boss = 2 -- Shiva
        getRun().room  = last - 1
        getRun().state = 3
        assert(xi.roguelite.nextRoom(player))
        wait(10)

        local bonus = assert(getRun().objectives[5], 'no objective')
        local boss  = getEnemies(1)[1]
        local fire  =
        {
            getElement = function()
                return xi.element.FIRE
            end,

            getSkillType = function()
                return xi.skill.ELEMENTAL_MAGIC
            end,
        }

        for i = 1, 3 do
            assert(not bonus.done, 'done too early')
            xi.roguelite.checkSpell(getRun(), boss, player, fire)
            wait(1)
        end

        assert(bonus.done, 'not done')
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
                getRun().plans[2].area = area
                xi.roguelite.planSmallRoom(getRun().plans[2])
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
        assert(xi.roguelite.confirmResults(player), 'no results')
        wait(8)
        player.assert:inZone(xi.zone.EAST_RONFAURE)
        startMenu:called(1)
    end)

    it('goes straight into a run when the launcher asked for it, once', function()
        for index, companion in ipairs(companions) do
            player:callCompanion(companion.id)
            assert(index <= 2)
        end

        player:setCharVar(xi.roguelite.startVar, 1)
        sendFromWindow('!run ui 1')
        assert(readWindow().starting, 'the window offers to start a run')
        wait(20)
        startMenu:called(0)
        assert(getRun(), 'no run')
        player.assert:inZone(getRun().plans[1].area.zone)

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        wait(12)
        assert(not getRun(), 'started another run')
        startMenu:called(1)
    end)

    it('raises support jobs with the main job, and teaches their spells', function()
        player:unlockJob(xi.job.NONE)
        player:changesJob(xi.job.WHM)
        start()
        assert(player:getSubJob() == xi.job.WHM, 'no support job')
        assert(player:getSubLvl() == 1, string.format('support level %d at level 1', player:getSubLvl()))

        player:setLevel(20)
        xi.roguelite.onLevelUp(player)
        assert(player:getSubLvl() == 10, string.format('support level %d at level 20', player:getSubLvl()))
        assert(player:hasSpell(xi.magic.spell.CURE), 'no Cure')
        assert(not player:hasSpell(xi.magic.spell.CURE_IV), 'Cure IV')
    end)

    it('shortens names that the game would cut off', function()
        local names =
        {
            ['Orcish Mesmerizer']      = 'Orc. Mesmerizer',
            ['Jaggedy-Eared Jack']     = 'Jaggedy-E. Jack',
            ['Goblin Thug']            = 'Goblin Thug',
            ['Orcish Champion']        = 'Orcish Champion',
            ['Juu Duzu the Whirlwind'] = 'Juu Duzu the Wh',
        }

        for name, short in pairs(names) do
            local result = xi.roguelite.shortenName(name)
            assert(result == short, string.format('%s became %s', name, result))
        end
    end)

    it('tells the window the whole names of enemies', function()
        local getName = stub('xi.roguelite.shortenName', function(name, limit)
            return limit and 'Orcish Mesmerizer' or 'Orc.'
        end)

        start()
        getName:called()
        xi.roguelite.connectWindow(player, 1)
        wait(3)

        local names = select(6, readWindow())
        for _, mob in ipairs(getEnemies()) do
            local name = names[mob:getTargID()]
            assert(name and name.short == mob:getPacketName() and name.long == 'Orcish Mesmerizer', 'no long name')
        end
    end)

    it('closes the game when asked', function()
        xi.roguelite.connectWindow(player, 1)
        readWindow()
        xi.roguelite.quit(player)
        assert(readWindow().quit, 'the window was not told')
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
            local npc -- An earlier run may have left another one
            for _, other in ipairs(player:getZone():queryEntitiesByName(name)) do
                if not npc or player:checkDistance(other) < player:checkDistance(npc) then
                    npc = other
                end
            end

            assert(npc, string.format('no %s', name))
            assert(player:getZone():isNavigablePoint(npc:getPos()), string.format('%s is in a wall', name))
            assert(player:checkDistance(npc) < 5, string.format('%s is far away', name))
        end
    end)

    it('has open ground for the chests and shops in the middle of each boss arena', function()
        for _, roomType in ipairs({ xi.roguelite.roomType.MINI_BOSS, xi.roguelite.roomType.BOSS }) do
            for _, area in ipairs(xi.roguelite.areas[roomType]) do
                player:gotoZone(area.zone)
                for i, spot in ipairs(xi.roguelite.getArenaSpots(area)) do
                    assert(player:getZone():isNavigablePoint(spot), string.format('place %d in %s is in a wall', i, player:getZoneName()))
                end
            end
        end
    end)

    it('starts with a bag of 80 places', function()
        xi.player.charCreate(player)
        assert(player:getContainerSize(xi.inv.INVENTORY) == 80, string.format('%d places', player:getContainerSize(xi.inv.INVENTORY)))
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

    it('has no traits that were not bought', function()
        start()
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(30) -- Every job has traits by then
        end

        wait(2)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            for name, trait in pairs(xi.trait) do
                assert(not member:hasTrait(trait), string.format('%s has %s', member:getName(), name))
            end
        end

        assert(player:getMod(xi.mod.DOUBLE_ATTACK) == 0, 'Double Attack without a purchase')
    end)

    it('turns bought level bonuses on at their level', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 2, 7, 11, 16, 33 }, false)
        start()
        assert(#getRun().bonuses == 5, string.format('%d bonuses were read', #getRun().bonuses))
        assert(not player:hasTrait(xi.trait.DOUBLE_ATTACK), 'too early')

        player:setLevel(15)
        wait(2)
        assert(player:hasTrait(xi.trait.DOUBLE_ATTACK), 'not learned')
        assert(player:hasTrait(xi.trait.SMITE), 'Smite is not learned')
        assert(player:getMod(xi.mod.DOUBLE_ATTACK) == 1, string.format('Double Attack is %d', player:getMod(xi.mod.DOUBLE_ATTACK)))
        assert(player:getMod(xi.mod.SMITE) == 13, string.format('Smite is %d', player:getMod(xi.mod.SMITE)))

        player:setLevel(16)
        wait(2)
        assert(player:getMod(xi.mod.DOUBLE_ATTACK) == 3, string.format('Double Attack is %d after a level', player:getMod(xi.mod.DOUBLE_ATTACK)))

        -- A new zone makes everyone anew
        getRun().state = 3
        assert(xi.roguelite.nextRoom(player))
        wait(12)
        assert(player:hasTrait(xi.trait.DOUBLE_ATTACK), 'lost in the next room')
        assert(player:getMod(xi.mod.DOUBLE_ATTACK) == 3, string.format('Double Attack is %d in the next room', player:getMod(xi.mod.DOUBLE_ATTACK)))

        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            assert(member:getMainJob() == xi.job.WAR or not member:hasTrait(xi.trait.DOUBLE_ATTACK), 'another job has it')
        end
    end)

    it('counts each bought bonus of a trait as a rank', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 3, 6, 14, 27 }, false)
        start()
        player:setLevel(13)
        wait(2)
        local text = table.concat(xi.roguelite.describeTraits(player, getRun()), ', ')
        assert(player:hasTrait(xi.trait.DEFENSE_BONUS), 'not in the list of the game')
        assert(string.find(text, 'Defense Bonus', 1, true) and not string.find(text, 'Defense Bonus I', 1, true), text)

        sendFromWindow('!run ui 1')
        player:setLevel(27)
        wait(2)
        assert(player:getMod(xi.mod.DEF) > 0)
        local state = assert(readWindow(), 'no news')
        local defense
        for _, trait in ipairs(state.traits) do
            defense = trait.name == 'Defense Bonus III' and trait or defense
        end

        assert(defense, 'not Defense Bonus III')
        local total = 0
        for _, bonus in ipairs(player:getRogueliteBonuses()) do
            total = total + (bonus.effects.Defense or 0)
        end

        assert(defense.text == string.format('Defense +%d', total), string.format('%s, not %d', defense.text, total))
    end)

    it('tells what all ranks of a trait do together', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 1, 4, 13 }, false)
        start()
        player:setLevel(4)
        wait(2)
        local names, effects = xi.roguelite.describeTraits(player, getRun())
        assert(#names == 1 and names[1] == 'Fencer II', table.concat(names, ', '))
        assert(effects[1] == 'Fencer: TP bonus +100; Fencer: critical hit rate +3%', effects[1])
    end)

    it('lets an ordinary enemy drop an accessory, seldom', function()
        start()
        local lucky = false
        stub('math.randomInt', function(low, high)
            return lucky and high and low or high or low
        end)

        kill({ getEnemies()[1] })
        wait(2)
        assert(#getRun().found == 0, 'a drop without luck')

        lucky = true
        kill({ getEnemies()[1] })
        wait(2)
        local entry = assert(getRun().found[1], 'no drop')
        assert(xi.roguelite.getAccessoryOfItem()[entry.item], entry.name)
    end)

    it('has enemies that attack first only if their family does', function()
        plateau.enemies = 50 -- Among a few, there may be no orc
        goToRoom(3, xi.zone.LA_THEINE_PLATEAU)
        for _, member in ipairs(player:getPartyWithTrusts()) do
            if member:getID() ~= player:getID() then
                member:setHP(0)
            end
        end

        player:setLevel(75)
        wait(6) -- Enemies attack nobody at first

        local gentle, orcs, angryOrcs = 0, 0, 0
        for _, mob in ipairs(getEnemies(0)) do
            local name     = mob:getName()
            local isOrc    = string.find(name, 'Orcish') ~= nil
            local isGentle = string.find(name, 'Hare') or string.find(name, 'Sheep') or string.find(name, 'Sapling') or string.find(name, 'Wasp')
            if (isOrc and orcs < 3) or (isGentle and gentle < 3) then
                for _ = 1, 4 do
                    local pos   = mob:getPos()
                    local angle = pos.rot * math.pi / 128
                    player:setHP(player:getMaxHP())
                    player.actions:move(pos.x + 2 * math.cos(angle), pos.y, pos.z - 2 * math.sin(angle))
                    wait(1)
                end

                orcs      = orcs + (isOrc and 1 or 0)
                angryOrcs = angryOrcs + (isOrc and mob:isEngaged() and 1 or 0)
                gentle    = gentle + (isGentle and 1 or 0)
                assert(isOrc or not mob:isEngaged(), string.format('%s attacks', name))
            end
        end

        assert(gentle > 0 and orcs > 0, string.format('%d gentle and %d orcs', gentle, orcs))
        assert(angryOrcs > 0, 'no orc attacks')
    end)

    it('needs its own purchase for a support job', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.THF, { 5, 8 }, true)
        player:changesJob(xi.job.THF)
        start()
        player:setLevel(20)
        player:setsLevel(10)
        wait(2)
        assert(player:getMod(xi.mod.TRIPLE_ATTACK) == 1, 'nothing from the support job')
        assert(player:hasTrait(xi.trait.GILFINDER), 'Gilfinder is not learned')

        for _, bonus in ipairs(getRun().bonuses) do
            bonus.support = false
        end

        player:setLevel(21)
        wait(2)
        assert(player:getMod(xi.mod.TRIPLE_ATTACK) == 0, 'the purchase for the main job counts')
        assert(not player:hasTrait(xi.trait.GILFINDER), 'still learned')
    end)

    it('leaves gear for each bonus objective of an open area, and seldom a boon chest', function()
        goToRoom(3)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(math.max(7, member:getMainLvl()))
        end

        local lucky = false
        stub('math.randomInt', function(low, high)
            if lucky then
                return high and low or 1
            end

            return high or low
        end)

        kill(getEnemies(2))
        wait(3)
        assert(#getRun().gearChests == 1, string.format('%d gear chests', #getRun().gearChests))
        assert(#getRun().gearChests[1].pieces == 1, 'the wrong number of pieces')
        assert(#getRun().chests == 0, 'a boon chest without luck')

        lucky = true
        kill(getEnemies(3))
        wait(3)
        assert(#getRun().gearChests == 2, string.format('%d gear chests after two', #getRun().gearChests))
        assert(#getRun().chests == 1, 'no boon chest with luck')
    end)

    it('never leaves a treasure casket', function()
        local casket = stub('xi.caskets.spawnCasket')
        goToRoom(3, xi.zone.LA_THEINE_PLATEAU)
        assert(#getEnemies() > 12, string.format('only %d enemies', #getEnemies()))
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

    it('dresses everyone for the run, and leaves only the starting gear after it', function()
        player:addItem(xi.item.BRONZE_AXE) -- Owned before
        player:addItem(xi.item.FIRE_CRYSTAL)
        start()

        -- They would wear what an enemy drops
        local chance = xi.roguelite.enemyAccessoryChance
        xi.roguelite.enemyAccessoryChance = 0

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

        xi.roguelite.enemyAccessoryChance = chance

        local party = player:getPartyWithTrusts()
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        for _, member in ipairs(party) do
            local kit = xi.roguelite.getKit(member:getRace(), member:getMainJob())
            for _, piece in ipairs(kit) do
                assert(member:getEquipID(piece.slot) == piece.item, string.format('%s does not wear %d after the run', member:getName(), piece.item))
            end

            local left = member:getContainerSize(xi.inv.INVENTORY) - member:getFreeSlotsCount(xi.inv.INVENTORY)
            assert(left == #kit, string.format('%s has %d items after the run', member:getName(), left))
        end

        -- After a login, only if the player left during the results
        for startOver = 0, 1 do
            player:addItem(xi.item.FIRE_CRYSTAL)
            player:setCharVar(xi.roguelite.startOverVar, startOver)
            xi.roguelite.onGameIn(player, false)
            assert(player:hasItem(xi.item.FIRE_CRYSTAL) == (startOver == 0), string.format('wrong items after a login with %d', startOver))
            assert(player:getCharVar(xi.roguelite.startOverVar) == 0, 'would be emptied again')
        end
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

    it('has augments that do what their text says, also twice', function()
        local mods =
        {
            STR                 = xi.mod.STR,
            DEX                 = xi.mod.DEX,
            VIT                 = xi.mod.VIT,
            AGI                 = xi.mod.AGI,
            INT                 = xi.mod.INT,
            MND                 = xi.mod.MND,
            HP                  = xi.mod.HP,
            MP                  = xi.mod.MP,
            ACCURACY            = xi.mod.ACC,
            CHR                 = xi.mod.CHR,
            RANGED_ACCURACY     = xi.mod.RACC,
            EVASION             = xi.mod.EVA,
            MAGIC_EVASION       = xi.mod.MEVA,
            ATTACK              = xi.mod.ATT,
            RANGED_ATTACK       = xi.mod.RATT,
            MAGIC_ACCURACY      = xi.mod.MACC,
            MAGIC_ATTACK        = xi.mod.MATT,
            DOUBLE_ATTACK       = xi.mod.DOUBLE_ATTACK,
            TRIPLE_ATTACK       = xi.mod.TRIPLE_ATTACK,
            CRITICAL_HIT_RATE   = xi.mod.CRITHITRATE,
            CRITICAL_HIT_DAMAGE = xi.mod.CRIT_DMG_INCREASE,
            WEAPON_SKILL_DAMAGE = xi.mod.ALL_WSDMG_ALL_HITS,
            DUAL_WIELD          = xi.mod.DUAL_WIELD,
            COUNTER             = xi.mod.COUNTER,
            KICK_ATTACKS        = xi.mod.KICK_ATTACK_RATE,
            MARTIAL_ARTS        = xi.mod.MARTIAL_ARTS,
            STORE_TP            = xi.mod.STORETP,
            SUBTLE_BLOW         = xi.mod.SUBTLE_BLOW,
            PHYSICAL_DAMAGE     = xi.mod.DMGPHYS,
            ENMITY_UP           = xi.mod.ENMITY,
            ENMITY_DOWN         = xi.mod.ENMITY,
            SNAPSHOT            = xi.mod.SNAPSHOT,
            RAPID_SHOT          = xi.mod.RAPID_SHOT,
            BARRAGE             = xi.mod.BARRAGE_COUNT,
            CURE_POTENCY        = xi.mod.CURE_POTENCY,
            CURE_CASTING_TIME   = xi.mod.CURE_CAST_TIME,
            FAST_CAST           = xi.mod.FASTCAST,
            CONSERVE_MP         = xi.mod.CONSERVE_MP,
            REFRESH             = xi.mod.REFRESH,
            MAGIC_BURST_DAMAGE  = xi.mod.MAGIC_BURST_BONUS_CAPPED,
            DRAIN_POTENCY       = xi.mod.ENH_DRAIN_ASPIR,
            HASTE               = xi.mod.HASTE_GEAR,
            MAGIC_DAMAGE        = xi.mod.MAGIC_DAMAGE,
            DELAY               = xi.mod.DELAYP,
            TP_BONUS            = xi.mod.TP_BONUS,
            ENSPELL_DAMAGE      = xi.mod.ENSPELL_DMG_BONUS,
        }

        local steps = { PHYSICAL_DAMAGE = -100, ENMITY_DOWN = -1, DELAY = -1, HASTE = 100 }
        local item  = xi.item.LEATHER_VEST
        player:setLevel(10)
        for name, augment in pairs(xi.roguelite.augments) do
            -- The damage of a weapon only counts on the weapon, see weapons.lua
            if not augment.valuesOfType then
                local mod    = assert(mods[name], string.format('no modifier for %s', name))
                local before = player:getMod(mod)
                local first  = 3 * (augment.perStep or 1)
                local second = augment.next and 45 or augment.perStep or 1

                assert(player:addItem({ id = item, silent = true, exdata = xi.roguelite.packAugments({ { name = name, value = first }, { name = name, value = second } }) }))
                player:equipItem(item, xi.inv.INVENTORY, xi.slot.BODY)
                local change = player:getMod(mod) - before
                assert(change == (first + second) * (steps[name] or 1), string.format('%s changes by %d', name, change))
                player:unequipItem(xi.slot.BODY)
                player:delItem(item, 1)
            end
        end
    end)

    it('rolls augments within the rules', function()
        local setLevels = { [7] = 1, [15] = 2, [25] = 2, [35] = 2, [45] = 3, [55] = 3, [68] = 4 }
        for job in pairs(xi.roguelite.startingWeapons) do
            player:changeJob(job)
            player:setLevel(10)
            local lists = xi.roguelite.getArmorAugments(job)
            for setLevel, amount in pairs(setLevels) do
                for _ = 1, 30 do
                    local augments = xi.roguelite.rollAugments(player, xi.slot.BODY, setLevel)
                    assert(#augments == amount, string.format('%d augments at level %d', #augments, setLevel))

                    local times   = {}
                    local special = 0
                    for _, entry in ipairs(augments) do
                        local isBasic      = xi.roguelite.isPlainStat(entry.name)
                        times[entry.name]  = (times[entry.name] or 0) + 1
                        special            = special + (isBasic and 0 or 1)
                        assert(times[entry.name] <= (isBasic and 2 or 1), string.format('%s is there too often', entry.name))
                        assert(isBasic or entry.name == 'HASTE' or utils.contains(entry.name, lists.special), string.format('%s does not suit the job', entry.name))
                    end

                    assert(special <= (setLevel >= 68 and 2 or setLevel >= 15 and 1 or 0), 'too many special augments')
                    assert(setLevel < 45 or special >= 1, 'no special augment')
                    assert(setLevel >= 55 or not times.HASTE, 'Haste too early')
                    assert(xi.roguelite.describeAugments(augments) ~= '', 'no text')
                end
            end
        end
    end)

    it('can roll any plain stat for any job, but companions only want those they can use', function()
        player:changeJob(xi.job.WAR)
        player:setLevel(75)
        local axe    = { item = xi.item.BRONZE_AXE, slot = xi.slot.MAIN, kind = xi.roguelite.weaponType.AXE, level = 68 }
        local rolled = { {}, {} }
        for _ = 1, 400 do
            for i, augments in ipairs({ xi.roguelite.rollAugments(player, xi.slot.BODY, 68), xi.roguelite.rollWeaponAugments(player, axe) }) do
                for _, entry in ipairs(augments) do
                    rolled[i][entry.name] = true
                end
            end
        end

        for _, name in ipairs(xi.roguelite.plainStats) do
            assert(rolled[1][name] and rolled[2][name], string.format('never %s', name))
        end

        assert(rolled[2].DAMAGE and not rolled[1].DAMAGE and not rolled[2].MAGIC_DAMAGE, 'the wrong damage')

        local none = xi.roguelite.getWeaponWorth(xi.job.WAR, axe.item, {})
        assert(xi.roguelite.getWeaponWorth(xi.job.WAR, axe.item, { { name = 'INT', value = 6 } }) == none, 'a warrior wants INT')
        assert(xi.roguelite.getWeaponWorth(xi.job.WAR, axe.item, { { name = 'STR', value = 6 } }) > none, 'a warrior does not want STR')
    end)

    it('has nothing in the lists of augments that a job can never roll', function()
        for job in pairs(xi.roguelite.startingWeapons) do
            player:changeJob(job)
            player:setLevel(75)
            local lists = xi.roguelite.jobAugments[job]
            for _, name in ipairs(xi.roguelite.plainStats) do
                assert(xi.roguelite.getAugmentRange(name, player, xi.slot.HANDS, 1), string.format('%s of job %d', name, job))
            end

            for _, name in ipairs(lists and lists.special or {}) do
                local range = xi.roguelite.getAugmentRange(name, player, xi.slot.HANDS, 5) or xi.roguelite.getAugmentRange(name, player, xi.slot.BODY, 5)
                assert(range, string.format('%s of job %d', name, job))
            end

            for kind, weaponLists in pairs(xi.roguelite.jobWeaponAugments[job] or {}) do
                for _, name in ipairs(weaponLists.special) do
                    assert(xi.roguelite.getAugmentRange(name, player, xi.slot.MAIN, 5, kind), string.format('%s of job %d on weapon type %d', name, job, kind))
                end
            end
        end
    end)

    it('gives armor to the whole party from a gear chest', function()
        bringThief()
        goToRoom(2)
        assert(#getRun().gearChests == 0, 'a gear chest too early')
        kill(getEnemies())
        wait(20)

        local run   = getRun()
        local chest = assert(run.gearChests[1], 'no gear chest')
        assert(#chest.pieces == xi.roguelite.weaponsPerChest + xi.roguelite.armorPerChest + xi.roguelite.accessoriesPerChest, string.format('%d pieces', #chest.pieces))
        assert(player:getZone():queryEntitiesByName('DE_Run_Gear_Chest')[1] or player:getInstance(), 'nothing to open')

        -- The same piece for everyone who can wear it
        local vest = { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', rated = {}, augments = { { name = 'HP', value = 5 } } }
        chest.pieces = { vest }
        run.found    = {} -- Enemies can drop accessories
        xi.roguelite.openGearChest(player, chest)
        xi.roguelite.openGearChest(player, chest)
        assert(#run.found == 1, string.format('found %d', #run.found))
        assert(player:getEquipID(xi.slot.BODY) ~= vest.item, 'the player decides for themselves')

        local wearers = 0
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:isCompanion() and member:canEquipItem(vest.item, true) then
                assert(member:getEquipID(xi.slot.BODY) == vest.item, string.format('%s does not wear it', member:getName()))
                wearers = wearers + 1
            end
        end

        assert(wearers > 0, 'nobody can wear it')

        -- The player has it in the bag, and one more of the same name fits beside it
        assert(not xi.roguelite.wearFound(player, run, vest), 'the player uses the menu of the game')
        table.insert(run.found, { item = vest.item, slot = vest.slot, name = vest.name, rated = {}, augments = { { name = 'HP', value = 8 } } })
        wait(3)
        assert(#player:findItems(vest.item, xi.inv.INVENTORY) == 2, string.format('%d in the bag', #player:findItems(vest.item, xi.inv.INVENTORY)))

        local maxHP = player:getMaxHP()
        player:equipItem(vest.item, xi.inv.INVENTORY, vest.slot)
        assert(player:getMaxHP() == maxHP + 5, string.format('%d more HP', player:getMaxHP() - maxHP))

        -- It is still there in the next room. Nothing is left after the run.
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        assert(player:getEquipID(xi.slot.BODY) == vest.item, 'lost on the way')
        assert(#player:findItems(vest.item, xi.inv.INVENTORY) == 2, 'not the same bag')
        assert(player:addItem({ id = vest.item, silent = true }))

        local members = xi.roguelite.getMembers(player)
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        for _, member in ipairs(members) do
            assert(not member:hasItem(vest.item), string.format('%s has %d', member:getName(), member:getItemCount(vest.item)))
        end
    end)

    it('waits for room in the bag, and never gives two of a rare piece', function()
        goToRoom(2)
        local run  = getRun()
        local mask = xi.item.ENYOS_MASK
        for value = 1, 2 do
            table.insert(run.found, { item = mask, slot = xi.slot.HEAD, name = 'Enyos Mask', rated = {}, augments = { { name = 'HP', value = value } } })
        end

        while player:getFreeSlotsCount() > 0 do
            assert(player:addItem({ id = xi.item.FIRE_CRYSTAL, quantity = 12, silent = true }))
        end

        wait(2)
        assert(not run.found[1].inBag and not player:hasItem(mask), 'there was no room')

        player:delItem(xi.item.FIRE_CRYSTAL, 12)
        player:delItem(xi.item.FIRE_CRYSTAL, 12)
        wait(2)
        assert(run.found[1].inBag and not run.found[2].inBag, 'the first one only')
        assert(player:getItemCount(mask) == 1, string.format('%d masks', player:getItemCount(mask)))
    end)

    it('has accessories that exist, with a normal version first', function()
        local slotOf = { [xi.slot.NECK] = 0x200, [xi.slot.WAIST] = 0x400, [xi.slot.EAR1] = 0x1800, [xi.slot.RING1] = 0x6000, [xi.slot.BACK] = 0x8000 }
        local normal, hq = 0, 0
        for i, piece in ipairs(xi.roguelite.accessories) do
            assert(slotOf[piece.slots[1]], string.format('piece %d has the wrong slot', i))
            for n, itemId in ipairs(piece.items) do
                local item = assert(GetReadOnlyItem(itemId), string.format('piece %d has no item %d', i, n))
                assert(item:getReqLvl() <= 18 and item:getReqLvl() <= (piece.lastLevel or 75), item:getName())
                assert(xi.roguelite.describeAccessory(itemId) ~= '', item:getName())
            end

            normal = normal + 1
            hq     = hq + #piece.items - 1
        end

        assert(normal == 35 and hq == 20, string.format('%d normal and %d HQ', normal, hq))
        assert(xi.roguelite.describeAccessory(xi.item.PURPLE_BELT) == 'DEF:2, STR+3, Haste+4%', xi.roguelite.describeAccessory(xi.item.PURPLE_BELT))
        assert(xi.roguelite.describeAccessory(xi.item.BONE_RING) == 'Accuracy-2, Ranged Accuracy+2', xi.roguelite.describeAccessory(xi.item.BONE_RING))
    end)

    it('finds accessories within the rules', function()
        start()
        local members = { player }
        local found   = {}
        local level   = 10
        player:changeJob(xi.job.WAR)
        player:setLevel(level)
        for i = 1, 60 do
            local entry = xi.roguelite.rollAccessory(members, found)
            if not entry then
                break
            end

            local piece = xi.roguelite.getAccessoryOfItem()[entry.item]
            assert(player:canEquipItem(entry.item) and entry.level <= level + xi.roguelite.levelsAhead, entry.name)
            assert(xi.roguelite.getAccessoryWorth(xi.job.WAR, entry.item) > 0, string.format('%s is of no use', entry.name))
            for _, other in ipairs(found) do
                assert(other.item ~= entry.item and other.item ~= piece.items[2], string.format('%s came twice', entry.name))
            end

            -- Seven slots, and each is filled before any gets a second piece
            local same = 0
            for _, other in ipairs(found) do
                same = same + (other.slot == entry.slot and 1 or 0)
            end

            assert(i > 7 or same < #piece.slots, string.format('%s does not fill a slot', entry.name))
            table.insert(found, entry)
        end

        assert(#found > 7, string.format('only %d', #found))
        assert(not xi.roguelite.rollAccessory(members, found), 'there was one more')

        -- Pieces with nothing but defense stop first, and all of these by level 31
        player:setLevel(16)
        for _ = 1, 40 do
            assert(xi.roguelite.getAccessoryOfItem()[xi.roguelite.rollAccessory(members, {}).item].lastLevel > 15, 'too late for it')
        end

        player:setLevel(31)
        assert(not xi.roguelite.rollAccessory(members, {}), 'nothing should be left')
    end)

    it('gives accessories to everyone, with a second earring and ring for companions', function()
        goToRoom(2)
        local run = getRun()

        -- They would wear what an enemy drops
        local chance = xi.roguelite.enemyAccessoryChance
        xi.roguelite.enemyAccessoryChance = 0
        kill(getEnemies())
        wait(20)
        xi.roguelite.enemyAccessoryChance = chance
        run.found = {}

        local companion
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(18)
            if member:isCompanion() then
                companion = member
            end
        end

        -- Of use to every job
        local function find(itemId)
            local entry = { item = itemId, slot = xi.roguelite.getAccessoryOfItem()[itemId].slots[1], name = xi.roguelite.getItemName(itemId), rated = {}, augments = {}, text = xi.roguelite.describeAccessory(itemId) }
            table.insert(run.found, entry)
            wait(2)

            return entry
        end

        assert(player:addItem({ id = xi.item.LEATHER_RING, silent = true })) -- Their own
        local leather = find(xi.item.LEATHER_RING)
        local bomb    = find(xi.item.BOMB_RING)
        assert(companion:getEquipID(xi.slot.RING1) == leather.item and companion:getEquipID(xi.slot.RING2) == bomb.item, 'does not wear both')
        assert(leather.inBag and bomb.inBag and player:getItemCount(leather.item) == 1 and player:getItemCount(bomb.item) == 1, 'not in the bag')

        -- The HQ version goes where the normal one was
        local better = find(xi.item.LEATHER_RING_P1)
        assert(companion:getEquipID(xi.slot.RING1) == better.item and companion:getEquipID(xi.slot.RING2) == bomb.item, 'wrong place')
        assert(not companion:hasItem(leather.item), 'kept the normal one')

        -- The player chooses a slot
        assert(xi.roguelite.wearFound(companion, run, bomb, xi.slot.RING1), 'could not choose')
        assert(xi.roguelite.getWornSlot(companion, run, bomb) == xi.slot.RING1 and companion:getItemCount(bomb.item) == 1, 'not on the other finger')
        assert(xi.roguelite.wearFound(companion, run, leather, xi.slot.RING2), 'could not choose')
        assert(companion:getEquipID(xi.slot.RING2) == leather.item, 'chose another slot')

        local companionId = companion:getID()
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        companion = GetPlayerByID(companionId)
        assert(companion:getEquipID(xi.slot.RING1) == bomb.item and xi.roguelite.getWornSlot(companion, run, bomb) == xi.slot.RING1, 'lost on the way')

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        for _, itemId in ipairs({ bomb.item, leather.item, better.item }) do
            assert(not player:hasItem(itemId), string.format('the player has %d', itemId))
            assert(not companion:hasItem(itemId), string.format('the companion has %d', itemId))
        end
    end)

    it('lets a companion swap once for something better, and keeps the choice of the player', function()
        bringThief()
        goToRoom(2)
        local run = getRun()
        local companion
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(7)
            if member:isCompanion() and member:canEquipItem(xi.item.LEATHER_VEST, true) then
                companion = member
            end
        end

        kill(getEnemies())
        wait(20)
        run.found = {}

        local function find(value)
            local entry = { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', rated = {}, augments = { { name = 'HP', value = value } } }
            table.insert(run.found, entry)
            wait(2)

            return entry
        end

        local first  = find(8)
        local worse  = find(4)
        local better = find(16)
        assert(xi.roguelite.getWornFound(companion, run, xi.slot.BODY) == better, 'does not wear the best')
        assert(xi.roguelite.wearFound(companion, run, worse), 'could not choose')
        wait(3)
        assert(xi.roguelite.getWornFound(companion, run, xi.slot.BODY) == worse, 'did not keep the choice')
        assert(first.rated[companion:getID()], 'did not look at it')
    end)

    it('goes through every room and back', function()
        start()

        for number = 1, #xi.roguelite.rooms do
            player.assert:inZone(getRun().plans[number].area.zone)
            assert(not xi.roguelite.nextRoom(player), 'went on before the room was cleared')
            assert(#getEnemies(1) > 0, string.format('no enemies in room %d', number))
            kill(getEnemies(1))
            wait(20)

            -- The boss of the chapter comes back
            for _, mob in ipairs(getEnemies(1)) do
                if getRun().state == 2 then
                    mob:setUnkillable(false)
                    mob:setHP(0)
                    wait(20)
                end
            end

            assert(xi.roguelite.nextRoom(player), string.format('could not go on from room %d', number))
            wait(12)
        end

        assert(getRun().results.won, 'not won')
        assert(player:hasStatusEffect(xi.effect.BIND), 'can walk')
        assert(xi.roguelite.confirmResults(player), 'no results')
        wait(12)
        assert(not getRun(), 'the run did not end')
        player.assert:inZone(xi.zone.WEST_RONFAURE)
    end)

    it('never uses an area or a boss twice in a run', function()
        start()
        for _, plan in ipairs(getRun().plans) do
            for _, other in ipairs(getRun().plans) do
                if plan ~= other then
                    assert(plan.area ~= other.area, string.format('zone %d twice', plan.area.zone))
                    assert(not plan.boss or plan.boss ~= other.boss, 'the same boss twice')
                end
            end
        end
    end)

    it('does not begin with the last open area of the run before, but can come back to it', function()
        local lastZone = xi.zone.VALKURM_DUNES
        local thirds   = {}
        for _ = 1, 40 do
            local areas = xi.roguelite.areas[xi.roguelite.roomType.OPEN]
            for number, area in ipairs(areas) do
                SetServerVariable(string.format('[Run]SeenArea%d_%d', xi.roguelite.roomType.OPEN, number), area.zone == lastZone and 1 or 0)
            end

            assert(xi.roguelite.start(player, companions))
            local plans = getRun().plans
            assert(plans[3].area.zone ~= lastZone, 'the same open area first')
            thirds[plans[9].area.zone]        = true
            xi.roguelite.runs[player:getID()] = nil
        end

        assert(thirds[lastZone], 'never the last one of the run before')
        assert(utils.sum(thirds, function(isUsed)
            return isUsed and 1 or 0
        end) == 3, 'the third open area does not change')
    end)

    it('meets every mini-boss before one comes back, over several runs', function()
        for number = 1, #xi.roguelite.bosses do
            SetServerVariable(string.format('[Run]SeenBoss%d', number), 0)
        end

        local chance              = xi.roguelite.masterChance
        xi.roguelite.masterChance = 0
        local amount = #xi.roguelite.listBosses(5, {})
        local met    = {}
        for i = 1, amount do
            goToRoom(5)
            local boss = getRun().plans[5].boss
            assert(not met[boss], string.format('boss %d again in run %d', boss, i))
            met[boss] = true

            xi.roguelite.runs[player:getID()] = nil
            player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
            wait(5)
            if i == amount then
                assert(xi.roguelite.start(player, companions))
                assert(getRun().plans[5].boss ~= boss, 'the last one right away')
            end
        end

        xi.roguelite.masterChance = chance
    end)

    it('lets the player move in Nyzul Isle', function()
        start()
        useSmallArea(function(area)
            return area.zone == xi.zone.NYZUL_ISLE
        end)

        assert(not player:isInEvent(), 'in an event')
    end)

    it('has something to fight everywhere in La Theine Plateau and Valkurm Dunes', function()
        plateau.enemies = plateauEnemies
        dunes.enemies   = dunesEnemies
        for _, area in ipairs({ plateau, dunes }) do
            goToRoom(3, area.zone)
            assert(#getEnemies(0) == area.enemies, string.format('%d enemies', #getEnemies(0)))
            local enemies = getEnemies() -- At some spots there is a bonus objective

            for _, spot in ipairs(area.spots) do
                local nearest = 1000
                for _, mob in ipairs(enemies) do
                    local pos = mob:getPos()
                    nearest   = math.min(nearest, math.sqrt((pos.x - spot[1]) ^ 2 + (pos.z - spot[3]) ^ 2))
                end

                assert(nearest < 40, string.format('%s: nothing within %d yalms of %d, %d', player:getZoneName(), nearest, spot[1], spot[3]))
            end

            xi.roguelite.runs[player:getID()] = nil
            player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
            wait(12)
        end
    end)

    it('has stronger enemies in later open areas, also undead by day', function()
        dunes.enemies = dunesEnemies -- Among a few, there may be no undead
        goToRoom(9, xi.zone.VALKURM_DUNES)
        local names = {}
        for _, mob in ipairs(getEnemies()) do
            names[mob:getName()] = true
        end

        assert(names.DE_Run_Bogy or names.DE_Run_Ghoul_war or names.DE_Run_Ghoul_blm, 'no undead')

        -- In the original game undead of this zone are only there at night
        local amount = #getEnemies()
        xi.test.world:setVanaTime(3, 58)
        wait(20)
        xi.test.world:setVanaTime(12, 0)
        wait(20)
        assert(#getEnemies() == amount, string.format('%d of %d left at noon', #getEnemies(), amount))

        for id = 1, 4 do
            local template = string.gsub(getEnemies(id)[1]:getName(), '^DE_Run_', '')
            local isListed = false
            for _, enemy in ipairs(getRun().plans[getRun().room].area.notorious[3]) do
                isListed = isListed or enemy.template == template
            end

            assert(isListed, string.format('%s is from another room', template))
        end
    end)

    it('plays battle music in a town', function()
        goToRoom(3, xi.zone.EASTERN_ADOULIN)
        local slots = {}
        for _, packet in ipairs(player.packets:getIncoming()) do
            if packet.type == 0x05F then
                slots[packet.data[4] + 256 * packet.data[5]] = packet.data[6] + 256 * packet.data[7]
            end
        end

        local music = getRun().plans[3].area.music
        assert(music and slots[xi.musicSlot.COMBAT_SOLO] == music and slots[xi.musicSlot.COMBAT_PARTY] == music, 'the music of the town')
    end)

    it('has notorious monsters of its own in each open area, early and late', function()
        local seen = {}
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.OPEN]) do
            for tier, enemies in ipairs(area.notorious) do
                assert(#enemies > 5, 'not enough variety')
                for first = 1, #enemies, 4 do
                    local group = {}
                    for i = 0, 3 do -- The last group takes some from the start of the list again
                        table.insert(group, enemies[(first + i - 1) % #enemies + 1])
                    end

                    start()
                    local number   = tier * 3
                    local plan     = getRun().plans[number]
                    local entrance = area.entrances[1]
                    plan.area      = setmetatable({ enemies = 4, notorious = { [tier] = group } }, { __index = area })
                    plan.start     = entrance.start
                    plan.objective = entrance.objective
                    getRun().room  = number - 1
                    getRun().state = 3 -- Cleared
                    assert(xi.roguelite.nextRoom(player), 'could not go on')
                    wait(10)
                    player.assert:inZone(area.zone)

                    local names = {}
                    for id = 1, 4 do
                        local mob = assert(getEnemies(id)[1], 'an enemy is missing')
                        names[mob:getName()] = true
                        assert(mob:getModelId() > 0, string.format('%s has no looks', mob:getName()))
                    end

                    for _, enemy in ipairs(group) do
                        assert(names[string.format('DE_Run_%s', enemy.template)], string.format('%s is missing', enemy.template))
                        local other = seen[enemy.template]
                        assert(not other or other == area.zone, string.format('%s is in two areas', enemy.template))
                        seen[enemy.template] = area.zone
                    end

                    xi.roguelite.runs[player:getID()] = nil
                    player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                    wait(12)
                end
            end
        end
    end)

    it('pays more merits for the first win of the chapter, once', function()
        local lastRoom = xi.roguelite.rooms[#xi.roguelite.rooms]
        for i = 1, 2 do
            goToRoom(#xi.roguelite.rooms)
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                member:setLevel(75)
            end

            for _ = 1, 2 do
                for _, mob in ipairs(getEnemies(1)) do
                    mob:setUnkillable(false)
                    mob:setHP(0)
                end

                wait(6)
            end

            local expected = lastRoom.merits + (i == 1 and xi.roguelite.firstWinMerits or 0)
            assert(getRun().state == 3, string.format('state %d in run %d', getRun().state, i))
            assert(getRun().merits == expected, string.format('%d merits in place of %d', getRun().merits, expected))
            xi.roguelite.runs[player:getID()] = nil
            player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
            wait(12)
        end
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

        wait(12)
        assert(getRun().results, 'still going')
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

    it('has shorter two-hour abilities when they are bought', function()
        player:changeJob(xi.job.WAR)
        assert(xi.roguelite.start(player, companions))
        getRun().upgrades = { two_hour_recast = 3 }
        wait(12)

        player.actions:useAbility(player, xi.jobAbility.MIGHTY_STRIKES)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.MIGHTY_STRIKES), 'not used')
        xi.test.world:skipTime(29 * 60)
        assert(player:hasRecast(xi.recast.ABILITY, 0), 'ready too early')
        xi.test.world:skipTime(2 * 60)
        assert(not player:hasRecast(xi.recast.ABILITY, 0), 'not ready after half an hour')
    end)

    it('teaches the quested weapon skills that are bought, and takes them back', function()
        assert(xi.roguelite.start(player, companions))
        getRun().upgrades = { decimation = 1 }
        wait(12)

        local party = player:getPartyWithTrusts()
        for _, member in ipairs(party) do
            assert(member:hasLearnedWeaponskill(xi.wsUnlock.DECIMATION), string.format('%s has not learned it', member:getName()))
            assert(not member:hasLearnedWeaponskill(xi.wsUnlock.SAVAGE_BLADE), string.format('%s knows another', member:getName()))
        end

        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        for _, member in ipairs(party) do
            assert(not member:hasLearnedWeaponskill(xi.wsUnlock.DECIMATION), string.format('%s still knows it', member:getName()))
        end
    end)

    it('gives better starting gear for each rank that is bought', function()
        for rank, augmented in ipairs({ 0, 1, 5 }) do
            for job in pairs(xi.roguelite.startingWeapons) do
                player:changeJob(job)
                player:setLevel(1)
                xi.roguelite.takeKit(player)

                local clothes = xi.player.startingRaceInfo[player:getRace()].gear.body
                local owned   = player:getItemCount(clothes)
                assert(xi.roguelite.giveKit(player, rank), string.format('job %d lacks something of rank %d', job, rank))

                local count = 0
                for _, slot in ipairs({ xi.slot.MAIN, xi.slot.BODY, xi.slot.HANDS, xi.slot.LEGS, xi.slot.FEET }) do
                    count = count + (player:getEquippedItem(slot):getAugment(0)[1] > 0 and 1 or 0)
                end

                assert(count == augmented, string.format('%d augments for job %d of rank %d', count, job, rank))
                xi.roguelite.takeKit(player)
                assert(player:getItemCount(clothes) == owned, 'the clothes from before are gone')
                for _, item in ipairs(player:findItems(clothes)) do
                    assert(item:getAugment(0)[1] == 0, 'kept an augment')
                end
            end
        end

        assert(xi.roguelite.getKit(player:getRace(), xi.job.WAR, false, 1)[5].item == xi.item.BRONZE_AXE_P1, 'an ordinary axe')
    end)

    it('reads what the launcher sold', function()
        assert(xi.roguelite.companionLimit(player) == 2, 'more than two companions without an upgrade')
        xi.test.world:saveLauncherParty(player:getID(), {}, 1)
        assert(player:getRogueliteUpgrades().party_size == 1, 'the rank was not read')
        assert(xi.roguelite.companionLimit(player) == 3, 'no place for a third companion')
    end)

    it('starts with two weapons once Dual Wield is bought, also for a support job', function()
        local cases =
        {
            { job = xi.job.NIN, sub = xi.job.NONE, support = false, main = xi.item.KUNAI,      other = xi.item.KUNAI        },
            { job = xi.job.WAR, sub = xi.job.NIN,  support = false, main = xi.item.BRONZE_AXE, other = xi.item.LAUAN_SHIELD },
            { job = xi.job.WAR, sub = xi.job.NIN,  support = true,  main = xi.item.BRONZE_AXE, other = xi.item.BRONZE_AXE   },
        }

        for i, case in ipairs(cases) do
            xi.test.world:saveLauncherBonuses(player:getID(), xi.job.NIN, { 1 }, case.support)
            player:changesJob(xi.job.NONE)
            player:changeJob(case.job)
            player:changesJob(case.sub)
            start()
            assert(player:getEquipID(xi.slot.MAIN) == case.main, string.format('%d in the main hand in case %d', player:getEquipID(xi.slot.MAIN), i))
            assert(player:getEquipID(xi.slot.SUB) == case.other, string.format('%d in the other hand in case %d', player:getEquipID(xi.slot.SUB), i))

            -- The game loads the gear before the run gives the trait again
            getRun().state = 1 -- On the way
            player:gotoZone(xi.zone.WEST_RONFAURE)
            assert(player:getEquipID(xi.slot.SUB) == case.other, string.format('%d after zoning in case %d', player:getEquipID(xi.slot.SUB), i))
            wait(20)
            assert(player:getEquipID(xi.slot.SUB) == case.other, string.format('%d in the next zone in case %d', player:getEquipID(xi.slot.SUB), i))

            xi.roguelite.endRun(player)
            assert(xi.roguelite.confirmResults(player), 'no results')
            local weapons = case.main == case.other and 2 or 1
            assert(#player:findItems(case.main, xi.inv.INVENTORY) == weapons, string.format('not %d weapons after case %d', weapons, i))
            wait(12)
        end
    end)

    it('changes the jobs that the launcher chose while the game was open, once', function()
        SetCharVar(player:getID(), '[Run]Jobs', xi.job.THF + 256 * xi.job.WAR)
        SetCharVar(companions[1].id, '[Run]Jobs', xi.job.RDM)
        SetCharVar(companions[2].id, '[Run]Jobs', xi.job.WHM + 256 * xi.job.WHM) -- Not possible
        start()
        assert(player:getMainJob() == xi.job.THF and player:getSubJob() == xi.job.WAR, 'the jobs of the player')
        assert(player:getMainLvl() == 1, string.format('level %d', player:getMainLvl()))
        assert(player:getEquipID(xi.slot.MAIN) == xi.item.BRONZE_KNIFE, 'the weapon of another job')

        local now = player:getCompanions()
        assert(now[1].mainJob == xi.job.RDM and now[1].mainLevel == 1, string.format('the companion has job %d', now[1].mainJob))
        assert(now[2].mainJob == xi.job.WHM and now[2].subJob == xi.job.NONE, 'an impossible choice counted')

        for _, id in ipairs({ player:getID(), companions[1].id, companions[2].id }) do
            assert(not player:takeRogueliteJobs(id), 'the choice is still there')
        end
    end)

    it('gives the same EXP for an objective to a larger party', function()
        local function getExp()
            goToRoom(3)
            local mob  = getEnemies(1)[1]
            local size = #player:getPartyWithTrusts()
            mob:setMod(xi.mod.EXP_LVL_MOD, 0)

            return xi.experiencePoints.calculate(player, mob,
            {
                baseExp            = 100,
                mobDifficulty      = xi.mobDifficulty.EASY_PREY,
                memberLevel        = 9,
                highestMemberLevel = 9,
                partySize          = size,
                memberTNL          = 1000,
                highestMemberTNL   = 1000,
                regionId           = 0,
                chainNumber        = 0,
                chainActive        = false,
            }).exp, size
        end

        local small = getExp()
        xi.roguelite.runs[player:getID()] = nil
        xi.companion.create(player, 'Runa', xi.race.ELVAAN_F, xi.job.RDM, 1)
        companions = player:getCompanions()
        xi.test.world:saveLauncherParty(player:getID(), {}, 1)

        local large, size = getExp()
        assert(size == 4, string.format('%d in the party', size))
        assert(math.abs(large - small) <= 2, string.format('%d EXP and %d for a party of four', small, large))
    end)

    it('brings back a player who leaves the room', function()
        start()
        player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
        wait(20)
        player.assert:inZone(getRun().plans[1].area.zone)
        assert(#getEnemies() == xi.roguelite.rooms[1].enemies + xi.roguelite.spareEnemies, string.format('%d enemies', #getEnemies()))
    end)

    it('keeps enemies and the player out of closed passages', function()
        start()

        local area = useSmallArea(function(other)
            return other.blocked
        end)

        -- Every way out has a row of them
        for number, way in ipairs(area.blocked) do
            local inWay = 0
            for _, npc in ipairs(player:getZone():queryEntitiesByName('DE_Run_Barrier')) do
                local pos      = npc:getPos()
                local distance = math.sqrt((pos.x - way[1]) ^ 2 + (pos.z - way[2]) ^ 2)
                if npc:getStatus() ~= xi.status.DISAPPEAR and distance <= way[3] then
                    inWay = inWay + 1
                end
            end

            assert(inWay >= 2, string.format('%d statues in way %d', inWay, number))
        end

        local passage = area.blocked[2]
        local enemy   = assert(getEnemies()[1], 'no enemies')
        enemy:setPos(passage[1], area.starts[1][2], passage[2])
        player:setPos(passage[1], area.starts[1][2], passage[2])
        wait(2)

        for _, entity in ipairs({ enemy, player }) do
            local pos = entity:getPos()
            assert(math.sqrt((pos.x - passage[1]) ^ 2 + (pos.z - passage[2]) ^ 2) > passage[3], string.format('%s is in the passage', entity:getName()))
        end
    end)

    it('brings back a player who fell through a hole', function()
        start()
        local area = useSmallArea(function(other)
            return other.bottom
        end)

        local entrance = getRun().entrance
        assert(entrance.y < area.bottom, 'the entrance is too deep')
        for _, spot in ipairs(area.spots) do
            assert(spot[2] < area.bottom, 'an enemy is too deep')
        end

        player:setPos(-336, -2, 184)
        wait(2)
        assert(math.abs(player:getYPos() - entrance.y) < 2, string.format('still at %.1f', player:getYPos()))
    end)

    it('has enemies that live longer and hit less hard in the second small room', function()
        goToRoom(2)
        local room = xi.roguelite.rooms[2]
        for _, enemy in ipairs(getEnemies()) do
            local maxHP = enemy:getMaxHP()
            assert(enemy:getMod(xi.mod.ATTP) == room.enemyAttack, string.format('%d%% attack', enemy:getMod(xi.mod.ATTP)))
            enemy:setMobLevel(enemy:getMainLvl()) -- Back to its usual HP
            assert(maxHP > enemy:getMaxHP() * 1.4, string.format('%d HP instead of %d', maxHP, enemy:getMaxHP()))
        end
    end)

    it('is attacked by enemies far below its level', function()
        start()
        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            if area.zone == xi.zone.MIDDLE_DELKFUTTS_TOWER then
                getRun().plans[2].area = area
                xi.roguelite.planSmallRoom(getRun().plans[2])
            end
        end

        if player:getZoneID() == xi.zone.MIDDLE_DELKFUTTS_TOWER then
            return -- Two rooms are never in the same zone
        end

        getRun().state = 3 -- Cleared
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)

        for _, member in ipairs(player:getPartyWithTrusts()) do
            if member:getID() ~= player:getID() then
                member:setHP(0)
            end
        end

        player:setLevel(75)
        wait(6) -- Enemies attack nobody at first
        for _, mob in ipairs(getEnemies()) do
            for _ = 1, 4 do
                -- Goblins only see what is in front of them
                local pos   = mob:getPos()
                local angle = pos.rot * math.pi / 128
                player.actions:move(pos.x + 2 * math.cos(angle), pos.y, pos.z - 2 * math.sin(angle))
                wait(1)
                if mob:isEngaged() then
                    return
                end
            end
        end

        assert(false, 'nobody attacked')
    end)

    it('plays music for a completed run, and everyone is level 1 after it', function()
        start()
        for _, member in ipairs(player:getPartyWithTrusts()) do
            member:setLevel(12)
        end

        getRun().cleared = #getRun().plans
        player.packets:clear()
        xi.roguelite.endRun(player)
        assert(getRun().results.won, 'not won')

        local slots = 0
        for _, packet in ipairs(player.packets:getIncoming()) do
            if
                packet.type == 0x05F and
                packet.data[6] + 256 * packet.data[7] == xi.roguelite.victoryMusic
            then
                slots = slots + 1
            end
        end

        assert(slots == 4, string.format('music in %d slots', slots))
        assert(player:getMainLvl() == 12, 'too early')

        assert(xi.roguelite.confirmResults(player), 'no way out')
        wait(12)
        player.assert:inZone(xi.zone.WEST_RONFAURE)
        local members = player:getPartyWithTrusts()
        assert(#members == 3, string.format('%d members', #members))
        for _, member in ipairs(members) do
            assert(member:getMainLvl() == 1, string.format('%s is level %d', member:getName(), member:getMainLvl()))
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

        local near
        state, _, _, _, near = readWindow()
        assert(state, 'no answer in a run')
        assert(string.lower(string.gsub(state.zone, '[ \']', '')) == string.lower(string.gsub(player:getZoneName(), '_', '')), state.zone)
        assert(state.room == 1 and state.rooms == #xi.roguelite.rooms, 'wrong room')
        assert(state.state == protocol.state.FIGHT, 'not in a fight')
        assert(state.objectives[1].left == xi.roguelite.rooms[1].enemies, string.format('%s left', state.objectives[1].left))
        assert(near[1] and near[1].distance >= 0 and near[1].point ~= '', 'no direction')
        assert(#state.effects == 2, string.format('%d effects', #state.effects))
        assert(state.effects[1].text == 'Max HP +10%' and state.effects[1].copies == 2, state.effects[1].text)
        assert(state.bought[1].name == 'Max HP +30' and state.bought[1].icon == xi.effect.MAX_HP_BOOST, state.bought[1].name)
        assert(state.bought[#state.bought].name == 'EXP +6%' and state.exp == 0, string.format('%s, %s%% EXP', state.bought[#state.bought].name, state.exp))
    end)

    it('sends little to the window when an enemy falls', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)
        player.packets:clear()

        -- What an enemy leaves behind is news for the whole window
        local chance = xi.roguelite.enemyAccessoryChance
        xi.roguelite.enemyAccessoryChance = 0
        kill({ getEnemies()[1] })
        player:addGil(50)
        wait(2)

        local state = readWindow()
        assert(not state, 'the whole run again')
        assert(live.left[1] == xi.roguelite.rooms[1].enemies - 1, 'a wrong number of enemies')
        assert(live.gil == player:getGil(), string.format('%d gil', live.gil))
        assert(live.points == getRun().points and live.points > 0, string.format('%d points', live.points))
        assert(live.free[player:getID()], 'the player can not change')

        -- The window hears of it up to a second later. The healer doesn't always join the fight.
        local isRight, fighting
        for _ = 1, 15 do
            if not player:isEngaged() then
                player.actions:engage(getEnemies()[1]) -- The companions help
            end

            wait(1)
            assert(not readWindow(), 'the whole run again after an attack')
            assert(live.free[player:getID()], 'the player can not change')
            isRight, fighting = true, 0
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                local isFighting = member:isCompanion() and member:isEngaged()
                fighting         = fighting + (isFighting and 1 or 0)
                isRight          = isRight and (live.free[member:getID()] == nil) == isFighting
            end

            if isRight and fighting > 0 then
                break
            end
        end

        xi.roguelite.enemyAccessoryChance = chance
        assert(isRight and fighting > 0, string.format('%d fighting, and the window does not know it', fighting))
    end)

    it('only sends the parts of the run that the window does not have', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)
        assert(readWindow(), 'no answer')

        -- The add-on asks like this after each zone
        local function countPackets(command)
            player.packets:clear()
            sendFromWindow(command)
            wait(2)
            local count = 0
            for _, packet in ipairs(player.packets:getIncoming()) do
                count = count + (packet.type == protocol.packet_id and 1 or 0)
            end

            return count
        end

        local some  = countPackets('!run ui 2')
        local state = assert(readWindow(), 'no answer after a zone')
        assert(#state.companions == 2 and state.player and state.room == 1, 'not the whole state')

        local all = countPackets('!run ui 1')
        assert(some < all, string.format('%d of %d packets', some, all))

        -- Without the parts, the window notices that something was lost
        follow = protocol.new_state()
        countPackets('!run ui 2')
        assert(not readWindow(), 'did not notice it')

        follow = protocol.new_state()
        countPackets('!run ui 1')
        assert(readWindow(), 'no answer to a new window')
    end)

    it('shows the orders of companions in the window, and gives new ones', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)

        local function getOrder(name)
            local state = assert(readWindow(), 'no news')
            assert(#state.orders == #state.companions, string.format('%d orders', #state.orders))
            for index, companion in ipairs(state.companions) do
                if companion.name == name then
                    return state.orders[index], companion, state
                end
            end
        end

        local order, companion = getOrder('Mira')
        assert(order and order.id == companion.id, 'the orders of another one')
        assert(order.ws == 'auto' and order.role == 'auto' and order.roles[1] == 'auto' and order.chain == 'off', 'wrong orders at first')
        assert(order.doing ~= 'auto' and order.two_hour and order.two_hour.icon > 0, 'no role or no two-hour ability')

        sendFromWindow('!order Mira ws hold')
        sendFromWindow(string.format('!order Mira chain close %s', player:getName()))
        order = getOrder('Mira')
        assert(order.ws == 'hold' and order.chain == string.format('close %s', player:getName()), 'the window did not follow')

        local member = assert(GetPlayerByID(companion.id))
        member:setLevel(20)
        player.packets:clear()
        sendFromWindow('!run ui 1')
        wait(2)
        sendFromWindow('!order Mira 2hr')
        wait(8)
        order = getOrder('Mira')
        assert(order.two_hour.is_known and order.two_hour.ready > GetSystemTime(), 'ready again at once')

        -- Skipped time moves the recast and not the clock, so this asks twice at the same time
        xi.roguelite.refreshWindow(player, getRun())
        readWindow()
        xi.roguelite.refreshWindow(player, getRun())
        assert(not readWindow(), 'sent again although nothing changed')
    end)

    it('takes an upgrade and goes on from the window', function()
        start()
        kill(getEnemies())
        wait(20)
        sendFromWindow('!run ui 1')
        wait(2)

        local state = assert(readWindow(), 'no answer')
        assert(state.state == protocol.state.CLEARED and not state.busy, 'not cleared')
        assert(#state.chests == 1 and #state.chests[1].options == 4, 'no chest') -- Three boons, or gil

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

    it('opens a gear chest from the window, and changes the armor of a companion', function()
        goToRoom(3) -- Nobody can wear a set before
        kill(getEnemies(1))
        wait(20)
        sendFromWindow('!run ui 1')
        wait(2)

        local state = assert(readWindow(), 'no answer')
        assert(#state.gear_chests == 1 and state.gear_chests[1].pieces == 3, 'no gear chest')
        assert(#state.armor == 0, 'armor before the chest was opened')

        sendFromWindow('!run open 9')
        assert(#getRun().found == 0, 'opened a chest that is not there')
        sendFromWindow('!run open 1')
        wait(2)

        state = assert(readWindow(), 'no news')
        assert(#state.gear_chests == 0, 'the chest is still there')
        assert(#state.armor == 3, string.format('%d pieces', #state.armor))
        assert(state.armor[1].is_new, 'not from this zone')

        local piece = getRun().found[1]
        assert(state.armor[1].name == piece.name and state.armor[1].text ~= '', state.armor[1].name)
        assert(state.armor[1].slot == piece.slot, 'wrong slot')
        assert(#state.companions == 2, string.format('%d companions', #state.companions))

        local shown  = state.companions[1]
        local member = assert(GetPlayerByID(shown.id))
        assert(member:getName() == shown.name and xi.job[shown.job] == member:getMainJob() and shown.level == member:getMainLvl() and shown.can_change, 'wrong companion')
        for slot = xi.slot.MAIN, xi.slot.BACK do
            local item = shown.worn[slot] and shown.worn[slot].item or 0
            assert(item == member:getEquipID(slot), string.format('slot %d has item %d', slot, item))
        end

        for number in pairs(shown.fits) do
            assert(member:canEquipItem(getRun().found[number].item, true), 'can not wear that')
        end

        -- The chest may have nothing for them
        member:setLevel(20)
        local other = assert(xi.roguelite.rollGear({ member }, {}, 1)[1], 'nothing fits')
        other.rated = { [shown.id] = true }
        table.insert(getRun().found, other)

        sendFromWindow(string.format('!run wear %d %d', player:getID(), #getRun().found))
        sendFromWindow(string.format('!run wear %d 99', shown.id))
        sendFromWindow(string.format('!run wear %d %d 5', shown.id, #getRun().found))
        wait(2)
        assert(xi.roguelite.getWornFound(member, getRun(), other.slot) == other, 'did not change')

        state = assert(readWindow(), 'no news')
        local worn = state.companions[1].worn[other.slot]
        assert(worn.found == #getRun().found and worn.item == other.item, string.format('wears %s, %s', worn.found, worn.name))

        -- The window lists only the armor of this zone
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(15)
        sendFromWindow('!run ui 1') -- The window does this after each zone
        wait(2)
        state = assert(readWindow(), 'nothing from the next zone')
        assert(#state.armor >= 3 and not state.armor[1].is_new, 'still new')
    end)

    it('changes the gear of the player from the window, as the menu of the game does', function()
        start()
        local function equip(index, slot)
            local bytes = protocol.pack_equip(index, slot)
            player.packets:send(protocol.equip_id, ffi.new('uint8_t[?]', #bytes, bytes), #bytes)
            xi.test.world:tick()
            wait(2)
        end

        -- Two of the same, which only their augments tell apart
        local pieces = {}
        for value = 1, 2 do
            local augments = { { name = 'HP', value = value } }
            table.insert(pieces, { item = xi.item.LEATHER_VEST, slot = xi.slot.BODY, name = 'Leather Vest', rated = {}, augments = augments })
            assert(player:addItem({ id = xi.item.LEATHER_VEST, silent = true, exdata = xi.roguelite.packAugments(augments) }), 'the bag is full')
        end

        player:setLevel(20)
        getRun().found = pieces
        sendFromWindow('!run ui 1')
        wait(2)

        local bag = assert(readWindow(), 'no answer').player.bag
        for number = 1, 2 do
            local place = nil
            for _, piece in ipairs(bag) do
                if piece.item == xi.item.LEATHER_VEST and piece.found == number then
                    place = piece.index
                end
            end

            equip(assert(place, 'not in the bag'), xi.slot.BODY)
            assert(player:getEquippedItem(xi.slot.BODY):getSlotID() == place, 'does not wear it')

            local worn = assert(readWindow(), 'no news').player.worn[xi.slot.BODY]
            assert(worn.index == place and worn.found == number, string.format('wears %d, %d', worn.index, worn.found))
        end

        equip(0, xi.slot.BODY)
        assert(player:getEquipID(xi.slot.BODY) == 0, 'still wears it')
        assert(not assert(readWindow(), 'no news').player.worn[xi.slot.BODY], 'the window still shows it')

        -- The menu of the game sends the same, and the window follows
        player:equipItem(xi.item.LEATHER_VEST, nil, xi.slot.BODY)
        wait(2)
        assert(assert(readWindow(), 'no news').player.worn[xi.slot.BODY], 'the window did not follow')
    end)

    it('tells only the augments of found weapons, because the game knows the rest', function()
        start()
        player:setLevel(20)
        local entry = assert(xi.roguelite.rollWeaponFor(player, {}, true), 'no weapon')
        getRun().found = { entry }
        sendFromWindow('!run ui 1')
        wait(2)

        local text = assert(readWindow(), 'no answer').armor[1].text
        assert(text == xi.roguelite.describeAugments(entry.augments), text)
        assert(entry.stats and not string.find(text, entry.stats, 1, true), text)
    end)

    it('brings the mini-boss that the player chose for a test, once', function()
        local function readBosses()
            local read = protocol.new_reader()
            local bosses
            for _, packet in ipairs(player.packets:getIncoming()) do
                if packet.type == protocol.packet_id then
                    local text = read(string.char(unpack(packet.data, 0, packet.size - 1)))
                    bosses     = text and protocol.parse(text).bosses or bosses
                end
            end

            player.packets:clear()

            return assert(bosses, 'no list')
        end

        -- Before a run
        sendFromWindow('!run ui 1')
        sendFromWindow('!run nextboss')
        local bosses  = readBosses()
        local numbers = {}
        for _, boss in ipairs(bosses) do
            numbers[boss.name] = boss.number
            assert(xi.roguelite.bosses[boss.number].name == boss.name, boss.name)
        end

        assert(bosses.chosen == '' and #bosses == #xi.roguelite.bosses, string.format('%d bosses', #bosses))

        sendFromWindow('!run nextboss 99')
        sendFromWindow(string.format('!run nextboss %d', numbers.Apis))
        assert(readBosses().chosen == 'Apis', 'not chosen')
        sendFromWindow('!run nextboss 0')
        assert(readBosses().chosen == '', 'still chosen')
        sendFromWindow(string.format('!run nextboss %d', numbers.Zeid))

        start()
        local plans = getRun().plans
        local rooms = {}
        for number, plan in ipairs(plans) do
            if plan.room.type == xi.roguelite.roomType.MINI_BOSS then
                table.insert(rooms, number)
            end
        end

        -- The same one was already drawn for later
        local first, second = unpack(rooms)
        plans[first].boss   = numbers.Titan
        plans[second].boss  = numbers.Zeid

        local function goTo(room)
            player:setHP(player:getMaxHP())
            getRun().room    = room - 1
            getRun().state   = 3
            getRun().expOwed = false
            assert(xi.roguelite.nextRoom(player), string.format('could not go to room %d', room))
            wait(12)
        end

        goTo(first - 1)
        assert(plans[first].boss == numbers.Titan, 'chosen too early')
        goTo(first)
        assert(plans[first].boss == numbers.Zeid and plans[second].boss == numbers.Titan, 'not Zeid, or twice in a run')
        goTo(second)
        assert(plans[second].boss == numbers.Titan, 'chosen twice')

        sendFromWindow(string.format('!run nextboss %d', numbers.Kirin))
        goTo(#plans)
        assert(plans[#plans].boss == numbers.Kirin and player:getZoneID() == xi.zone.THE_SHRINE_OF_RUAVITAU, 'not Kirin in his shrine')
    end)

    it('shows no old objectives in the window on the way, and the new ones without being asked', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)
        assert(#assert(readWindow(), 'no answer').objectives > 0, 'no objectives')
        kill(getEnemies())
        wait(20)
        readWindow()

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        local state = assert(readWindow(), 'nothing before leaving')
        assert(state.room == 2 and state.state == protocol.state.TRAVEL and #state.objectives == 0, 'still the old zone')

        wait(4) -- Everyone is there soon, so nobody waits longer
        state = assert(readWindow(), 'nothing in the next zone')
        assert(state.state == protocol.state.FIGHT and #state.objectives > 0, 'no new objectives')
    end)

    it('opens the boon window from the chest', function()
        start()
        kill(getEnemies())
        wait(20)
        local chest = getRun().chests[1]
        assert(not xi.roguelite.showChest(player, getRun(), chest), 'opened without a window')

        sendFromWindow('!run ui 1')
        wait(2)
        readWindow()
        xi.roguelite.openChest(player, chest)
        local _, _, chestIndex = readWindow()
        assert(chestIndex == 1, 'the window did not open')
        assert(not chest.taken, 'took something')
    end)

    it('shows the results until the player is done', function()
        start()
        sendFromWindow('!run ui 1')
        kill(getEnemies())
        wait(20)
        sendFromWindow('!run finish')
        assert(getRun(), 'finished without results')

        xi.roguelite.endRun(player)
        wait(30)
        local run     = getRun()
        local state   = assert(readWindow(), 'no news')
        local results = assert(state.results, 'no results')
        assert(state.state == protocol.state.RESULTS and not results.won, 'wrong state')
        assert(results.cleared == 1 and results.zones == #run.plans, string.format('%d of %d zones', results.cleared, results.zones))
        assert(results.points == run.points and results.merits == run.merits and results.kills == run.kills, 'wrong numbers')
        player.assert:hasEffect(xi.effect.BIND)

        sendFromWindow('!run finish')
        wait(10)
        assert(not getRun(), 'still going')
        assert(not player:hasStatusEffect(xi.effect.BIND), 'still bound')
        player.assert:inZone(xi.zone.WEST_RONFAURE)
    end)

    it('shows an objective that failed', function()
        start()
        getRun().objectives[5] = { text = 'Nobody falls', points = 10, done = false, failed = true }
        sendFromWindow('!run ui 1')
        wait(2)

        local objectives = assert(readWindow(), 'no answer').objectives
        local objective  = objectives[#objectives]
        assert(objective.id == 5 and objective.failed, 'not failed')
        assert(not objectives[1].failed, 'the wrong one failed')
    end)

    it('shows an objective on the map', function()
        local function getMarker()
            local marker
            for _, packet in ipairs(player.packets:getIncoming()) do
                if packet.type == 0x0F5 then
                    marker = ffi.new('uint8_t[?]', packet.size, { unpack(packet.data, 0, packet.size - 1) })
                end
            end

            player.packets:clear()

            return marker
        end

        start()
        wait(3)
        player.packets:clear()
        sendFromWindow('!run ui 1')
        wait(2)
        assert(not getMarker(), 'a marker that nobody asked for')

        sendFromWindow('!run track 9')
        sendFromWindow('!run track 1')
        wait(2)
        local marker = assert(getMarker(), 'no marker')
        local place  = ffi.cast('float*', marker + 4)
        local mob
        for _, enemy in ipairs(getEnemies()) do
            if enemy:getTargID() == marker[18] + marker[19] * 256 then
                mob = enemy
            end
        end

        assert(mob and marker[20] == 1, 'not an enemy')
        assert(math.abs(place[0] - mob:getXPos()) < 5 and math.abs(place[2] - mob:getZPos()) < 5, 'in the wrong place')

        sendFromWindow('!run track 1')
        wait(1)
        assert(assert(getMarker(), 'not taken away')[20] == 3, 'still there')
        wait(2)
        assert(not getMarker(), 'came back')
    end)

    it('tells the window what was bought for each job and is active', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 1, 2, 3, 50 }, false)
        start()
        sendFromWindow('!run ui 1')
        wait(2)

        local bonuses = player:getRogueliteBonuses()
        local active  = {}
        for _, bonus in ipairs(bonuses) do
            for name in pairs(bonus.effects) do
                active[name] = active[name] or bonus.level <= player:getMainLvl()
            end
        end

        local function expectActive(state)
            assert(state.player.name == player:getName() and state.player.level == player:getMainLvl(), 'not the player')
            local shown = {}
            for _, text in ipairs(state.upgrades[player:getName()] or {}) do
                shown[string.match(text, '^(.-) [+-]%d') or text] = text
            end

            for name, isActive in pairs(active) do
                assert((shown[name] ~= nil) == isActive, string.format('%s is %s', name, shown[name] or 'not shown'))
            end

            return shown
        end

        expectActive(assert(readWindow(), 'no answer'))

        player:setLevel(3)
        wait(3)
        for _, bonus in ipairs(bonuses) do
            for name in pairs(bonus.effects) do
                active[name] = active[name] or bonus.level <= 3
            end
        end

        local shown = expectActive(assert(readWindow(), 'no news after a level'))
        assert(next(shown), 'nothing is active')
    end)

    it('tells the window how far away the enemies are twice a second', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)
        local state = readWindow()
        assert(state, 'no answer')

        -- A tick has two updates, and moving doesn't send everything again
        local updates = spy('xi.roguelite.updateDistances')
        local mob     = getEnemies()[1]
        player:setPos(mob:getXPos() + 5, mob:getYPos(), mob:getZPos())
        wait(4)
        assert(#updates.calls >= 7, string.format('%d updates in 4 seconds', #updates.calls))

        local news, _, _, _, near = readWindow()
        assert(not news, 'everything was sent for a distance')
        assert(near[1], 'no distance')
    end)

    it('tells the window where the enemy of an objective is', function()
        start()
        sendFromWindow('!run ui 1')
        wait(2)
        local _, _, _, mark = readWindow()
        assert(not mark, 'an arrow that nobody asked for')

        sendFromWindow('!run track 1')
        wait(2)
        _, _, _, mark = readWindow()
        assert(mark and mark[3], 'no place')

        local isNear = false
        for _, enemy in ipairs(getEnemies()) do
            isNear = isNear or math.abs(mark[1] - enemy:getXPos()) < 5 and math.abs(mark[3] - enemy:getZPos()) < 5
        end

        assert(isNear, 'no enemy there')

        -- Gone when the objective is done
        kill(getEnemies())
        wait(3)
        _, _, _, mark = readWindow()
        assert(mark and not mark[1], 'the arrow stayed')
    end)

    it('shows big words for what was achieved', function()
        local function expectBanners(expected)
            local _, banners = readWindow()
            assert(banners == expected, string.format('"%s" in place of "%s"', banners, expected))
        end

        start()
        wait(3)
        expectBanners('')

        -- Only once, also when the window asks again
        sendFromWindow('!run ui 1')
        wait(2)
        expectBanners('RUN STARTED!')
        sendFromWindow('!run ui 1')
        wait(2)
        expectBanners('')

        kill(getEnemies())
        wait(3)
        expectBanners('OBJECTIVE COMPLETE!')
        xi.roguelite.endRun(player)
        assert(xi.roguelite.confirmResults(player), 'no results')
        wait(3)
        expectBanners('')
    end)

    it('shows big words for the boss at the end', function()
        local last = #xi.roguelite.rooms
        assert(xi.roguelite.rooms[last].type == xi.roguelite.roomType.BOSS, 'the last room has no boss')

        -- The only one with a second form
        for number, boss in ipairs(xi.roguelite.bosses) do
            if boss.nextForm then
                xi.roguelite.chooseNextBoss(player, number)
            end
        end

        goToRoom(last)
        sendFromWindow('!run ui 1')
        wait(2)
        readWindow()

        for _, boss in ipairs(getEnemies()) do
            boss:setHP(1)
        end

        wait(2)
        kill(getEnemies())
        wait(3)
        local _, noBanners = readWindow()
        assert(noBanners == '', string.format('%s before his last form', noBanners))

        getEnemies(1)[1]:setUnkillable(false)
        kill(getEnemies())
        wait(3)
        local _, banners = readWindow()
        assert(banners == 'BOSS DEFEATED! RUN COMPLETE!', banners)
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

    it('has a fight in each small room, from every start, with the harder enemies too', function()
        local hardRoom = setmetatable({ hard = true, enemies = 6 }, { __index = xi.roguelite.rooms[1] })

        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.SMALL]) do
            for i, first in ipairs(area.starts) do
                start()

                local plan = getRun().plans[2]
                plan.area  = setmetatable({ starts = { first } }, { __index = area })
                plan.room  = hardRoom
                xi.roguelite.planSmallRoom(plan)
                assert(#plan.spots == xi.roguelite.smallSpots and #plan.secrets > 1, string.format('%d spots, %d secrets', #plan.spots, #plan.secrets))

                getRun().state = 3 -- Cleared
                assert(xi.roguelite.nextRoom(player), 'could not go on')
                wait(12)
                player.assert:inZone(area.zone)

                local where  = string.format('%s, start %d', player:getZoneName(), i)
                local pos    = player:getPos()
                local around = math.sqrt((pos.x - first[1]) ^ 2 + (pos.z - first[3]) ^ 2)
                assert(around < 1 and math.abs(pos.y - first[2]) < 3, string.format('%s: is at %.1f, %.1f, %.1f', where, pos.x, pos.y, pos.z))
                assert(player:canUseMisc(xi.zoneMisc.PET), string.format('%s: no pets', where))
                assert(#getEnemies() == hardRoom.enemies + xi.roguelite.spareEnemies, string.format('%s: %d enemies', where, #getEnemies()))
                for _, mob in ipairs(getEnemies()) do
                    assert(player:checkDistance(mob) > 20, string.format('%s: %s is beside the start', where, mob:getName()))
                end

                kill(getEnemies())
                wait(5)
                assert(getRun().state == 3, string.format('%s: not cleared', where))

                xi.roguelite.runs[player:getID()] = nil
                player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                wait(12)
            end
        end
    end)

    it('has an adventure in each open area, from every entrance', function()
        -- A zone only has 512 ids for enemies, and tests don't free them
        local openRoom = setmetatable({ enemies = 25 }, { __index = xi.roguelite.rooms[3] })

        for _, area in ipairs(xi.roguelite.areas[xi.roguelite.roomType.OPEN]) do
            for i, entrance in ipairs(area.entrances) do
                start()

                local plan     = getRun().plans[3]
                plan.room      = openRoom
                plan.area      = area
                plan.start     = entrance.start
                plan.objective = area.entrances[i % #area.entrances + 1].objective

                getRun().room  = 2
                getRun().state = 3 -- Cleared
                assert(xi.roguelite.nextRoom(player), 'could not go on')
                wait(10)
                player.assert:inZone(area.zone)

                local where = string.format('%s, entrance %d', player:getZoneName(), i)
                assert(player:canUseMisc(xi.zoneMisc.PET), string.format('%s: no pets', where))
                assert(math.abs(player:getYPos() - entrance.start[2]) < 4, string.format('%s: at height %.1f', where, player:getYPos()))
                assert(#getEnemies(0) == (area.enemies or openRoom.enemies), string.format('%s: %d enemies', where, #getEnemies(0)))
                assert(#getEnemies(1) == 1, string.format('%s: no main objective', where))

                for id = 2, 4 do
                    assert(#getEnemies(id) == 1, string.format('%s: no bonus objective %d', where, id - 1))
                end

                for _, mob in ipairs(getEnemies()) do
                    assert(mob:getMobMod(xi.mobMod.DAMAGE_OFFSET) == 2, string.format('%s: %s hits harder than elsewhere', where, mob:getName()))
                    assert(player:checkDistance(mob) > 20, string.format('%s: %s is beside the entrance', where, mob:getName()))
                    assert(mob:getMobMod(xi.mobMod.NO_AGGRO) == 1, string.format('%s: %s attacks on arrival', where, mob:getName()))
                end

                -- They do once the player has left the start
                local first = getEnemies(1)[1]
                player:setPos(entrance.start[1] + 25, entrance.start[2], entrance.start[3])
                wait(5)
                assert(first:getMobMod(xi.mobMod.NO_AGGRO) == 0, string.format('%s: nothing attacks', where))

                local loners = {}
                for _, mob in ipairs(getEnemies(0)) do
                    for _, name in ipairs(area.loners and area.loners.names or {}) do
                        if mob:getName() == string.format('DE_Run_%s', name) then
                            table.insert(loners, mob)
                        end
                    end
                end

                assert(#loners == (area.loners and area.loners.amount or 0), string.format('%s: %d loners', where, #loners))
                for number, loner in ipairs(loners) do
                    for other = 1, number - 1 do
                        assert(loner:checkDistance(loners[other]) > 50, string.format('%s: two loners are close', where))
                    end
                end

                kill(getEnemies(1))
                wait(5)
                assert(getRun().state == 3, string.format('%s: not cleared', where))

                xi.roguelite.runs[player:getID()] = nil
                player:setPos(0, 0, 0, 0, xi.zone.WEST_RONFAURE)
                wait(12)
            end
        end
    end)

    it('has every enemy on ground that can be reached', function()
        local problems = {}

        for _, areas in pairs(xi.roguelite.areas) do
            for _, area in ipairs(areas) do
                player:gotoZone(area.zone)

                local zone  = GetZone(area.zone)
                local spots = { unpack(area.spots) }
                assert(zones[area.zone].text.ITEM_OBTAINED, string.format('%s: no message for a found item', zone:getName()))

                for _, spot in ipairs(area.wilds or {}) do
                    table.insert(spots, spot)
                end

                if area.start then
                    table.insert(spots, area.start)
                end

                for _, places in ipairs({ area.starts or {}, area.secrets or {} }) do
                    for _, spot in ipairs(places) do
                        table.insert(spots, spot)
                    end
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
