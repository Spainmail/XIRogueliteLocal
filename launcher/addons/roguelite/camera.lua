--[[
* Where things in the zone are on the screen.
--]]

local d3d = require('d3d8');
local ffi = require('ffi');

local device = d3d.get_device();

local camera = {};

--[[
* Returns the place as parts of the width and height of the screen, and if it is in front of the camera.
* The height is y, as on the server, and gets smaller upwards. Returns nil if the camera isn't there yet.
--]]
function camera.project(x, y, z)
    local _, view       = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    if (view == nil or projection == nil) then
        return nil;
    end

    local point = { x, y, z, 1 };
    for _, matrix in ipairs({ view, projection }) do
        local moved = {};
        for column = 0, 3 do
            moved[column + 1] = point[1] * matrix.m[0][column] + point[2] * matrix.m[1][column] + point[3] * matrix.m[2][column] + point[4] * matrix.m[3][column];
        end
        point = moved;
    end

    -- Behind the camera the sides are the right way around only with a depth above 0
    local depth = math.max(0.1, math.abs(point[4]));
    return 0.5 + point[1] / depth / 2, 0.5 - point[2] / depth / 2, point[4] > 0.1;
end

return camera;
