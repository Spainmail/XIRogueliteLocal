--[[
* Whole names for enemies. The packets of the game have room for 15 letters, but the game itself keeps up to 23.
* Every update of an enemy brings the short name back, so this looks again before each picture.
--]]

local names = { list = {} };

-- By the index of the enemy: { short = , long = }
function names.set(list)
    names.list = list;
end

function names.tick()
    if (next(names.list) == nil) then
        return;
    end

    local entity = AshitaCore:GetMemoryManager():GetEntity();
    for index, name in pairs(names.list) do
        -- Another enemy may have the index by now
        if (entity:GetRawEntity(index) ~= nil and entity:GetName(index) == name.short) then
            entity:SetName(index, name.long);
        end
    end
end

return names;
