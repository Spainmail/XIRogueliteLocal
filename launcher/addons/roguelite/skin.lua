--[[
* Draws windows, texts and buttons in the manner of the game: dark blue panels with fine lines, light edges at the top
* and the bottom, letters with a dark edge, and round buttons that turn orange under the mouse.
--]]

require('common');

local d3d   = require('d3d8');
local ffi   = require('ffi');
local imgui = require('imgui');

local skin = {
    italic  = nil,  -- Fonts
    plain   = nil,
    title   = nil,
    size    = 16,   -- Of the letters in this frame
    texture = nil,  -- From skin.png, for ImGui
    loaded  = nil,  -- Keeps that texture
};

local colors = {
    top     = { 0.11, 0.11, 0.18, 0.74 },
    bottom  = { 0.12, 0.09, 0.28, 0.94 },
    solid   = { 0.06, 0.06, 0.13, 0.80 },
    edge    = { 0.84, 0.84, 0.94, 1.00 },
    low     = { 0.80, 0.79, 0.98, 1.00 },
    outline = { 0.04, 0.04, 0.10, 0.85 },
    pressed = { 0.06, 0.06, 0.20, 0.95 },
    white   = { 1.00, 1.00, 1.00, 1.00 },
    heading = { 0.92, 0.92, 0.95, 1.00 },
    orange  = { 1.00, 0.72, 0.32, 1.00 },
    off     = { 0.56, 0.58, 1.00, 1.00 },
    left    = { 0.52, 0.50, 0.68, 0.80 },
    right   = { 0.56, 0.50, 0.60, 0.40 },
};

-- Places in skin.png, which is 128 pixels wide and high
local pills     = { normal = 0, chosen = 32, off = 64 };
local tiles     = { empty = { 64, 0 }, chosen = { 96, 0 }, item = { 64, 32 } };
local corners   = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } };

-- Lines of a panel get lighter from the top to the bottom
local shades    = 12;

-- The arrows of the game, seen from the point and for a length of 1
local diamond   = { { -1.00, 0 }, { -0.83, 0.15 }, { -0.60, 0 }, { -0.83, -0.15 } };
local cream     = { light = { 0.86, 0.78, 0.70, 1 }, shade = { 0.62, 0.36, 0.14, 1 }, rim = { 0.80, 0.60, 0.42, 1 }, dark = { 0.16, 0.10, 0.08, 0.9 } };

function skin.load(path)
    skin.italic = imgui.AddFontFromFileTTF(path .. '\\roguelite-italic.ttf', 20);
    skin.plain  = imgui.AddFontFromFileTTF(path .. '\\roguelite-plain.ttf', 20);
    skin.title  = imgui.AddFontFromFileTTF(path .. '\\roguelite-title.ttf', 20);
end

-- When the device is there. Without the picture, buttons and tiles are plain boxes.
function skin.load_picture(path)
    local texture = ffi.new('IDirect3DTexture8*[1]');
    if (ffi.C.D3DXCreateTextureFromFileA(d3d.get_device(), path .. '\\skin.png', texture) ~= ffi.C.S_OK) then
        return;
    end
    skin.loaded     = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', texture[0]));
    skin.texture    = tonumber(ffi.cast('uint32_t', skin.loaded));
end

-- A part of the picture, stretched over a part of the screen
local function draw_part(list, x, y, w, h, from_x, from_y, from_w, from_h)
    list:AddImage(skin.texture, { x, y }, { x + w, y + h }, { from_x / 128, from_y / 128 }, { (from_x + from_w) / 128, (from_y + from_h) / 128 },
        imgui.GetColorU32(colors.white));
end

-- A line with soft ends, and softer lines above and below
local function draw_edge(list, x, y, w, color)
    local thick = math.max(1, math.floor(skin.size / 16 + 0.5));
    local soft  = math.min(w / 2, skin.size * 2.5);
    for row = -1, 1 do
        local strength  = row == 0 and 1 or 0.42;
        local full      = imgui.GetColorU32({ color[1], color[2], color[3], strength });
        local none      = imgui.GetColorU32({ color[1], color[2], color[3], 0 });
        local top       = y + row * thick;
        list:AddRectFilledMultiColor({ x, top }, { x + soft, top + thick }, none, full, full, none);
        list:AddRectFilled({ x + soft, top }, { x + w - soft, top + thick }, full, 0);
        list:AddRectFilledMultiColor({ x + w - soft, top }, { x + w, top + thick }, full, none, none, full);
    end
end

-- The letters of the game have a dark edge
local function draw_outline(list, x, y, text)
    local color     = imgui.GetColorU32(colors.outline);
    local offset    = math.max(1, skin.size / 16);
    for _, corner in ipairs(corners) do
        list:AddText({ x + corner[1] * offset, y + corner[2] * offset }, color, text);
    end
end

