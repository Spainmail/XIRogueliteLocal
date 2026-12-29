--[[
* Where things in the zone are on the screen.
--]]

local d3d = require('d3d8');
local ffi = require('ffi');

local device = d3d.get_device();

local camera = {};

-- What the game told the graphics card last, or nil
local function get_matrices()
    local _, view       = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    return view, projection;
end

--[[
* Returns the place as parts of the width and height of the screen, and its depth. In front of the camera that is above
* 0. The height is y, as on the server, and gets smaller upwards. Returns nil if the camera isn't there yet.
--]]
function camera.project(x, y, z)
    local view, projection = get_matrices();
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
    return 0.5 + point[1] / depth / 2, 0.5 - point[2] / depth / 2, point[4];
end

-- Things get smaller with the distance only with this
local function has_depth()
    local _, projection = get_matrices();
    return projection ~= nil and math.abs(projection.m[2][3]) > 0.5;
end

--[[
* If what project says can be true: the player is on the screen or very close to the camera. The game may also have
* told the graphics card about something else last, such as its menus.
--]]
function camera.is_usable(position)
    local x, y, depth = camera.project(position.X, position.Z, position.Y);
    if (x == nil or x ~= x or y ~= y or depth ~= depth) then
        return false;
    end

    if (not has_depth()) then
        return false;
    end

    return math.abs(depth) < 3 or (depth > 0 and x > -0.2 and x < 1.2 and y > -0.5 and y < 1.5);
end

-- For a report of a problem
function camera.explain()
    local lines = {};
    local view, projection = get_matrices();
    for name, matrix in pairs({ view = view, projection = projection }) do
        local numbers = {};
        for row = 0, 3 do
            for column = 0, 3 do
                numbers[#numbers + 1] = ('%.2f'):format(matrix.m[row][column]);
            end
        end
        lines[#lines + 1] = ('%s: %s'):format(name, table.concat(numbers, ' '));
    end
    return #lines > 0 and lines or { 'No camera.' };
end

return camera;
