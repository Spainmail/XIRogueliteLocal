--[[
* A test: does the game's trait list show traits that it has no name for, once the launcher has named them?
* See launcher/src/TraitText.cs. The server says that the player has them, and they do nothing.
--]]

local in_memory = 1536; -- Traits come after everything else in the list of abilities
local wait      = 3;    -- Seconds until the game has read the answer of the server

-- The first is a trait of the original game. If the list shows it but not the others, the game leaves out the new names.
local test  = { 1, 26, 27, 139, 200 };
local names = { 'Accuracy Bonus', 'Defense Bonus II', 'Defense Bonus III', 'Defense Bonus IV', 'Defense Bonus V' };

local traits = { check_at = nil };

-- Returns what to tell the player
function traits.toggle(send, now)
    send('!run testtraits');
    traits.check_at = now + wait;
    return 'Test traits are switched on or off. Look at your list of job traits.';
end

-- Returns which of them the game has now, once after they were switched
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
