-----------------------------------
-- The !companion command
-----------------------------------

describe('Companion command', function()
    local supportJobs = xi.settings.main.COMPANION_SUPPORT_JOBS

    ---@type CClientEntityPair
    local player

    local function expectEqual(expected, actual, what)
        assert(actual == expected, string.format('%s: expected %s, got %s', what or 'value', tostring(expected), tostring(actual)))
    end

    -- The world runs once for each of these seconds
    local function wait()
        for _ = 1, 3 do
            xi.test.world:skipTime(1)
        end
    end

    local function run(input)
        require('scripts/commands/companion').onTrigger(player, input)
    end

    local function find()
        return xi.companion.find(player, 'Mira')
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
    end)

    after_each(function()
        xi.settings.main.COMPANION_SUPPORT_JOBS = supportJobs
    end)

    it('takes a companion from new to gone', function()
        run('new mira mithra war 5')
        local companion = assert(find(), 'was not made')
        expectEqual(xi.race.MITHRA, companion.race)
        expectEqual(5, companion.face)

        run('call all')
        wait()
        expectEqual(2, #player:getPartyWithTrusts())
        player:addItem(xi.item.BRONZE_AXE)
        run('equip mira main bronze axe')
        expectEqual(xi.item.BRONZE_AXE, find().gear[xi.slot.MAIN])

        run('dismiss mira')
        wait()
        expectEqual(1, #player:getPartyWithTrusts())
        run('job mira mnk')
        expectEqual(xi.job.MNK, find().mainJob)
        run('job mira war')
        expectEqual(xi.item.BRONZE_AXE, find().gear[xi.slot.MAIN])

        run('call mira')
        wait()
        run('unequip mira all')
        assert(player:hasItem(xi.item.BRONZE_AXE), 'the axe was not returned')
        run('dismiss mira')
        wait()
        run('delete mira')
        assert(not find(), 'was not deleted')
    end)

    it('does nothing on incomplete input', function()
        run(nil)
        run('new')
        run('new mira')
        run('new mira dragon war')
        run('new mira mithra chef')
        run('call mira')
        run('list')
        expectEqual(0, #player:getCompanions())

        run('new mira mithra war')
        run('call mira')
        run('equip mira')
        run('equip mira main')
        run('equip mira main no such thing')
        run('unequip mira')
        run('job mira')
        run('job mira war chef')
        run('gear mira')
        local companion = assert(find())
        expectEqual(xi.job.NONE, companion.subJob)
        expectEqual(nil, companion.gear[xi.slot.MAIN])
    end)

    it('gives support jobs only if they are turned on', function()
        run('new mira mithra war')
        run('job mira war mnk')
        expectEqual(xi.job.NONE, find().subJob)

        xi.settings.main.COMPANION_SUPPORT_JOBS = true
        run('job mira war mnk')
        expectEqual(xi.job.MNK, find().subJob)
    end)

    it('gives only jobs the player has unlocked', function()
        run('new mira mithra pld')
        assert(not find(), 'took a locked job')

        run('new mira mithra war')
        run('job mira pld')
        expectEqual(xi.job.WAR, find().mainJob)

        player:unlockJob(xi.job.PLD)
        run('job mira pld')
        expectEqual(xi.job.PLD, find().mainJob)
    end)

    it('lets only a GM set levels', function()
        run('new mira mithra war')
        run('level mira 15')
        expectEqual(1, find().mainLevel)

        player:setGMLevel(1)
        run('level mira 15')
        expectEqual(15, find().mainLevel)
    end)
end)
