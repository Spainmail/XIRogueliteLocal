--[[
* Sets the volume that was chosen in the launcher.
*
* The game reads its own settings when a character logs in, so this does it at the title screen and once more in the
* world. After that the player can change it in the game's menu until the next start.
*
* The settings and how to reach them are those of Ashita's config addon.
--]]

require('common');

local ffi = require('ffi');

ffi.cdef[[
    typedef int32_t (__cdecl* roguelite_set_config_t)(int32_t, int32_t);
]];

local ids = { effects = 9, music = 10, title = 168 };

local volume = { effects = nil, music = nil, times = nil };

local function apply()
    local pointer = ashita.memory.find(0, 0, '85C974??8B4424088B5424045052E8????????C383C8FFC3', -6, 0);
    if (pointer == nil or pointer <= 0) then
        return;
    end

    local set = ffi.cast('roguelite_set_config_t', pointer);
    set(ids.effects, volume.effects);
    set(ids.music, volume.music);
    set(ids.title, volume.music);
end

-- The launcher gives both in percent when it loads the addon
function volume.load(music, effects)
    if (music == nil or effects == nil) then
        return;
    end

    volume.music   = math.clamp(music, 0, 100);
    volume.effects = math.clamp(effects, 0, 100);
    volume.times   = { 0, 5 }; -- Seconds after entering the world
    apply();
end

-- Called while the player is in the world
function volume.tick(now)
    if (volume.times == nil) then
        return;
    end

    volume.since = volume.since or now;
    if (now - volume.since >= volume.times[1]) then
        apply();
        table.remove(volume.times, 1);
        if (#volume.times == 0) then
            volume.times = nil;
        end
    end
end

return volume;
