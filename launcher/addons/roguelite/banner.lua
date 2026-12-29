--[[
* Big words above the player's head, such as "BOSS DEFEATED!", in the manner of the level up of the game.
--]]

require('common');

local d3d   = require('d3d8');
local ffi   = require('ffi');
local imgui = require('imgui');

local device = d3d.get_device();

local banner = {
    font    = nil,
    queue   = {},   -- What to show, one after the other
    started = nil,  -- When the first one appeared
};

local duration      = 3.0;
local appears       = 0.25;
local fades         = 0.7;
local above_head    = 2.6;  -- In yalms from the ground
local bands         = 8;    -- Of the gradient

local top       = { 1.00, 0.99, 0.88 };
local bottom    = { 1.00, 0.70, 0.18 };
local outline   = { 0.10, 0.06, 0.22 };

function banner.add(text)
    table.insert(banner.queue, text);
end

--[[
* Where a place above the player is on the screen, as parts of its width and height. Returns nil if it can't be seen.
--]]
local function get_position()
    local _, view           = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection     = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    local player            = GetPlayerEntity();
    if (view == nil or projection == nil or player == nil) then
        return nil;
    end

    -- Ashita calls the height Z, and it gets smaller upwards
    local position  = player.Movement.LocalPosition;
    local point     = { position.X, position.Z - above_head, position.Y, 1 };
    for _, matrix in ipairs({ view, projection }) do
        local moved = {};
        for column = 0, 3 do
            moved[column + 1] = point[1] * matrix.m[0][column] + point[2] * matrix.m[1][column] + point[3] * matrix.m[2][column] + point[4] * matrix.m[3][column];
        end
        point = moved;
    end

    if (point[4] <= 0.1) then
        return nil;
    end

    local x, y = 0.5 + point[1] / point[4] / 2, 0.5 - point[2] / point[4] / 2;
    if (x >= 0.05 and x <= 0.95 and y >= 0.05 and y <= 0.95) then
        return x, y;
    end
    return nil;
end

function banner.render(now)
    local text = banner.queue[1];
    if (text == nil) then
        return;
    end

    banner.started = banner.started or now;
    local age = now - banner.started;
    if (age >= duration) then
        table.remove(banner.queue, 1);
        banner.started = nil;
        return;
    end

    -- In the upper part of the screen when the player can't be seen, such as in first person
    local x, y = get_position();
    if (x == nil) then
        x, y = 0.5, 0.3;
    end

    -- Comes in big, stays, and rises a little as it goes
    local display   = imgui.GetIO().DisplaySize;
    local start     = math.min(age / appears, 1);
    local leaving   = math.max(0, (age - duration + fades) / fades);
    local alpha     = start * (1 - leaving);
    local size      = math.floor(display.y * 0.07 * (1.6 - 0.6 * start));

    imgui.PushFont(banner.font, size);
    local width, height = imgui.CalcTextSize(text);
    local left          = math.max(8, math.min(x * display.x - width / 2, display.x - width - 8));
    local up            = math.max(8, y * display.y - height - leaving * display.y * 0.03);
    local list          = imgui.GetBackgroundDrawList();
    local thick         = math.max(1, size / 24);

    local dark = imgui.GetColorU32({ outline[1], outline[2], outline[3], alpha * 0.8 });
    for angle = 0, 7 do
        list:AddText({ left + math.cos(angle * math.pi / 4) * thick, up + math.sin(angle * math.pi / 4) * thick }, dark, text);
    end

    -- Each band of the letters has a color of its own. They only fill the middle of the line.
    local from, band = up + height * 0.15, height * 0.65 / bands;
    for number = 0, bands - 1 do
        local part  = number / (bands - 1);
        local color = {};
        for i = 1, 3 do
            color[i] = top[i] + (bottom[i] - top[i]) * part;
        end
        color[4] = alpha;

        local clip_top      = number == 0 and up or from + number * band;
        local clip_bottom   = number == bands - 1 and up + height or from + (number + 1) * band;
        list:PushClipRect({ left, clip_top }, { left + width, clip_bottom }, true);
        list:AddText({ left, up }, imgui.GetColorU32(color), text);
        list:PopClipRect();
    end
    imgui.PopFont();
end

return banner;
