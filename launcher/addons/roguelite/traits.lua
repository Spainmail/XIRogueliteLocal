--[[
* A test: does the game's trait list show traits that it has no name for, once the launcher has named them?
* See launcher/src/TraitText.cs. Only this game sees them, and they do nothing.
--]]

local bit = require('bit');

local first     = 4 + 192 + 1; -- Traits come after the head, the weapon skills, the abilities and the pet commands. Lua counts from 1.
local in_memory = 1536;        -- Traits come after everything else in the list of abilities
local wait      = 1;           -- Seconds until the game has read a packet

-- The first is a trait of the original game. If the list shows it but not the others, the game leaves out the new names.
local test  = { 1, 26, 27, 139, 200 };
local names = { 'Accuracy Bonus', 'Defense Bonus II', 'Defense Bonus III', 'Defense Bonus IV', 'Defense Bonus V' };

local traits = { packet_id = 0x00AC, data = nil, on = false, check_at = nil };

local function add_test(packet)
    for _, id in ipairs(test) do
        local at = first + math.floor(id / 8);
        packet[at] = bit.bor(packet[at], bit.lshift(1, id % 8));
    end
end

-- The server sends the whole list each time. It is changed on its way to the game.
function traits.received(e)
    traits.data = e.data;
    if (traits.on and #e.data >= first + 31) then
        local packet = { e.data:byte(1, -1) };
        add_test(packet);
        for i = first, first + 31 do
            ashita.bits.pack_be(e.data_modified_raw, packet[i], i - 1, 0, 8);
        end
    end
end

-- Returns what to tell the player
function traits.toggle(now)
    if (traits.data == nil or #traits.data < first + 31) then
        return 'The game has no list of traits yet. Change zones and try again.';
    end

    traits.on = not traits.on;

    local packet = { traits.data:byte(1, -1) };
    if (traits.on) then
        add_test(packet);
        traits.check_at = now + wait;
    end

    -- Without the number of the packet that it copies, so that the game can't take it for an old one
    packet[3] = 0;
    packet[4] = 0;
    AshitaCore:GetPacketManager():AddIncomingPacket(traits.packet_id, packet);
    return traits.on and 'Test traits are on. Which of these are in your list of job traits?' or 'Test traits are off.';
end

-- Returns which of them the game has now, once after they were switched on
function traits.tick(now)
    if (traits.check_at == nil or now < traits.check_at) then
        return nil;
    end
    traits.check_at = nil;

    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local texts  = {};
    for i, id in ipairs(test) do
        local has = player:HasTrait(id) or player:HasTrait(id + in_memory);
        table.insert(texts, ('%s: %s'):fmt(names[i], has and 'yes' or 'no'));
    end
    return 'What the game received: ' .. table.concat(texts, ', ');
end

return traits;
