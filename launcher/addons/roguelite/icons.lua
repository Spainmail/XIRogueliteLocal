--[[
* The icons of items, from the files of the game.
--]]

require('common');

local d3d   = require('d3d8');
local ffi   = require('ffi');

local icons = {
    textures = {}, -- By item id, and false for those without an icon
};

local function load_texture(item_id)
    local item = AshitaCore:GetResourceManager():GetItemById(item_id);
    if (item == nil) then
        return false;
    end

    local texture = ffi.new('IDirect3DTexture8*[1]');
    if (ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), item.Bitmap, item.ImageSize, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
        ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, texture) ~= ffi.C.S_OK) then
        return false;
    end
    return d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', texture[0]));
end

--[[
* Returns the texture of an item for ImGui, or nil if it has none.
--]]
function icons.get(item_id)
    if (icons.textures[item_id] == nil) then
        icons.textures[item_id] = load_texture(item_id);
    end

    local texture = icons.textures[item_id];
    return texture and tonumber(ffi.cast('uint32_t', texture)) or nil;
end

return icons;
