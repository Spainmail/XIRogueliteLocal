-----------------------------------
-- The party made in the launcher, which comes along without any command
-----------------------------------

describe('Companion party from the launcher', function()
    ---@type CClientEntityPair
    local player

    local function expectEqual(expected, actual, what)
        assert(actual == expected, string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)))
    end

    local function members()
        local list = {}
        for _, member in ipairs(player:getParty()) do
            if member:isCompanion() then
                list[member:getName()] = member
                table.insert(list, member)
            end
        end

        return list
    end

    local function enterZone(zoneId)
        player:gotoZone(zoneId)
        for _ = 1, 5 do
            xi.test.world:skipTime(1)
        end
    end

    local function choose(party, partySizeRank)
        xi.test.world:saveLauncherParty(player:getID(), party, partySizeRank or 0)
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
    end)

    it('is made and called when the player enters a zone', function()
        choose({
            { name = 'Mira', race = xi.race.MITHRA, face = 5, job = xi.job.RNG, position = 1 },
            { name = 'Tolo', race = xi.race.GALKA, job = xi.job.WHM, position = 2 },
            { name = 'Bren', job = xi.job.BLM, position = 0 },
        })
        enterZone(xi.zone.EAST_RONFAURE)

        local party = members()
        expectEqual(2, #party, 'companions')
        expectEqual(3, #player:getCompanions(), 'companions made')
        expectEqual(xi.race.MITHRA, party.Mira:getRace(), 'race')
        expectEqual(xi.job.RNG, party.Mira:getMainJob(), 'job')
        expectEqual(1, party.Mira:getMainLvl(), 'level')
        expectEqual(xi.job.WHM, party.Tolo:getMainJob(), 'job')

        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(2, #members(), 'companions in the next zone')
        expectEqual(3, #player:getCompanions(), 'companions after the next zone')
    end)

    it('comes back in the next zone after it was dismissed', function()
        choose({ { name = 'Mira', job = xi.job.WAR, position = 1 } })
        enterZone(xi.zone.EAST_RONFAURE)
        player:dismissCompanion(members().Mira:getID())
        for _ = 1, 3 do
            xi.test.world:skipTime(1)
        end

        expectEqual(0, #members(), 'companions')
        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(1, #members(), 'companions in the next zone')
    end)

    it('follows the last choice', function()
        choose({
            { name = 'Mira', job = xi.job.WAR, position = 1 },
            { name = 'Tolo', job = xi.job.WHM, position = 0 },
        })
        enterZone(xi.zone.EAST_RONFAURE)
        assert(members().Mira and not members().Tolo, 'the wrong companion came')

        choose({
            { name = 'Mira', job = xi.job.WAR, position = 0 },
            { name = 'Tolo', job = xi.job.THF, position = 1 },
        })
        enterZone(xi.zone.WEST_RONFAURE)
        assert(members().Tolo and not members().Mira, 'the choice did not change')
        expectEqual(xi.job.THF, members().Tolo:getMainJob(), 'job')
        expectEqual(2, #player:getCompanions(), 'companions made')
    end)

    it('takes a support job along, and leaves it at home again', function()
        choose({ { name = 'Mira', job = xi.job.WAR, subJob = xi.job.WHM, position = 1 } })
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(xi.job.WAR, members().Mira:getMainJob(), 'job')
        expectEqual(xi.job.WHM, members().Mira:getSubJob(), 'support job')

        player:dismissCompanion(members().Mira:getID())
        for _ = 1, 3 do
            xi.test.world:skipTime(1)
        end

        choose({ { name = 'Mira', job = xi.job.WHM, position = 1 } })
        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(xi.job.WHM, members().Mira:getMainJob(), 'job')
        expectEqual(xi.job.NONE, members().Mira:getSubJob(), 'support job')
    end)

    it('is as large as the party size upgrade allows', function()
        local party = {}
        for index, name in ipairs({ 'Mira', 'Tolo', 'Bren', 'Sella', 'Garo' }) do
            table.insert(party, { name = name, job = xi.job.WAR, position = index })
        end

        choose(party, 0)
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(2, #members(), 'companions without the upgrade')

        choose(party, 3)
        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(5, #members(), 'companions with all ranks')
    end)

    it('skips a name that is taken', function()
        choose({
            { name = player:getName(), job = xi.job.WAR, position = 1 },
            { name = 'Mira', job = xi.job.WAR, position = 2 },
        })
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(1, #members(), 'companions')
    end)
end)