--[[
* The background of the current window. The title is on its upper edge.
*
* @param {string|nil} title
* @param {boolean} is_solid - It is over other text, so less of that shines through.
--]]
function skin.panel(title, is_solid)
    local x, y      = imgui.GetWindowPos();
    local w, h      = imgui.GetWindowSize();
    local list      = imgui.GetWindowDrawList();
    local top       = imgui.GetColorU32(colors.top);
    local bottom    = imgui.GetColorU32(colors.bottom);
    list:PushClipRect({ x - 20, y - 20 }, { x + w + 20, y + h + 20 }, false);
    if (is_solid) then
        list:AddRectFilled({ x, y }, { x + w, y + h }, imgui.GetColorU32(colors.solid), 0);
    end
    list:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, top, top, bottom, bottom);

    local lines = {};
    for shade = 1, shades do
        lines[shade] = imgui.GetColorU32({ 0.75, 0.76, 1.00, 0.015 + 0.095 * shade / shades });
    end

    -- The same two tables for all lines, because this happens in every frame
    local thick     = math.max(1, math.floor(skin.size / 8 + 0.3));
    local from, to  = { x, 0 }, { x + w, 0 };
    for row = 0, h - thick, thick * 2 do
        from[2], to[2] = y + row, y + row + thick;
        list:AddRectFilled(from, to, lines[1 + math.floor(row / h * shades)], 0);
    end

    local edge = math.max(1, math.floor(skin.size / 16 + 0.5));
    draw_edge(list, x, y + h - 2 * edge, w, colors.low);
    if (title == nil) then
        draw_edge(list, x, y + edge, w, colors.edge);
    else
        imgui.PushFont(skin.title, skin.size);
        local wide, high    = imgui.CalcTextSize(title);
        local left          = math.floor(x + (w - wide) / 2);
        local side          = left - x - 4;
        draw_edge(list, x, y + edge, side, colors.edge);
        draw_edge(list, left + wide + 4, y + edge, side, colors.edge);
        draw_outline(list, left, y + edge - math.floor(high / 2), title);
        list:AddText({ left, y + edge - math.floor(high / 2) }, imgui.GetColorU32(colors.heading), title);
        imgui.PopFont();
    end
    list:PopClipRect();
end

-- Letters with a dark edge, as one item for the layout
function skin.text(color, text)
    imgui.TextColored(color, text);
    local x, y = imgui.GetItemRectMin();
    local list = imgui.GetWindowDrawList();
    draw_outline(list, x, y, text);
    list:AddText({ x, y }, imgui.GetColorU32(color), text);
end

