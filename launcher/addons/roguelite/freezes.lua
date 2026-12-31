--[[
* Notices when the game stands still for a moment, and writes down what this add-on did in that time. It shows whether a
* freeze comes from the add-on, from the game, or together with one of the server.
--]]

local log = require('log');

local freezes = {
    last    = nil,  -- When the last picture began, or nil while there is none to compare with
    drawing = 0,    -- How long the add-on took for its part of the last picture, in seconds
    reading = 0,    -- And for the packets since then
    packets = 0,    -- All of them, also those of the game
    message = nil,  -- The first word of the newest message for the add-on
    heard   = 0,    -- When it came
    count   = 0,
};

local limit     = 0.15; -- In seconds
local most      = 200;  -- Lines for each start of the add-on

-- After each packet. message is only there if it was the last piece of one for the add-on.
function freezes.add_packet(seconds, message, now)
    freezes.packets = freezes.packets + 1;
    freezes.reading = freezes.reading + seconds;
    if (message ~= nil) then
        freezes.message = message;
        freezes.heard   = now;
    end
end

-- While the next zone loads, nothing is a freeze
function freezes.pause()
    freezes.last = nil;
end

-- At the start of each picture
function freezes.begin_frame(now)
    local gap = freezes.last ~= nil and now - freezes.last or 0;
    if (gap >= limit and freezes.count < most) then
        freezes.count = freezes.count + 1;
        local message = freezes.message ~= nil and ('"%s" %d ms ago'):format(freezes.message, (now - freezes.heard) * 1000) or 'none';
        log.write(('Freeze at [%s]: %d ms. The run window drew for %d ms and read for %d ms. Packets: %d. Last message: %s.'):format(
            os.date('%H:%M:%S'), gap * 1000, freezes.drawing * 1000, freezes.reading * 1000, freezes.packets, message));
    end

    freezes.last    = now;
    freezes.reading = 0;
    freezes.packets = 0;
end

function freezes.end_frame(now)
    freezes.drawing = now - (freezes.last or now);
end

return freezes;
