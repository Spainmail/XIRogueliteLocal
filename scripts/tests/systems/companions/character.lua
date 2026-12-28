-----------------------------------
-- Prototype: a companion that is a real character instead of a trust
-----------------------------------

describe('Companion characters', function()
    local entryNpc = 'SD_Entrance'

    ---@type CClientEntityPair
    local player
    local name

    local count = 0

    before_each(function()
        count = count + 1
        name  = string.format('Proto%s', string.char(string.byte('a') + count))
    end)

    local function call(job, level)
        local member = assert(player:callCompanionCharacter(name, xi.race.MITHRA, 3, job, level), 'the companion did not log in')
        member:capAllSkills()
        xi.test.world:skipTime(5)

        return member
    end

    -- A companion that changes zone is a new entity
    local function find()
        for _, member in ipairs(player:getParty()) do
            if member:getName() == name then
                return member
            end
        end

        return nil
    end

    -- Runs the world for some seconds, or until the condition holds
    local function pass(seconds, condition)
        local finish = xi.test.world:getSteadyTime() + seconds
        while xi.test.world:getSteadyTime() < finish do
            if condition() then
                return true
            end

            xi.test.world:skipTime(1)
        end

        return condition()
    end

    local function follows()
        local member = find()

        return member ~= nil and member:getZoneID() == player:getZoneID() and member:checkDistance(player) < 10
    end

    local keepAlive = xi.test.helpers.useUnkillableMob(function(target)
        DespawnMob(target:getID())
        xi.test.world:skipTime(5)
    end)

    local function startFight(level)
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = level })
        local member = call(xi.job.WAR, level)
        member:addItem(xi.item.ONION_SWORD)
        member:equipItem(xi.item.ONION_SWORD, xi.inv.INVENTORY, xi.slot.MAIN)

        local mob = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
        assert(pass(10, follows), 'the companion did not walk to the player')

        mob:updateClaim(player)
        mob:updateEnmity(player)
        pass(5, function()
            player.actions:engage(mob)

            return player:isEngaged()
        end)

        assert(pass(10, function()
            return member:isEngaged()
        end), 'the companion did not join the fight')

        return member, mob
    end

    it('joins the party as a player', function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 10 })
        local member = call(xi.job.THF, 10)

        assert(member:isPC(), 'is not a character')
        assert(find(), 'is not in the party')
        assert(member:getMainJob() == xi.job.THF and member:getMainLvl() == 10, 'has the wrong job or level')
        assert(player:getPartyLeader():getID() == player:getID(), 'the player does not lead the party')
    end)

    it('fights with the player and uses weapon skills', function()
        local member    = startFight(30)
        local usedSkill = false
        member:addListener('WEAPONSKILL_USE', 'PROTOTYPE', function()
            usedSkill = true
        end)

        assert(pass(90, function()
            return usedSkill
        end), 'did not use a weapon skill')
    end)

    it('fights on and stays when the player falls, and can be raised', function()
        local member, mob = startFight(30)
        mob:addEnmity(member, 100, 100)
        player:setHP(0)
        xi.test.world:skipTime(10)
        assert(player:isDead(), 'precondition: the player is down')
        assert(find() and member:isAlive() and member:isEngaged(), 'did not fight on')

        member:setHP(0)
        xi.test.world:skipTime(5)
        assert(find() and member:isDead(), 'did not stay down')

        member:sendRaise(1)
        assert(pass(30, function()
            return member:isAlive()
        end), 'did not take the raise')
    end)

    it('wears gear from its own inventory and keeps it through a zone change', function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 10 })
        local member = call(xi.job.WAR, 10)
        member:addItem(xi.item.ONION_SWORD)
        member:equipItem(xi.item.ONION_SWORD, xi.inv.INVENTORY, xi.slot.MAIN)
        assert(member:getEquipID(xi.slot.MAIN) == xi.item.ONION_SWORD, 'did not equip the sword')

        player:gotoZone(xi.zone.EAST_RONFAURE)
        assert(pass(20, follows), 'did not follow to the next zone')
        assert(find():getEquipID(xi.slot.MAIN) == xi.item.ONION_SWORD, 'lost the sword')
        assert(find():getMainLvl() == 10, 'lost its level')
    end)

    it('follows through several zones as part of a full party', function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 10 })
        local jobs = { xi.job.WAR, xi.job.MNK, xi.job.WHM, xi.job.BLM, xi.job.THF }
        for index, job in ipairs(jobs) do
            assert(player:callCompanionCharacter(string.format('%s%s', name, string.char(string.byte('a') + index)), xi.race.HUME_M, 0, job, 10))
        end

        for _, zone in ipairs({ xi.zone.EAST_RONFAURE, xi.zone.NASHMAU, xi.zone.WEST_RONFAURE }) do
            player:gotoZone(zone)
            assert(pass(30, function()
                local here = 0
                for _, member in ipairs(player:getParty()) do
                    if member:getZoneID() == zone and member:checkDistance(player) < 10 then
                        here = here + 1
                    end
                end

                return here == 6
            end), string.format('did not all follow to zone %d', zone))
        end

        assert(player:getPartyLeader():getID() == player:getID(), 'the player lost the lead')
    end)

    it('goes into a battlefield and out again', function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.MONARCH_LINN, job = xi.job.WAR, level = 60 })
        player:addMission(xi.mission.log_id.COP, xi.mission.id.cop.ANCIENT_VOWS)
        player:setCharVar('Mission[6][248]Status', 2)
        call(xi.job.WAR, 60)

        player.bcnm:enter(entryNpc, xi.battlefield.id.ANCIENT_VOWS)
        local battlefield = assert(player:getBattlefield(), 'precondition: the player entered')
        assert(pass(10, function()
            return find():getBattlefield() ~= nil
        end), 'did not enter')

        assert(#battlefield:getPlayers() == 2, 'does not count as a participant')
        assert(find():checkDistance(player) < 10, 'is not in the arena')
        assert(find():getMainLvl() == player:getMainLvl(), 'does not have the level cap')

        player:leaveBattlefield(xi.battlefield.leaveCode.EXIT)
        assert(pass(40, function()
            return player:getBattlefield() == nil and find():getBattlefield() == nil and follows()
        end), 'did not leave with the player')
    end)
end)
