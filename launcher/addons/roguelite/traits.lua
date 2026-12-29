--[[
* A test: does the game's trait list show traits that it has no name for, once the launcher has named them?
* See launcher/src/TraitText.cs. Only this game sees them, and they do nothing.
--]]

local bit = require('bit');

local first = 4 + 192 + 1; -- Traits come after the head, the weapon skills, the abilities and the pet commands. Lua counts from 1.
local test  = { 26, 27, 139, 200 };

local traits = { packet_id = 0x00AC, data = nil, on = false };

local function inject()
    local packet = { traits.data:byte(1, -1) };
    if (traits.on) then
        for _, id in ipairs(test) do
            local at = first + math.floor(id / 8);
            packet[at] = bit.bor(packet[at], bit.lshift(1, id % 8));
        end
    end
    AshitaCore:GetPacketManager():AddIncomingPacket(traits.packet_id, packet);
end

-- The server sends the whole list each time
function traits.received(data)
    traits.data = data;
    if (traits.on) then
        inject();
    end
end

-- Returns what to tell the player
function traits.toggle()
    if (traits.data == nil or #traits.data < first + 31) then
        return 'The game has no list of traits yet. Change zones and try again.';
    end

    traits.on = not traits.on;
    inject();
    return traits.on and 'Test traits are on. Which of Defense Bonus II, III, IV and V are in your list of job traits?' or 'Test traits are off.';
end

return traits;