-- The lines of a text that fit into the space, with the current font
local function split_lines(text, space)
    local lines, line = {}, '';
    for part, stop in (text .. '\n'):gmatch('([^%s]*)(%s)') do
        local longer = line == '' and part or ('%s %s'):format(line, part);
        if (line ~= '' and imgui.CalcTextSize(longer) > space) then
            lines[#lines + 1]   = line;
            longer              = part;
        end
        line = longer;
        if (stop == '\n') then
            lines[#lines + 1]   = line;
            line                = '';
        end
    end
    return lines;
end

-- How high sentences are in this space
function skin.get_height(text, space)
    imgui.PushFont(skin.plain, skin.size);
    local _, each   = imgui.CalcTextSize('A');
    local height    = #split_lines(text, space) * each;
    imgui.PopFont();
    return height;
end

-- Sentences, up to a place in the window
function skin.wrapped_text(color, text, limit)
    imgui.PushFont(skin.plain, skin.size);
    local x, y      = imgui.GetCursorScreenPos();
    local space     = limit - (x - imgui.GetWindowPos());
    local _, each   = imgui.CalcTextSize('A');
    local lines     = split_lines(text, space);
    local list      = imgui.GetWindowDrawList();
    for number, line in ipairs(lines) do
        local top = y + (number - 1) * each;
        draw_outline(list, x, top, line);
        list:AddText({ x, top }, imgui.GetColorU32(color), line);
    end
    imgui.Dummy({ space, #lines * each });
    imgui.PopFont();
end

-- A pale bar over the whole width of the window, such as above the job levels in the game
function skin.heading(text)
    local left      = imgui.GetWindowPos();
    local wide      = imgui.GetWindowSize();
    local x, y      = imgui.GetCursorScreenPos();
    local _, high   = imgui.CalcTextSize(text);
    local list      = imgui.GetWindowDrawList();
    local from, to  = imgui.GetColorU32(colors.left), imgui.GetColorU32(colors.right);
    list:PushClipRect({ left, y }, { left + wide, y + high + 2 }, false);
    list:AddRectFilledMultiColor({ left, y }, { left + wide, y + high + 2 }, from, to, to, from);
    list:PopClipRect();
    imgui.SetCursorScreenPos({ x, y + 1 });
    skin.text(colors.heading, text);
end

--[[
* The arrow of the game for a target, and for what is chosen in a menu. Its point is at x and y.
*
* @param {number} angle - Where it points. 0 is to the right, and it grows clockwise.
* @param {table|nil} tones - Colors: light, shade, rim and dark.
--]]
function skin.draw_arrow(list, x, y, angle, length, tones)
    tones = tones or cream;
    local cos, sin = math.cos(angle) * length, math.sin(angle) * length;
    local function place(along, across)
        return { x + along * cos - across * sin, y + along * sin + across * cos };
    end
    local function fill(a, b, c, color)
        list:AddTriangleFilled(a, b, c, imgui.GetColorU32(color));
    end

    -- Everything once bigger and dark, for the edge
    local edge = math.max(0.045, 1.2 / length);
    for side = -1, 1, 2 do
        fill(place(edge * 2.5, 0), place(-0.68 - edge, side * (0.29 + edge * 1.4)), place(-0.50 - edge, 0), tones.dark);
        fill(place(-1 - edge * 1.3, 0), place(-0.83, side * (0.15 + edge * 1.3)), place(-0.60 + edge, 0), tones.dark);
    end

    fill(place(0, 0), place(-0.68, -0.29), place(-0.50, 0), tones.light);
    fill(place(0, 0), place(-0.68, 0.29), place(-0.50, 0), tones.rim);
    fill(place(-0.08, 0), place(-0.58, 0.19), place(-0.46, 0), tones.shade);
    fill(place(unpack(diamond[1])), place(unpack(diamond[4])), place(unpack(diamond[3])), tones.light);
    fill(place(unpack(diamond[1])), place(unpack(diamond[2])), place(unpack(diamond[3])), tones.rim);
    fill(place(-0.93, 0), place(-0.82, 0.08), place(-0.68, 0), tones.shade);
end

--[[
* A round button. Returns whether it was clicked.
*
* @param {string} label - What is after ## is only its name for ImGui.
* @param {table} size - 0 is as wide as the text needs, and as high as other things on a line.
* @param {boolean} is_chosen - It stays orange.
* @param {boolean} is_off - It can't be clicked.
--]]
function skin.button(label, size, is_chosen, is_off)
    local text          = label:match('^(.-)##') or label;
    local wide, high    = imgui.CalcTextSize(text);
    local h             = size[2] > 0 and size[2] or imgui.GetFrameHeight();
    local w             = size[1] > 0 and size[1] or wide + h;
    local x, y          = imgui.GetCursorScreenPos();
    imgui.BeginDisabled(is_off == true);
    local is_clicked    = imgui.InvisibleButton(label, { w, h });
    imgui.EndDisabled();
    local is_hovered    = imgui.IsItemHovered() and not is_off;
    local is_orange     = is_chosen or is_hovered;
    local list          = imgui.GetWindowDrawList();

    if (skin.texture ~= nil) then
        local row = is_off and pills.off or is_orange and pills.chosen or pills.normal;
        local cap = math.min(h / 2, w / 2);
        draw_part(list, x, y, cap, h, 0, row, 16, 32);
        draw_part(list, x + cap, y, w - 2 * cap, h, 16, row, 32, 32);
        draw_part(list, x + w - cap, y, cap, h, 48, row, 16, 32);
    else
        list:AddRectFilled({ x, y }, { x + w, y + h }, imgui.GetColorU32(is_orange and { 0.60, 0.36, 0.18, 1 } or colors.left), h / 2);
    end

    -- At the left as in the menus of the game, unless there is only a sign on it
    local is_sign   = w < h * 1.5;
    local left      = math.floor(x + (is_sign and (w - wide) / 2 or h * 0.45));
    local upper     = math.floor(y + (h - high) / 2 - h * 0.03);
    local drop      = math.max(1, skin.size / 12);
    list:AddText({ left + drop, upper + drop }, imgui.GetColorU32(colors.pressed), text);
    draw_outline(list, left, upper, text);
    list:AddText({ left, upper }, imgui.GetColorU32(is_off and colors.off or is_orange and colors.orange or colors.white), text);

    if (is_hovered and not is_sign) then
        list:PushClipRect({ x - h * 2, y - h }, { x + w, y + h * 2 }, false);
        skin.draw_arrow(list, x + h * 0.12, y + h * 0.48, 0, h * 1.1);
        list:PopClipRect();
    end
    return is_clicked;
end

--[[
* A square for an icon. kind is empty, chosen or item.
--]]
function skin.tile(x, y, side, kind)
    local list = imgui.GetWindowDrawList();
    if (skin.texture ~= nil) then
        local place = tiles[kind];
        draw_part(list, x, y, side, side, place[1] + 0.5, place[2] + 0.5, 31, 31);
    else
        list:AddRectFilled({ x, y }, { x + side, y + side }, imgui.GetColorU32(colors.left), 0);
    end
    if (kind == 'chosen') then
        list:AddRect({ x, y }, { x + side, y + side }, imgui.GetColorU32({ 1.00, 0.45, 0.22, 1 }), 0, 0, 2);
    end
end

-- What is behind the mouse, until end_tooltip
function skin.begin_tooltip()
    imgui.PushStyleColor(ImGuiCol_PopupBg, { 0, 0, 0, 0 });
    imgui.BeginTooltip();
    skin.panel(nil, true);
end

function skin.end_tooltip()
    imgui.EndTooltip();
    imgui.PopStyleColor(1);
end

return skin;
