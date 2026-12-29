--[[
* An arrow above the enemy that the player wants to find. It is at the edge of the screen when the enemy isn't on it.
--]]

require('common');

local camera    = require('camera');
local imgui     = require('imgui');

local marker = {
    font    = nil,
    target  = nil,  -- Where the server saw the enemy last
    shown   = nil,  -- Moves there, because the server only tells it once a second
    last    = 0,    -- The time of the last frame
};

local above_enemy   = 2.5;  -- In yalms
local jump          = 20;   -- In yalms. Farther away it is another enemy.
local margin        = 0.07; -- Of the screen

local gold = { 1.00, 0.80, 0.30, 1.00 };
local dark = { 0.10, 0.06, 0.22, 0.90 };

-- Without a place, the arrow goes away
function marker.set(x, y, z)
    marker.target = x ~= nil and { x, y, z } or nil;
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
    list:AddText({ x, y }, imgui.GetColorU32(gold), text);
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

    local x, y, ahead = camera.project(shown[1], shown[2] - above_enemy, shown[3]);
    if (x == nil) then
        return;
    end

    -- From the middle to the edge, in the direction of the enemy
    local display   = imgui.GetIO().DisplaySize;
    local size      = math.max(12, display.y * 0.018);
    local angle     = math.pi / 2; -- Down, to the enemy below
    if (not ahead or x < margin or x > 1 - margin or y < margin or y > 1 - margin) then
        local right, down   = (x - 0.5) * display.x, (y - 0.5) * display.y;
        if (not ahead) then
            down = math.abs(down); -- Turn around, not up
        end
        local limit         = 0.5 - margin;
        local scale         = math.min(limit * display.x / math.max(1, math.abs(right)), limit * display.y / math.max(1, math.abs(down)));
        x, y                = 0.5 + right * scale / display.x, 0.5 + down * scale / display.y;
        angle               = math.atan2(down, right);
    end

    -- The point of the arrow is on the place
    local list = imgui.GetBackgroundDrawList();
    local function corner(along, across)
        return {
            x * display.x + math.cos(angle) * along - math.sin(angle) * across,
            y * display.y + math.sin(angle) * along + math.cos(angle) * across,
        };
    end
    list:AddTriangleFilled(corner(4, 0), corner(-size - 3, size * 0.75 + 4), corner(-size - 3, -size * 0.75 - 4), imgui.GetColorU32(dark));
    list:AddTriangleFilled(corner(0, 0), corner(-size, size * 0.75), corner(-size, -size * 0.75), imgui.GetColorU32(gold));

    -- The distance is behind the arrow, seen from its point. Ashita calls the height Z.
    local position  = player.Movement.LocalPosition;
    local distance  = math.sqrt((shown[1] - position.X) ^ 2 + (shown[3] - position.Y) ^ 2);
    imgui.PushFont(marker.font, math.max(15, math.floor(display.y / 54)));
    local text          = ('%d yalms'):format(distance);
    local wide, high    = imgui.CalcTextSize(text);
    local center        = corner(-size - 8 - high / 2 - math.abs(math.cos(angle)) * (wide - high) / 2, 0);
    draw_text(center[1] - wide / 2, center[2] - high / 2, text);
    imgui.PopFont();
end

return marker;
