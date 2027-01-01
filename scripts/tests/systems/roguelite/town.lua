-----------------------------------
-- The cities are closed for the character that the launcher makes, see docs/roguelite_runs.md
-----------------------------------

local ffi = require('ffi')

describe('Roguelite town', function()
    ---@type CClientEntityPair
    local player

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.RULUDE_GARDENS, job = xi.job.WAR, level = 1 })
    end)

    local function talk()
        player.entities:moveTo('High_Wind')
        xi.test.world:tick()
        assert(not player:isInEvent(), 'already in an event')
        player.actions:trigger(player.entities:get('High_Wind'))
        xi.test.world:tick()

        return player:isInEvent()
    end

    it('lets other characters talk to people', function()
        assert(talk(), 'nobody answers')
    end)

    it('closes the people of every city, and only those', function()
        player:setCharVar('[Run]Character', 1)
        assert(not talk(), 'somebody answers')

        player:gotoZone(xi.zone.PORT_BASTOK)
        player.entities:moveTo('Agapito')
        player.actions:trigger(player.entities:get('Agapito'))
        player.events:expectNotInEvent()

        -- Some rooms of a run are in cities
        xi.roguelite.runs[player:getID()] = {}
        assert(not xi.roguelite.refuseNpc(player), 'refused during a run')
        xi.roguelite.runs[player:getID()] = nil
        assert(xi.roguelite.refuseNpc(player), 'not refused without a run')

        player:gotoZone(xi.zone.WEST_RONFAURE)
        assert(not xi.roguelite.refuseNpc(player), 'refused outside of a city')
    end)

    -- Steps on a zone line
    local function walk(x, y, z, zoneLine)
        player:setPos(x, y, z)
        xi.test.world:tick()
        local packet = ffi.new('uint8_t[24]')
        ffi.copy(packet + 4, zoneLine, 4)
        player.packets:send(0x05E, packet, assert(ffi.sizeof(packet)))
        xi.test.world:skipTime(5)
        xi.test.world:tick()
    end

    it('closes the Mog House', function()
        player:setCharVar('[Run]Character', 1)
        walk(48, 10, -74, 'zmrm')
        assert(not player:inMogHouse(), 'could enter')
        assert(player:getZoneID() == xi.zone.RULUDE_GARDENS, 'went somewhere')

        player:setCharVar('[Run]Character', 0)
        walk(48, 10, -74, 'zmrm')
        assert(player:inMogHouse(), 'others can not enter')
    end)

    it('closes the ways out of Jeuno, but not those inside', function()
        player:setCharVar('[Run]Character', 1)
        walk(0, -2, -105, 'z6r0')
        assert(player:getZoneID() == xi.zone.UPPER_JEUNO, 'could not walk to Upper Jeuno')

        walk(-103, -4, 190, 'z6s0')
        assert(player:getZoneID() == xi.zone.UPPER_JEUNO, 'could leave')

        player:setCharVar('[Run]Character', 0)
        walk(-103, -4, 190, 'z6s0')
        assert(player:getZoneID() == xi.zone.BATALLIA_DOWNS, 'others can not leave')
    end)
end)
