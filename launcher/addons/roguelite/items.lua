--[[
* The icons and texts of items, from the files of the game.
--]]

require('common');

local bit   = require('bit');
local d3d   = require('d3d8');
local ffi   = require('ffi');

local items = {
    loads       = 0,  -- Icons that can still be made for this picture
    textures    = {}, -- By item id, and false for those without an icon
    statuses    = {}, -- The same for the icons of effects, by the id of the effect
    texts       = {}, -- By item id, and false for those that the game doesn't know
};

-- The signs of the elements in the texts of the game
local elements = { 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark' };

-- From the first bit
local races = { 'Hume M', 'Hume F', 'Elvaan M', 'Elvaan F', 'Tarutaru M', 'Tarutaru F', 'Mithra', 'Galka' };
local jobs  = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' };
local flags = { ex = 0x4000, rare = 0x8000 };

local most_loads = 2; -- Icons for each picture. Many new ones at once would stop the game for a moment.

-- Before each picture
function items.new_frame()
    items.loads = most_loads;
end

-- From an item or an effect in the files of the game
local function load_texture(source)
    if (source == nil) then
        return false;
    end

    local texture = ffi.new('IDirect3DTexture8*[1]');
    if (ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), source.Bitmap, source.ImageSize, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
        ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, texture) ~= ffi.C.S_OK) then
        return false;
    end
    return d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', texture[0]));
end

--[[
* Returns the texture of an item for ImGui, or nil if it has none.
--]]
function items.get_icon(item_id)
    if (items.textures[item_id] == nil) then
        if (items.loads <= 0) then
            return nil; -- It comes with one of the next pictures
        end
        items.loads = items.loads - 1;
        items.textures[item_id] = load_texture(AshitaCore:GetResourceManager():GetItemById(item_id));
    end

    local texture = items.textures[item_id];
    return texture and tonumber(ffi.cast('uint32_t', texture)) or nil;
end

--[[
* Returns the texture of an effect, as the game shows it at the top of the screen, or nil if it has none.
--]]
function items.get_status_icon(effect_id)
    if (items.statuses[effect_id] == nil) then
        if (items.loads <= 0) then
            return nil;
        end
        items.loads = items.loads - 1;
        local is_read, texture = pcall(function ()
            local resources = AshitaCore:GetResourceManager();
            return load_texture(resources:GetStatusIconById(effect_id) or resources:GetStatusIconByIndex(effect_id));
        end);
        items.statuses[effect_id] = is_read and texture or false;
    end

    local texture = items.statuses[effect_id];
    return texture and tonumber(ffi.cast('uint32_t', texture)) or nil;
end

-- The names of the bits after the first, or the short word for all of them
local function list(mask, names, all)
    local found = {};
    for index, name in ipairs(names) do
        if (bit.band(mask, bit.lshift(1, index)) ~= 0) then
            table.insert(found, name);
        end
    end
    return #found == #names and all or table.concat(found, ' ');
end

-- ImGui can't show the signs of the game
local function clean(text)
    text = text:gsub('\239([\31-\38])', function (sign)
        return elements[sign:byte() - 30] .. ' ';
    end);
    text = text:gsub('\129\96', '~');
    return (text:gsub('[\128-\255]', ''));
end

--[[
* Returns what the game says about an item, or nil if it doesn't know it.
--]]
function items.get_text(item_id)
    if (items.texts[item_id] == nil) then
        local item = AshitaCore:GetResourceManager():GetItemById(item_id);
        items.texts[item_id] = item ~= nil and {
            name    = clean(item.Name[1]),
            text    = clean(item.Description[1]),
            level   = item.Level,
            slots   = item.Slots, -- A bit for each slot
            races   = list(item.Races, races, 'All Races'),
            jobs    = list(item.Jobs, jobs, 'All Jobs'),
            rare    = bit.band(item.Flags, flags.rare) ~= 0,
            ex      = bit.band(item.Flags, flags.ex) ~= 0,
        } or false;
    end
    return items.texts[item_id] or nil;
end

--[[
* Returns the name of an item with its signs, such as Traveler's Mantle. The server doesn't know them, so its name is
* only for items that the game doesn't have.
--]]
function items.get_name(item_id, name)
    local item = items.get_text(item_id);
    return item ~= nil and item.name ~= '' and item.name or name;
end

return items;
