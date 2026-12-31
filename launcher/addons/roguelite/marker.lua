--[[
* A red arrow above the enemy that the player wants to find, like the one of the game for a target. It is at the edge of the screen when the enemy isn't on it.
--]]

require('common');

local camera    = require('camera');
local imgui     = require('imgui');

local marker = {
    font    = nil,
    target  = nil,  -- Where the server saw the enemy last
    shown   = nil,  -- Moves there, because the server only tells it once a second
    last    = 0,    -- The time of the last frame
    heard   = 0,    -- How often the server told a place
    method  = 'nothing yet', -- How the arrow was drawn last
    problem = nil,  -- The error of the last frame that had one
};

local above_enemy   = 2.5;  -- In yalms
local jump          = 20;   -- In yalms. Farther away it is another enemy.
local margin        = 0.07; -- Of the screen

local light = { 1.00, 0.42, 0.36, 1.00 }; -- The side of the arrow in the light
local shade = { 0.74, 0.06, 0.08, 1.00 }; -- And the other one
local dark  = { 0.16, 0.02, 0.04, 0.90 };
local white = { 1.00, 0.93, 0.90, 1.00 };

-- Without a place, the arrow goes away
function marker.set(x, y, z)
    marker.target = x ~= nil and { x, y, z } or nil;
    marker.heard  = marker.heard + (x ~= nil and 1 or 0);
    if (marker.target == nil) then
        marker.shown = nil;
    end
end

local function draw_text(x, y, text)
    local list  = imgui.GetBackgroundDrawList();
    local color = imgui.GetColorU32(dark);
    for angle = 0, 7 do
        list:AddText({ x + math.cos(angle * math.pi / 4) * 1.5, y + math.sin(angle * math.pi / 4) * 1.5 }, color, text);
    end
    list:AddText({ x, y }, imgui.GetColorU32(white), text);
end

-- Above the enemy, or at the edge of the screen in its direction
local function place_on_screen(shown, display)
    local x, y, depth   = camera.project(shown[1], shown[2] - above_enemy, shown[3]);
    local is_ahead      = depth > 0.1;
    if (is_ahead and x >= margin and x <= 1 - margin and y >= margin and y <= 1 - margin) then
        return x, y, math.pi / 2; -- Down, to the enemy below
    end

    local right, down = (x - 0.5) * display.x, (y - 0.5) * display.y;
    if (not is_ahead) then
        down = math.abs(down); -- Turn around, not up
    end
    local limit = 0.5 - margin;
    local scale = math.min(limit * display.x / math.max(1, math.abs(right)), limit * display.y / math.max(1, math.abs(down)));
    return 0.5 + right * scale / display.x, 0.5 + down * scale / display.y, math.atan2(down, right);
end

-- Without the camera: in the upper part of the screen, and up is where the player looks
local function place_by_heading(shown, position)
    local yaw           = position.Yaw; -- 0 is east, and it grows to the right
    local east, north   = shown[1] - position.X, shown[3] - position.Y;
    local ahead         = east * math.cos(yaw) - north * math.sin(yaw);
    local right         = -east * math.sin(yaw) - north * math.cos(yaw);
    return 0.5, 0.2, math.atan2(-ahead, right);
end

function marker.render(now)
    local target = marker.target;
    local player = GetPlayerEntity();
    if (target == nil or player == nil) then
        return;
    end

    local shown = marker.shown;
    if (shown == nil or math.abs(shown[1] - target[1]) + math.abs(shown[3] - target[3]) > jump) then
        shown = { target[1], target[2], target[3] };
    end
    local part = math.min(1, (now - marker.last) * 3);
    for i = 1, 3 do
        shown[i] = shown[i] + (target[i] - shown[i]) * part;
    end
    marker.shown    = shown;
    marker.last     = now;

    local position  = player.Movement.LocalPosition;
    local display   = imgui.GetIO().DisplaySize;
    local size      = math.max(18, display.y * 0.028);
    local x, y, angle;
    if (camera.is_usable(position)) then
        marker.method   = 'camera';
        x, y, angle     = place_on_screen(shown, display);
    else
        marker.method   = 'heading';
        x, y, angle     = place_by_heading(shown, position);
    end

    -- The point of the arrow is on the place
    local list = imgui.GetBackgroundDrawList();
    local function corner(along, across)
        return {
            x * display.x + math.cos(angle) * along - math.sin(angle) * across,
            y * display.y + math.sin(angle) * along + math.cos(angle) * across,
        };
    end
    local half, notch = size * 0.62, size * 0.72; -- The back of the arrow is cut in
    for side = -1, 1, 2 do
        list:AddTriangleFilled(corner(5, 0), corner(-size - 4, side * (half + 4)), corner(-notch - 4, 0), imgui.GetColorU32(dark));
    end
    list:AddTriangleFilled(corner(0, 0), corner(-size, half), corner(-notch, 0), imgui.GetColorU32(light));
    list:AddTriangleFilled(corner(0, 0), corner(-size, -half), corner(-notch, 0), imgui.GetColorU32(shade));

    -- The distance is behind the arrow, seen from its point. Ashita calls the height Z.
    local distance  = math.sqrt((shown[1] - position.X) ^ 2 + (shown[3] - position.Y) ^ 2);
    imgui.PushFont(marker.font, math.max(15, math.floor(display.y / 54)));
    local text          = ('%d yalms'):format(distance);
    local wide, high    = imgui.CalcTextSize(text);
    local center        = corner(-size - 8 - high / 2 - math.abs(math.cos(angle)) * (wide - high) / 2, 0);
    draw_text(center[1] - wide / 2, center[2] - high / 2, text);
    imgui.PopFont();
end

-- For a report, when the arrow isn't there
function marker.explain()
    local player    = GetPlayerEntity();
    local position  = player ~= nil and player.Movement.LocalPosition or nil;
    local target    = marker.target;
    local lines     = {
        ('Arrow: the server told a place %d times. Now: %s. Drawn with: %s.'):format(marker.heard, target ~= nil and ('%.1f %.1f %.1f'):format(target[1], target[2], target[3]) or 'none', marker.method),
        ('Problem: %s'):format(tostring(marker.problem or 'none')),
        position ~= nil and ('You: %.1f %.1f %.1f'):format(position.X, position.Z, position.Y) or 'You: not there',
    };

    local is_read, camera_lines = pcall(camera.explain);
    for _, line in ipairs(is_read and camera_lines or { 'Camera: ' .. tostring(camera_lines) }) do
        lines[#lines + 1] = line;
    end
    return lines;
end

return marker;
