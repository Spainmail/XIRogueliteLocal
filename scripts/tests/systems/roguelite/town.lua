-----------------------------------
-- Jeuno is closed for the character that the launcher makes, see docs/roguelite_runs.md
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

    it('closes the people of Jeuno, and only those', function()
        player:setCharVar('[Run]Character', 1)
        assert(not talk(), 'somebody answers')

        player:gotoZone(xi.zone.PORT_BASTOK)
        player.entities:gotoAndTrigger('Agapito', { eventId = 17 })
    end)

    it('closes the Mog House', function()
        local function enter()
            player:setPos(48, 10, -74)
            xi.test.world:tick()
            local packet = ffi.new('uint8_t[24]')
            ffi.copy(packet + 4, 'zmrm', 4)
            player.packets:send(0x05E, packet, assert(ffi.sizeof(packet)))
            xi.test.world:skipTime(5)
            xi.test.world:tick()

            return player:inMogHouse()
        end

        player:setCharVar('[Run]Character', 1)
        assert(not enter(), 'could enter')
        assert(player:getZoneID() == xi.zone.RULUDE_GARDENS, 'went somewhere')

        player:setCharVar('[Run]Character', 0)
        assert(enter(), 'others can not enter')
    end)
end)
