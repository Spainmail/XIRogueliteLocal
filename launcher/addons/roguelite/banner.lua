--[[
* Big words above the player's head, such as "BOSS DEFEATED!", in the manner of the level up of the game.
--]]

require('common');

local camera    = require('camera');
local imgui     = require('imgui');

local banner = {
    font    = nil,
    queue   = {},   -- What to show, one after the other
    started = nil,  -- When the first one appeared
    size    = 0,    -- Of the letters that are ready
    ready   = 0,    -- How many of them
};

local duration      = 3.0;
local appears       = 0.25;
local fades         = 0.7;
local above_head    = 2.6;  -- In yalms from the ground
local bands         = 8;    -- Of the gradient
local letters       = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ!';

local top       = { 1.00, 0.99, 0.88 };
local bottom    = { 1.00, 0.70, 0.18 };
local outline   = { 0.10, 0.06, 0.22, 1.00 };

function banner.add(text)
    table.insert(banner.queue, text);
end

-- Above the player, or nil if that can't be seen
local function get_position()
    local player = GetPlayerEntity();
    if (player == nil) then
        return nil;
    end

    -- Ashita calls the height Z, and it gets smaller upwards
    local position      = player.Movement.LocalPosition;
    local x, y, depth   = camera.project(position.X, position.Z - above_head, position.Y);
    if (x ~= nil and depth > 0.1 and x >= 0.05 and x <= 0.95 and y >= 0.05 and y <= 0.95) then
        return x, y;
    end
    return nil;
end

-- ImGui draws each letter once for every size, which takes a moment for big ones. This does one with each picture,
-- outside of the screen, before the words are needed.
local function prepare(size)
    if (banner.size ~= size) then
        banner.size, banner.ready = size, 0;
    end
    if (banner.ready >= #letters) then
        return;
    end

    banner.ready = banner.ready + 1;
    imgui.PushFont(banner.font, size);
    imgui.GetBackgroundDrawList():AddText({ -size * 4, 0 }, imgui.GetColorU32(outline), letters:sub(banner.ready, banner.ready));
    imgui.PopFont();
end

function banner.render(now)
    local display   = imgui.GetIO().DisplaySize;
    local size      = math.floor(display.y * 0.07); -- Always the same, see above
    local text      = banner.queue[1];
    if (text == nil) then
        prepare(size);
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

    -- Comes up quickly, stays, and rises a little as it goes
    local start     = math.min(age / appears, 1);
    local leaving   = math.max(0, (age - duration + fades) / fades);
    local alpha     = start * (1 - leaving);

    imgui.PushFont(banner.font, size);
    local width, height = imgui.CalcTextSize(text);
    local left          = math.floor(math.max(8, math.min(x * display.x - width / 2, display.x - width - 8)));
    local up            = math.floor(math.max(8, y * display.y - height + ((1 - start) ^ 2 - leaving) * display.y * 0.03));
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

        -- ImGui cuts the letters itself. With PushClipRect the graphics card does, and lines appeared between the bands.
        local clip_top      = number == 0 and up or math.floor(from + number * band);
        local clip_bottom   = number == bands - 1 and up + height or math.floor(from + (number + 1) * band);
        list:AddText(banner.font, size, { left, up }, imgui.GetColorU32(color), text, 0, { left, clip_top, left + width, clip_bottom });
    end
    imgui.PopFont();
end

return banner;
