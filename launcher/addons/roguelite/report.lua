--[[
* Tells the launcher which game folder is in use, and what the game says about one piece of starting armor.
*
* The launcher can't look into the game itself, because Windows runs Ashita with higher rights. It shows the answer on
* its LOG page, see GameReport in launcher/src/Ashita.cs.
--]]

require('common');

local ffi = require('ffi');

ffi.cdef[[
    void* GetModuleHandleA(const char* name);
    uint32_t GetModuleFileNameA(void* module, char* name, uint32_t size);
]];

local example = 12631; -- Hume Tunic

local report = {};

function report.write(path)
    local module = ffi.C.GetModuleHandleA('FFXiMain.dll');
    if (module == nil) then
        return;
    end

    local size   = 1024;
    local name   = ffi.new('char[?]', size);
    local length = ffi.C.GetModuleFileNameA(module, name, size);
    local item   = AshitaCore:GetResourceManager():GetItemById(example);
    local text   = item and item.Description[1] or '';

    local file = io.open(path, 'w');
    if (file == nil) then
        return;
    end
    file:write(ffi.string(name, length), '\n', (text:gsub('%s+', ' ')), '\n');
    file:close();
end

return report;
