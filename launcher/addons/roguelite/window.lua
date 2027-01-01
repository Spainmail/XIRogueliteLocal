--[[
* Draws the run window. It has a button to make it small, and none to close it.
--]]

local bit       = require('bit');
local imgui     = require('imgui');
local notes     = require('notes');
local protocol  = require('protocol');

local window = {
    font        = nil,
    scale       = 75,       -- How big everything is, in percent. The player can change it.
    default_scale = 75,
    smallest    = 50,
    biggest     = 150,
    minimized   = false,
    position    = { 20, 160 },
    size        = { 0, 0 },
    placed      = false,    -- The saved position was used
    chosen      = {},       -- The option that was clicked in each chest, and waits for the second click
    confirm     = nil,      -- The command that waits for an answer in the confirmation
    boons       = {},       -- Which chests have their window open, by index
    small       = {},       -- Which of these windows are only a title
    seen        = {},       -- Which chests had their window opened by itself
    equipment   = false,    -- The window for the armor of companions is open
    companion   = nil,      -- Whose armor it shows, by id
    slot        = 5,        -- The slot that was clicked in it. The body at first.
    finished    = nil,      -- The results that were closed. The server needs a moment to take them away.
    asked       = 0,        -- When that was
    shop        = nil,      -- What a shopkeeper offers, while the player looks at it
    bosses      = nil,      -- The mini-bosses to choose from, while the player looks at them
    list        = 1,        -- Which of the lists of the shop is open
    page        = 1,        -- Of that list
    good        = nil,      -- The one that was clicked, by its place in the list
    orders      = false,    -- The window for the orders of companions is open
    orders_small = false,   -- It only shows the buttons for two-hour abilities
    orders_corner = nil,    -- Its top right corner, where the button for its size is
    orders_placed = 0,      -- For how many pictures it is still put there. A new size takes two.
    clock       = nil,      -- The time in this zone: limit, started and stopped
    waiting     = 0,        -- Until when the buttons are off, after one of them was used
};

local colors = {
    title       = { 1.00, 0.86, 0.52, 1.00 },
    text        = { 0.94, 0.96, 1.00, 1.00 },
    dim         = { 0.62, 0.70, 0.84, 1.00 },
    good        = { 0.56, 0.90, 0.62, 1.00 },
    warning     = { 1.00, 0.66, 0.45, 1.00 },
    border      = { 0.60, 0.70, 0.90, 0.85 },
    line        = { 0.60, 0.70, 0.90, 0.30 },
    top         = { 0.10, 0.16, 0.38, 0.80 },
    bottom      = { 0.03, 0.05, 0.16, 0.80 },
    card        = { 0.16, 0.24, 0.50, 0.55 },
    button      = { 0.24, 0.35, 0.68, 0.80 },
    hovered     = { 0.24, 0.35, 0.68, 0.80 },
    chosen      = { 0.30, 0.44, 0.82, 0.95 },
    solid       = { 0.03, 0.05, 0.14, 0.90 },
    augment     = { 0.62, 0.86, 1.00, 1.00 },
    outline     = { 0.60, 0.70, 0.90, 0.55 },
    cell        = { 0.02, 0.03, 0.10, 0.60 },
    empty       = { 0.60, 0.70, 0.90, 0.25 },
};

-- xi.roguelite.rarity in scripts/globals/roguelite_chests.lua
local rarities = {
    { name = 'Common',    color = { 0.94, 0.96, 1.00, 1.00 } },
    { name = 'Rare',      color = { 0.45, 0.78, 1.00, 1.00 } },
    { name = 'Legendary', color = { 1.00, 0.72, 0.25, 1.00 } },
};

-- xi.slot, only the gear that a run finds
local slots = { [0] = 'Main', [1] = 'Sub', [2] = 'Range', [3] = 'Ammo', [4] = 'Head', [5] = 'Body', [6] = 'Hands', [7] = 'Legs', [8] = 'Feet', [9] = 'Neck', [10] = 'Waist',
    [11] = 'Ear', [12] = 'Ear', [13] = 'Ring', [14] = 'Ring', [15] = 'Back' };

-- Earrings and rings fit both slots, and are sent with the first one
local first_slot = { [12] = 11, [14] = 13 };

-- All of xi.slot, in the order of the equipment menu of the game
local grid = {
    { 0, 'Main' }, { 1, 'Sub' },    { 2, 'Range' },  { 3, 'Ammo' },
    { 4, 'Head' }, { 9, 'Neck' },   { 11, 'Ear' },   { 12, 'Ear' },
    { 5, 'Body' }, { 6, 'Hands' },  { 13, 'Ring' },  { 14, 'Ring' },
    { 15, 'Back' }, { 10, 'Waist' }, { 7, 'Legs' },  { 8, 'Feet' },
};

local padding   = 10;
local goods_per_page = 8;
local max_lines = 12; -- Of job upgrades, before they become one text
local edge      = 20; -- Between a window on the right and the edge of the screen

local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoBackground);

-- The background of the current window
local function draw_panel()
    local x, y  = imgui.GetWindowPos();
    local w, h  = imgui.GetWindowSize();
    local list  = imgui.GetWindowDrawList();
    local top, bottom = imgui.GetColorU32(colors.top), imgui.GetColorU32(colors.bottom);
    list:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, top, top, bottom, bottom);
    list:AddRect({ x, y }, { x + w, y + h }, imgui.GetColorU32(colors.border), 0, 0, 1);
end

-- So many digits wide, so that it fits every font
local function get_width(digits)
    local width = imgui.CalcTextSize('0');
    return math.floor(width * (digits or 38));
end

local function center_next()
    local display = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ display.x / 2, display.y / 2 }, ImGuiCond_Appearing, { 0.5, 0.5 });
end

-- At the right edge, or so far to the left of it
local function right_next(offset)
    local display = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ display.x - edge - offset, display.y / 2 }, ImGuiCond_Appearing, { 1, 0.5 });
end

local function rarity(id)
    return rarities[id] or rarities[1];
end

-- Text that ends at the right edge, on the line of the last item
local function right_text(color, text, width)
    local size = imgui.CalcTextSize(text);
    imgui.SameLine(padding + width - size);
    imgui.TextColored(color, text);
end

local function wrapped_text(color, text, width)
    imgui.PushTextWrapPos(padding + width);
    imgui.TextColored(color, text);
    imgui.PopTextWrapPos();
end

local function heading(text, width)
    imgui.Dummy({ width, 2 });
    local x, y = imgui.GetCursorScreenPos();
    imgui.GetWindowDrawList():AddLine({ x, y }, { x + width, y }, imgui.GetColorU32(colors.line), 1);
    imgui.Dummy({ width, 2 });
    imgui.TextColored(colors.title, text);
end

-- Buttons are off for a moment after one was used, so that a double click doesn't do two things
local function button(label, size, now)
    imgui.BeginDisabled(now < window.waiting);
    local pressed = imgui.Button(label, size);
    imgui.EndDisabled();
    return pressed;
end

local function use(command, send, now)
    window.confirm  = nil;
    window.waiting  = now + 2;
    send(command);
end

--[[
* The title, and the button that makes the window small or big again. Returns true if it was pressed.
--]]
local function render_header(text, color, width, is_small)
    imgui.AlignTextToFramePadding();
    imgui.TextColored(color, text);
    local side = imgui.GetFrameHeight();
    imgui.SameLine(padding + width - side);
    return imgui.Button(is_small and '+##size' or '-##size', { side, side });
end

local function render_progress(state, width)
    local x, y  = imgui.GetCursorScreenPos();
    local list  = imgui.GetWindowDrawList();
    local gap   = 4;
    local each  = (width - gap * (state.rooms - 1)) / state.rooms;
    for room = 1, state.rooms do
        local left      = x + (room - 1) * (each + gap);
        local color     = colors.empty;
        if (room < state.room or (room == state.room and state.state == protocol.state.CLEARED)) then
            color = colors.good;
        elseif (room == state.room) then
            color = colors.title;
        end
        list:AddRectFilled({ left, y }, { left + each, y + 5 }, imgui.GetColorU32(color), 2);
    end
    imgui.Dummy({ width, 7 });
end

local function render_objectives(state, width, send, now)
    heading('Objectives', width);
    if (state.state == protocol.state.TRAVEL) then
        imgui.TextColored(colors.dim, 'On the way...');
        return;
    end

    local has_heading = false;
    for _, objective in ipairs(state.objectives) do
        local is_side = objective.points > 0;
        if (is_side and not has_heading) then
            has_heading = true;
            heading('Bonus Objectives', width);
        end

        local is_over = objective.done or objective.failed;
        wrapped_text(is_over and colors.dim or colors.text, objective.text, width - imgui.CalcTextSize('Shown   '));
        if (objective.done) then
            right_text(colors.good, 'Done', width);
        elseif (objective.failed) then
            right_text(colors.dim, 'Failed', width);
        elseif (objective.left == 0 and is_side) then
            imgui.TextColored(colors.dim, ('  %d job points'):format(objective.points)); -- Nothing to look for
        elseif (objective.left > 0) then
            local label         = objective.tracked and 'Shown' or 'Show';
            local label_width   = imgui.CalcTextSize(label);
            imgui.SameLine(padding + width - label_width - 12);
            imgui.PushStyleColor(ImGuiCol_Button, objective.tracked and colors.chosen or colors.button);
            imgui.PushStyleVar(ImGuiStyleVar_FramePadding, { 6, 0 });
            if (button(('%s##map%d'):format(label, objective.id), { 0, 0 }, now)) then
                window.waiting = now + 1;
                send(('!run track %d'):format(objective.id));
            end
            imgui.PopStyleVar(1);
            imgui.PopStyleColor(1);

            local place = ('%d yalms %s'):format(objective.distance, objective.point);
            if (not is_side) then
                imgui.TextColored(colors.dim, ('  %d left, nearest %s'):format(objective.left, place));
            else
                imgui.TextColored(colors.dim, '  ' .. place);
                right_text(colors.dim, ('%d job points'):format(objective.points), width);
            end
        end
    end
end

--[[
* A box with an upgrade in it. The first click chooses it, and a button below obtains it.
--]]
local function render_option(chest, number, option, width)
    local inner         = width - 16;
    local _, name       = imgui.CalcTextSize(option.name);
    local _, text       = imgui.CalcTextSize(option.text, false, inner);
    local height        = name + text + 14;
    local x, y          = imgui.GetCursorScreenPos();
    local is_chosen     = window.chosen[chest.index] == number;

    if (imgui.InvisibleButton(('##option%d_%d'):format(chest.index, number), { width, height })) then
        window.chosen[chest.index] = not is_chosen and number or nil;
    end
    local color         = is_chosen and colors.chosen or (imgui.IsItemHovered() and colors.hovered or colors.card);
    local after_x, after_y = imgui.GetCursorScreenPos();

    local list = imgui.GetWindowDrawList();
    list:AddRectFilled({ x, y }, { x + width, y + height }, imgui.GetColorU32(color), 4);
    list:AddRectFilled({ x, y }, { x + 3, y + height }, imgui.GetColorU32(rarity(option.rarity).color), 2);

    imgui.SetCursorScreenPos({ x + 10, y + 5 });
    imgui.TextColored(rarity(option.rarity).color, option.name);
    local label = option.owned > 0 and ('Current: %d'):format(option.owned) or (option.rarity > 1 and rarity(option.rarity).name or '');
    if (label ~= '') then
        right_text(colors.dim, label, width - 8);
    end
    imgui.SetCursorScreenPos({ x + 10, y + 9 + name });
    wrapped_text(colors.text, option.text, 10 + inner);
    imgui.SetCursorScreenPos({ after_x, after_y });
end

local function render_rewards(state, width, now)
    if (#state.chests == 0) then
        return;
    end

    heading(#state.chests > 1 and ('Rewards: %d'):format(#state.chests) or ('%s Reward'):format(state.chests[1].kind), width);
    for _, chest in ipairs(state.chests) do
        imgui.PushStyleColor(ImGuiCol_Button, window.boons[chest.index] and colors.chosen or colors.button);
        local label = chest.kind == 'Boon' and 'Choose a boon' or 'Choose an attachment';
        if (button(('%s##boon%d'):format(label, chest.index), { width, 0 }, now)) then
            window.boons[chest.index] = not window.boons[chest.index] or nil;
            window.chosen[chest.index] = nil;
            window.small[chest.index] = nil;
        end
        imgui.PopStyleColor(1);
    end
end

local function render_boon_choice(chest, width, send, now)
    imgui.Dummy({ width, 2 });
    for number, option in ipairs(chest.options) do
        render_option(chest, number, option, width);
    end
    imgui.Dummy({ width, 2 });

    local option = chest.options[window.chosen[chest.index]];
    if (option ~= nil and button(('Obtain %s##obtain%d'):format(option.name, chest.index), { width, 0 }, now)) then
        use(('!run pick %d %d'):format(chest.index, window.chosen[chest.index]), send, now);
        window.boons[chest.index] = nil;
        window.chosen[chest.index] = nil;
    end
    if (button(('Decide later##later%d'):format(chest.index), { width, 0 }, now)) then
        window.boons[chest.index] = nil;
        window.chosen[chest.index] = nil;
    end
    imgui.TextColored(colors.dim, 'Lost when you leave this zone.');
end

--[[
* The options of each chest that was opened, in windows of their own. The player can go on playing meanwhile.
--]]
local function render_boon_windows(state, send, now)
    -- Those of the last zone are gone
    local boons, chosen, small, seen = {}, {}, {}, {};
    for _, chest in ipairs(state.chests) do
        boons[chest.index]  = window.boons[chest.index] or not window.seen[chest.index] or nil; -- A new one opens by itself
        seen[chest.index]   = true;
        chosen[chest.index] = window.chosen[chest.index];
        small[chest.index]  = window.small[chest.index];
    end
    window.boons    = boons;
    window.chosen   = chosen;
    window.small    = small;
    window.seen     = seen;

    -- The first on the right, the others beside it, closer together when the screen is too small for that
    local width = get_width();
    local whole = width + 2 * padding + 8;
    local step  = math.min(whole, (imgui.GetIO().DisplaySize.x - whole - edge) / math.max(1, #state.chests - 1));

    for number, chest in ipairs(state.chests) do
        if (window.boons[chest.index]) then
            right_next((number - 1) * step);
            if (imgui.Begin(('%s Reward##%d'):format(chest.kind, chest.index), { true }, flags)) then
                draw_panel();
                local is_small = window.small[chest.index];
                if (render_header((is_small and '%s Reward' or '%s Reward: Choose one'):format(chest.kind), colors.title, width, is_small)) then
                    window.small[chest.index] = not is_small or nil;
                end
                if (not is_small) then
                    render_boon_choice(chest, width, send, now);
                end
            end
            imgui.End();
        end
    end
end

--[[
* What the mouse is on, in the manner of the item window of the game. bonuses are the augments, or nil. note is one
* more line, or nil. level is the one of the server, which has a lower one for some jugs than the files of the game.
--]]
local function render_item(items, item_id, name, label, bonuses, note, level)
    local item  = items.get_text(item_id);
    local icon  = items.get_icon(item_id);
    local width = get_width(34);
    local side  = 36;

    imgui.PushStyleColor(ImGuiCol_PopupBg, { 0, 0, 0, 0 });
    imgui.BeginTooltip();

    -- Over other text, so less of that shines through
    local left, top     = imgui.GetWindowPos();
    local wide, high    = imgui.GetWindowSize();
    imgui.GetWindowDrawList():AddRectFilled({ left, top }, { left + wide, top + high }, imgui.GetColorU32(colors.solid), 0);
    draw_panel();

    local x, y = imgui.GetCursorScreenPos();
    if (icon ~= nil) then
        imgui.GetWindowDrawList():AddImage(icon, { x, y }, { x + 32, y + 32 });
    end

    imgui.Indent(side);
    imgui.TextColored(colors.text, items.get_name(item_id, name));
    if (item ~= nil and (item.rare or item.ex)) then
        right_text(colors.title, (item.rare and 'Rare ' or '') .. (item.ex and 'Ex' or ''), width);
    end
    if (label ~= nil) then
        imgui.TextColored(colors.text, ('[%s]%s'):format(label, item ~= nil and item.races or ''));
    end
    if (item ~= nil) then
        wrapped_text(colors.text, item.text, width);
        level = level or item.level;
        if (level > 0) then
            wrapped_text(colors.text, ('Lv.%d %s'):format(level, item.jobs), width);
        end
    end
    for bonus in (bonuses or ''):gmatch('[^,]+') do
        imgui.TextColored(colors.augment, (bonus:gsub('^ ', '')));
    end
    if (note ~= nil and note ~= '') then
        -- An item in braces is told by its number
        local text = note:gsub('{(%d+)}', function (number)
            return items.get_name(tonumber(number), 'another piece');
        end);
        wrapped_text(colors.dim, text, width);
    end
    imgui.Unindent(side);
    imgui.Dummy({ width, 1 });

    imgui.EndTooltip();
    imgui.PopStyleColor(1);
end

--[[
* A square with an icon, or with a word if there is none. Returns if it was clicked, and if the mouse is on it.
--]]
local function render_cell(id, x, y, cell, icon, label, color, is_open)
    imgui.SetCursorScreenPos({ x, y });
    local is_clicked    = imgui.InvisibleButton(id, { cell, cell });
    local is_hovered    = imgui.IsItemHovered();
    local list          = imgui.GetWindowDrawList();
    list:AddRectFilled({ x + 1, y + 1 }, { x + cell - 1, y + cell - 1 }, imgui.GetColorU32((is_open or is_hovered) and colors.hovered or colors.cell), 0);
    list:AddRect({ x, y }, { x + cell, y + cell }, imgui.GetColorU32(is_open and colors.title or colors.outline), 0, 0, 1);

    if (icon ~= nil) then
        list:AddImage(icon, { x + 2, y + 2 }, { x + cell - 2, y + cell - 2 });
    else
        local text_width, text_height = imgui.CalcTextSize(label);
        imgui.SetCursorScreenPos({ x + (cell - text_width) / 2, y + (cell - text_height) / 2 });
        imgui.TextColored(color, label);
    end
    return is_clicked, is_hovered;
end

local function render_gear(state, width, items, send, now)
    for _, chest in ipairs(state.gear_chests) do
        heading('Gear chest', width);
        imgui.TextColored(colors.text, ('%d pieces of gear for the party'):format(chest.pieces));
        if (button(('Open it##gear%d'):format(chest.index), { width, 0 }, now)) then
            use(('!run open %d'):format(chest.index), send, now);
        end
    end

    -- Only from this zone. The equipment window has all of it.
    local found = {};
    for _, piece in ipairs(state.armor) do
        if (piece.is_new) then
            table.insert(found, piece);
        end
    end

    if (#found > 0) then
        heading('Found gear', width);
        local cell      = math.max(28, get_width(5));
        local columns   = math.floor(width / cell);
        local left, top = imgui.GetCursorScreenPos();
        for number, piece in ipairs(found) do
            local x = left + (number - 1) % columns * cell;
            local y = top + math.floor((number - 1) / columns) * cell;
            local _, is_hovered = render_cell(('##piece%d'):format(number), x, y, cell, items.get_icon(piece.item), slots[piece.slot], colors.text, false);
            if (is_hovered) then
                render_item(items, piece.item, piece.name, slots[piece.slot], piece.text, piece.note, piece.level);
            end
        end
        imgui.SetCursorScreenPos({ left, top });
        imgui.Dummy({ width, math.ceil(#found / columns) * cell });
    elseif (state.player ~= nil) then
        heading('Gear', width);
    end

    if (state.player ~= nil and button('Party Equipment', { width, 0 }, now)) then
        window.equipment = not window.equipment;
    end
    if (#state.orders > 0 and button('Party Orders', { width, 0 }, now)) then
        window.orders = not window.orders;
        window.orders_placed = 2;
    end
end

--[[
* The equipment of someone, in the places of the equipment menu of the game.
--]]
local function render_grid(state, companion, cell, items)
    local left, top = imgui.GetCursorScreenPos();
    for number, place in ipairs(grid) do
        local slot, label   = place[1], place[2];
        local worn          = companion.worn[slot];
        local x             = left + (number - 1) % 4 * cell;
        local y             = top + math.floor((number - 1) / 4) * cell;
        local icon          = worn ~= nil and items.get_icon(worn.item) or nil;

        local is_clicked, is_hovered = render_cell(('##slot%d'):format(slot), x, y, cell, icon, label, worn ~= nil and colors.text or colors.dim, window.slot == slot);
        if (is_clicked and slots[slot] ~= nil) then
            window.slot = slot;
        end
        if (is_hovered and worn ~= nil) then
            local piece = state.armor[worn.found];
            render_item(items, worn.item, worn.name, label, piece ~= nil and piece.text or nil, piece ~= nil and piece.note or nil, worn.level);
        end
    end

    -- The whole grid is one item for the layout
    imgui.SetCursorScreenPos({ left, top });
    imgui.Dummy({ cell * 4, cell * 4 });
end

--[[
* A line with an icon and a name. Returns if it was clicked, and if the mouse is on it.
--]]
local function render_choice(items, item_id, name, color, id, width)
    local list      = imgui.GetWindowDrawList();
    local size      = imgui.GetTextLineHeight() + 8;
    local x, y      = imgui.GetCursorScreenPos();
    local clicked   = imgui.InvisibleButton(id, { width, size });
    local hovered   = imgui.IsItemHovered();
    local after_x, after_y = imgui.GetCursorScreenPos();
    if (hovered) then
        list:AddRectFilled({ x, y }, { x + width, y + size }, imgui.GetColorU32(colors.hovered), 0);
    end

    local icon = item_id ~= nil and items.get_icon(item_id) or nil;
    if (icon ~= nil) then
        list:AddImage(icon, { x + 1, y + 1 }, { x + size - 1, y + size - 1 });
    end
    imgui.SetCursorScreenPos({ x + size + 4, y + 4 });
    imgui.TextColored(color, name);
    imgui.SetCursorScreenPos({ after_x, after_y });
    return clicked, hovered;
end

--[[
* The found armor for the slot that was clicked. One click puts it on, because it can be changed back.
--]]
local function render_choices(state, companion, width, items, send, now)
    local worn  = companion.worn[window.slot];
    local any   = false;

    imgui.TextColored(colors.title, slots[window.slot]);
    imgui.BeginDisabled(not companion.can_change or now < window.waiting);
    for index = #state.armor, 1, -1 do
        local piece = state.armor[index];
        if (piece.slot == (first_slot[window.slot] or window.slot) and companion.fits[index]) then
            any = true;
            local is_worn = worn ~= nil and worn.found == index;
            local clicked, hovered = render_choice(items, piece.item, items.get_name(piece.item, piece.name), is_worn and colors.good or colors.text, ('##choice%d'):format(index), width);
            if (clicked and not is_worn) then
                window.waiting = now + 1;
                send(('!run wear %d %d %d'):format(companion.id, index, window.slot));
            end
            if (hovered) then
                render_item(items, piece.item, piece.name, slots[piece.slot], piece.text, piece.note, piece.level);
            end
        end
    end
    imgui.EndDisabled();
    imgui.Dummy({ width, 1 }); -- ImGui wants an item after a cursor that was moved

    if (not any) then
        imgui.TextColored(colors.dim, 'Nothing that fits yet');
    end
end

-- If an item from the bag goes into a slot. A weapon goes into the second hand only with Dual Wield.
local function fits_slot(player, items, item_id, slot)
    local item  = items.get_text(item_id);
    local mask  = item ~= nil and item.slots or 0;
    if (slot == 1 and bit.band(mask, 1) ~= 0 and not player.can_dual_wield) then
        return false;
    end
    return bit.band(mask, bit.lshift(1, slot)) ~= 0;
end

--[[
* What the player has for the slot that was clicked, as in the equipment menu of the game.
--]]
local function render_bag(state, player, width, items, now)
    local worn_in = {};
    for slot, worn in pairs(player.worn) do
        worn_in[worn.index] = slot;
    end

    imgui.TextColored(colors.title, slots[window.slot]);
    imgui.BeginDisabled(not player.can_change or now < window.waiting);

    local any = false;
    if (player.worn[window.slot] ~= nil) then
        any = true;
        if (render_choice(items, nil, 'Remove', colors.dim, '##remove', width)) then
            window.waiting = now + 1;
            window.equip(0, window.slot);
        end
    end

    for _, piece in ipairs(player.bag) do
        if (fits_slot(player, items, piece.item, window.slot)) then
            any = true;
            local slot  = worn_in[piece.index];
            local color = slot == window.slot and colors.good or slot ~= nil and colors.dim or colors.text;
            local clicked, hovered = render_choice(items, piece.item, items.get_name(piece.item, piece.name), color, ('##bag%d'):format(piece.index), width);
            -- The game doesn't move a piece from one ear, finger or hand to the other either
            if (clicked and slot == nil) then
                window.waiting = now + 1;
                window.equip(piece.index, window.slot);
            end
            if (hovered) then
                local found = state.armor[piece.found] or {};
                render_item(items, piece.item, piece.name, slots[window.slot], found.text, found.note, piece.level);
            end
        end
    end
    imgui.EndDisabled();
    imgui.Dummy({ width, 1 });

    if (not any) then
        imgui.TextColored(colors.dim, 'Nothing that fits');
    end
end

-- What was bought for the job in the launcher and is active at this level
local function render_upgrades(texts, width)
    heading('Active job upgrades', width);
    if (#texts == 0) then
        imgui.TextColored(colors.dim, 'None at this level');
        return;
    end

    -- A line for each, while there is space for that
    if (#texts > max_lines) then
        wrapped_text(colors.text, table.concat(texts, ', '), width);
        return;
    end

    for _, text in ipairs(texts) do
        local name, value = text:match('^(.-) ([+-]%d.*)$');
        if (name == nil) then
            name, value = text:match('^(.-): (.+)$');
        end

        if (name == nil or imgui.CalcTextSize(name .. value) + 12 > width) then
            wrapped_text(colors.text, text, width);
        else
            imgui.TextColored(colors.text, name);
            right_text(colors.good, value, width);
        end
    end
end

--[[
* What a companion ate, and the food of the player that they can have. It waits until the food before wears off.
--]]
local function render_food(state, companion, width, items, send, now)
    local meal = state.meals[companion.id] or { eaten = 0, waiting = 0 };
    heading('Food', width);
    imgui.TextColored(meal.eaten > 0 and colors.text or colors.dim, meal.eaten > 0 and items.get_name(meal.eaten, 'Food') or 'None');
    if (meal.waiting > 0) then
        right_text(colors.good, 'Next: ' .. items.get_name(meal.waiting, 'Food'), width);
    end

    if (#state.foods == 0) then
        imgui.TextColored(colors.dim, 'You have no food to give.');
        return;
    end

    for _, food in ipairs(state.foods) do
        if (button(('Give %s (%d)##food%d'):format(items.get_name(food.item, 'Food'), food.count, food.item), { width, 0 }, now)) then
            window.waiting = now + 1;
            send(('!run feed %d %d'):format(companion.id, food.item));
        end
        if (imgui.IsItemHovered()) then
            render_item(items, food.item, 'Food');
        end
    end
end

--[[
* What everyone wears, and what was bought for their job. The player can also use the menu of the game.
--]]
local function render_equipment_window(state, items, send, now)
    local members = { state.player };
    for _, companion in ipairs(state.companions) do
        table.insert(members, companion);
    end

    if (not window.equipment or #members == 0) then
        window.equipment = false;
        return;
    end

    local companion = members[1];
    for _, other in ipairs(members) do
        if (other.id == window.companion) then
            companion = other;
        end
    end

    center_next();
    if (imgui.Begin('Party Equipment', { true }, flags)) then
        draw_panel();

        local cell      = math.max(28, get_width(6));
        local side      = get_width(25);
        local width     = cell * 4 + 10 + side;

        -- Three names on a line
        local each = math.floor((width - 12) / 3);
        for number, other in ipairs(members) do
            if (number % 3 ~= 1) then
                imgui.SameLine(0, 6);
            end
            imgui.PushStyleColor(ImGuiCol_Button, other == companion and colors.chosen or colors.button);
            if (imgui.Button(('%s##companion%d'):format(other.name, other.id), { each, 0 })) then
                window.companion = other.id;
            end
            imgui.PopStyleColor(1);
        end
        imgui.Dummy({ width, 2 });
        imgui.TextColored(colors.title, companion.name);
        right_text(colors.text, ('%s Lv.%d'):format(companion.job, companion.level), width);

        render_grid(state, companion, cell, items);
        imgui.SameLine(0, 10);
        imgui.BeginGroup();
        if (companion.is_player) then
            render_bag(state, companion, side, items, now);
        else
            render_choices(state, companion, side, items, send, now);
        end
        imgui.EndGroup();

        render_upgrades(state.upgrades[companion.name] or {}, width);
        if (not companion.is_player) then
            render_food(state, companion, width, items, send, now);
        end
        imgui.Dummy({ width, 2 });
        if (companion.is_player and not companion.can_change) then
            wrapped_text(colors.warning, 'You can\'t change gear now.', width);
        elseif (not companion.can_change) then
            wrapped_text(colors.warning, ('%s can\'t change gear during a fight.'):format(companion.name), width);
        else
            wrapped_text(colors.dim, 'Click a slot, then a piece on the right to put it on.', width);
        end

        if (imgui.Button('Close', { width, 0 })) then
            window.equipment = false;
        end
    end
    imgui.End();
end

local role_names = { auto = 'Auto', tank = 'Tank', offtank = 'Off-tank', fighter = 'Fighter', shooter = 'Shooter', healer = 'Healer', caster = 'Caster' };

-- A list that opens below its button. choices have a value and a name. Returns the value that was clicked.
local function render_list(id, width, chosen, choices)
    local shown = '';
    for _, choice in ipairs(choices) do
        shown = choice.value == chosen and choice.name or shown;
    end

    local clicked = nil;
    imgui.PushItemWidth(width);
    if (imgui.BeginCombo(id, shown, ImGuiComboFlags_HeightLarge)) then
        for number, choice in ipairs(choices) do
            if (imgui.Selectable(('%s##%s%d'):format(choice.name, id, number), choice.value == chosen)) then
                clicked = choice.value;
            end
        end
        imgui.EndCombo();
    end
    imgui.PopItemWidth();
    return clicked;
end

--[[
* The two-hour ability as a small button with its icon. It shows the time until it is ready again.
--]]
local function render_two_hour(name, order, width, give, now, items)
    local two_hour = order.two_hour;
    if (two_hour == nil) then
        imgui.Dummy({ width, 1 });
        return;
    end

    local left      = two_hour.left;
    local is_ready  = two_hour.is_known and left <= 0;
    local icon      = items.get_status_icon(two_hour.icon);
    local height    = imgui.GetFrameHeight();
    local x, y      = imgui.GetCursorScreenPos();
    local list      = imgui.GetWindowDrawList();

    local is_clicked    = imgui.InvisibleButton(('##twohour%d'):format(order.id), { width, height });
    local is_hovered    = imgui.IsItemHovered();
    local color         = is_ready and (is_hovered and colors.hovered or colors.button) or colors.cell;
    list:AddRectFilled({ x, y }, { x + width, y + height }, imgui.GetColorU32(color), 3);

    local label, hint = two_hour.name:sub(1, 4), 'Click to use it';
    if (left > 0) then
        label   = ('%d:%02d'):format(math.floor(left / 60), left % 60);
        hint    = 'Ready in ' .. label;
    elseif (not two_hour.is_known) then
        hint = 'Not learned yet';
    end

    if (icon ~= nil and left <= 0) then
        local middle = x + width / 2;
        list:AddImage(icon, { middle - height / 2 + 1, y + 1 }, { middle + height / 2 - 1, y + height - 1 });
        if (not is_ready) then
            list:AddRectFilled({ x, y }, { x + width, y + height }, imgui.GetColorU32({ 0, 0, 0, 0.6 }), 3);
        end
    else
        local text_width, text_height = imgui.CalcTextSize(label);
        list:AddText({ x + (width - text_width) / 2, y + (height - text_height) / 2 }, imgui.GetColorU32(is_ready and colors.title or colors.dim), label);
    end

    if (is_hovered) then
        imgui.PushStyleColor(ImGuiCol_PopupBg, colors.solid);
        imgui.BeginTooltip();
        imgui.TextColored(colors.title, two_hour.name);
        imgui.TextColored(colors.text, hint);
        imgui.EndTooltip();
        imgui.PopStyleColor(1);
    end

    if (is_clicked and is_ready and now >= window.waiting) then
        give(name, '2hr');
    end
end

-- The choices of the three lists for a companion
local function get_choices(state, companion, order)
    local roles = {};
    for _, role in ipairs(order.roles) do
        -- What they do now can be another role than the order, such as with auto
        local name = role_names[role] or role;
        if (role == order.role and order.doing ~= role) then
            name = ('%s (%s)'):format(name, role_names[order.doing] or order.doing);
        end
        table.insert(roles, { value = role, name = name });
    end

    local skills = { { value = 'auto', name = 'Auto' }, { value = 'hold', name = 'Never' } };
    for _, skill in ipairs(order.skills) do
        table.insert(skills, { value = skill.id, name = skill.name });
    end

    -- Open or close a skillchain with someone else of the party
    local chains = { { value = 'off', name = 'None' } };
    for _, partner in ipairs({ state.player, unpack(state.companions) }) do
        if (partner.id ~= companion.id) then
            table.insert(chains, { value = 'open ' .. partner.name, name = 'Open for ' .. partner.name });
            table.insert(chains, { value = 'close ' .. partner.name, name = 'Close for ' .. partner.name });
        end
    end
    return roles, skills, chains;
end

-- The lists with the orders of a companion, in the columns after the name
local function render_order_lists(state, companion, order, starts, widths, give, now)
    local name                      = companion.name;
    local roles, skills, chains     = get_choices(state, companion, order);
    right_text(colors.dim, ('%s %d'):format(companion.job, companion.level), widths[1] - 4);

    for number, list in ipairs({ { 'role', order.role, roles }, { 'ws', order.ws, skills }, { 'chain', order.chain, chains } }) do
        imgui.SameLine(starts[number + 1]);
        local clicked = render_list(('##%s%d'):format(list[1], order.id), widths[number + 1], list[2], list[3]);
        if (clicked ~= nil) then
            give(name, ('%s %s'):format(list[1], clicked));
        end
    end
end

-- Keeps the top right corner in its place, so that the button for the size stays under the mouse
local function place_orders_window(width)
    local corner = window.orders_corner;
    if (corner == nil) then
        center_next();
        return;
    end

    local display   = imgui.GetIO().DisplaySize;
    local right     = math.max(width + 2 * padding, math.min(corner[1], display.x));
    local top       = math.max(0, math.min(corner[2], display.y - 50));
    imgui.SetNextWindowPos({ right, top }, window.orders_placed > 0 and ImGuiCond_Always or ImGuiCond_Appearing, { 1, 0 });
end

-- Returns whether the corner is somewhere else now, and not only while it is dragged
local function follow_orders_window()
    if (window.orders_placed > 0) then
        window.orders_placed = window.orders_placed - 1;
        return false;
    end

    local x, y      = imgui.GetWindowPos();
    local right     = x + imgui.GetWindowSize();
    local corner    = window.orders_corner;
    if (imgui.IsMouseDown(0) or (corner ~= nil and corner[1] == right and corner[2] == y)) then
        return false;
    end

    window.orders_corner = { right, y };
    return true;
end

--[[
* What companions are told to do, a line for each. Orders last until they are changed. The small window only has the
* names and the buttons for two-hour abilities. Returns true if its place or size should be saved.
--]]
local function render_orders_window(state, send, now, items)
    if (not window.orders or #state.orders == 0) then
        return false;
    end

    local function give(name, what)
        window.waiting = now + 0.5;
        send(('!order %s %s'):format(name, what));
    end

    local by_id = {};
    for _, companion in ipairs(state.companions) do
        by_id[companion.id] = companion;
    end

    -- The columns begin at the same place in each line
    local is_small  = window.orders_small;
    local gap       = 4;
    local titles    = { 'Companion', 'Role', 'Weapon skill', 'Skillchain', '2-hour' };
    local widths    = { get_width(15), get_width(19), get_width(21), get_width(20), get_width(8) };
    if (is_small) then
        titles = { '2-hour', '' };
        widths = { get_width(10), get_width(8) };
    end

    local starts    = {};
    local width     = -gap;
    for column, each in ipairs(widths) do
        starts[column]  = padding + width + gap;
        width           = width + gap + each;
    end

    place_orders_window(width);
    local changed = false;
    if (imgui.Begin('Party Orders', { true }, flags)) then
        draw_panel();
        changed = follow_orders_window();

        for column, title in ipairs(titles) do
            if (column > 1) then
                imgui.SameLine(starts[column]);
            end
            imgui.TextColored(colors.title, title);
        end

        local side = imgui.GetTextLineHeight();
        imgui.SameLine(padding + width - side);
        imgui.PushStyleVar(ImGuiStyleVar_FramePadding, { 0, 0 });
        if (imgui.Button(is_small and '+##orders' or '-##orders', { side, side })) then
            window.orders_small     = not is_small;
            window.orders_placed    = 2;
            changed                 = true;
        end
        imgui.PopStyleVar(1);

        for _, order in ipairs(state.orders) do
            local companion = by_id[order.id];
            if (companion ~= nil) then
                imgui.AlignTextToFramePadding();
                imgui.TextColored(colors.text, companion.name);
                if (not is_small) then
                    render_order_lists(state, companion, order, starts, widths, give, now);
                end

                imgui.SameLine(starts[#starts]);
                if (order.two_hour ~= nil) then
                    local ready         = order.two_hour.ready;
                    order.two_hour.left = ready > 0 and ready - os.time() - state.offset or 0;
                end
                render_two_hour(companion.name, order, widths[#widths], give, now, items);
            end
        end

        if (not is_small) then
            imgui.Dummy({ width, 1 });
            local each = (width - gap) / 2;
            if (button('All use a weapon skill##all', { each, 0 }, now)) then
                give('all', 'ws now');
            end
            imgui.SameLine(0, gap);
            if (imgui.Button('Close##orders', { each, 0 })) then
                window.orders = false;
            end
        end
    end
    imgui.End();
    return changed;
end

-- What all ranks of a trait do together is behind the mouse
local function render_traits(traits, width)
    local used = 0;
    for index, trait in ipairs(traits) do
        local text = trait.name .. (index < #traits and ',' or '');
        local size = imgui.CalcTextSize(text);
        if (used > 0 and used + 6 + size <= width) then
            imgui.SameLine(0, 6);
            used = used + 6 + size;
        else
            used = size;
        end

        imgui.TextColored(colors.text, text);
        if (trait.text ~= '' and imgui.IsItemHovered()) then
            imgui.PushStyleColor(ImGuiCol_PopupBg, colors.solid);
            imgui.BeginTooltip();
            imgui.TextColored(colors.title, trait.name);
            for line in trait.text:gmatch('[^;]+') do
                imgui.TextColored(colors.augment, (line:gsub('^ ', '')));
            end
            imgui.EndTooltip();
            imgui.PopStyleColor(1);
        end
    end
end

--[[
* A row of the icons that the game has for effects. Name and effect are behind the mouse.
--]]
local function render_icons(entries, id, width, items)
    local cell      = math.max(24, get_width(4));
    local columns   = math.floor(width / cell);
    local left, top = imgui.GetCursorScreenPos();
    local list      = imgui.GetWindowDrawList();
    for number, entry in ipairs(entries) do
        local x     = left + (number - 1) % columns * cell;
        local y     = top + math.floor((number - 1) / columns) * cell;
        local color = rarity(entry.rarity).color;
        local _, is_hovered = render_cell(('##%s%d'):format(id, number), x, y, cell, items.get_status_icon(entry.icon or 0), entry.name:sub(1, 3), color, false);
        if ((entry.rarity or 1) > 1) then
            list:AddRect({ x, y }, { x + cell, y + cell }, imgui.GetColorU32(color), 0, 0, 1);
        end

        -- How many of it, in the corner and dark around the number
        if ((entry.copies or 1) > 1) then
            local text  = tostring(entry.copies);
            local w, h  = imgui.CalcTextSize(text);
            list:AddRectFilled({ x + cell - w - 4, y + cell - h - 1 }, { x + cell - 1, y + cell - 1 }, imgui.GetColorU32(colors.solid), 0);
            imgui.SetCursorScreenPos({ x + cell - w - 3, y + cell - h - 1 });
            imgui.TextColored(colors.title, text);
        end

        if (is_hovered) then
            imgui.PushStyleColor(ImGuiCol_PopupBg, colors.solid);
            imgui.BeginTooltip();
            imgui.TextColored(color, (entry.copies or 1) > 1 and ('%s x%d'):format(entry.name, entry.copies) or entry.name);
            if (entry.text ~= nil) then
                imgui.TextColored(colors.text, entry.text);
            end
            imgui.EndTooltip();
            imgui.PopStyleColor(1);
        end
    end

    -- All of them are one item for the layout
    imgui.SetCursorScreenPos({ left, top });
    imgui.Dummy({ width, math.ceil(#entries / columns) * cell });
end

local function render_effects(state, width, items)
    heading('Temporary Boons', width);
    local boons = {};
    for _, effect in ipairs(state.effects) do
        table.insert(boons, effect);
    end
    if (state.exp > 0) then
        table.insert(boons, { name = 'EXP', text = ('EXP +%d%%'):format(state.exp) }); -- No icon says it, so its letters are there
    end

    if (#boons > 0) then
        render_icons(boons, 'boon', width, items);
    else
        imgui.TextColored(colors.dim, 'None yet');
    end

    -- Bought in the launcher, for every run
    if (#state.bought > 0) then
        heading('Merit Boons', width);
        render_icons(state.bought, 'bought', width, items);
    end

    -- With their ranks, which the list of the game can't show
    if (#state.traits > 0) then
        heading('Traits', width);
        render_traits(state.traits, width);
    end
end

--[[
* Asks before something is left behind. Nothing else can be clicked while it is open.
--]]
local function render_confirmation(state, is_last, send, now)
    if (window.confirm == nil) then
        return;
    end

    local name = 'Are you sure?##confirm';
    if (not imgui.IsPopupOpen(name)) then
        imgui.OpenPopup(name);
    end

    center_next();
    if (imgui.BeginPopupModal(name, { true }, flags)) then
        draw_panel();

        local left = {};
        if (#state.chests > 0) then
            table.insert(left, #state.chests > 1 and ('%d rewards'):format(#state.chests) or ('%s reward'):format(state.chests[1].kind == 'Boon' and 'a boon' or 'an attachment'));
        end
        if (#state.gear_chests > 0) then
            table.insert(left, #state.gear_chests > 1 and ('%d gear chests'):format(#state.gear_chests) or 'a gear chest');
        end

        local title, text, yes = 'End Run', 'Do you want to end the run here? You keep everything it earned.', 'End Run';
        if (window.confirm == '!run next') then
            title   = is_last and 'Finish Run' or 'Next Zone';
            text    = 'Do you want to leave this zone?';
            yes     = title;
        end
        local warning = #left > 0 and ('You still have %s here. What you leave behind is lost.'):format(table.concat(left, ' and ')) or nil;

        local width = get_width();
        local half  = (width - 6) / 2;
        imgui.TextColored(colors.title, title);
        imgui.Dummy({ width, 2 });
        if (warning ~= nil) then
            wrapped_text(colors.warning, warning, width);
        end
        wrapped_text(colors.text, text, width);
        imgui.Dummy({ width, 4 });
        if (button(yes .. '##yes', { half, 0 }, now)) then
            use(window.confirm, send, now);
            imgui.CloseCurrentPopup();
        end
        imgui.SameLine(0, 6);
        if (button('Cancel##no', { half, 0 }, now)) then
            window.confirm = nil;
            imgui.CloseCurrentPopup();
        end
        imgui.EndPopup();
    end
end

--[[
* What the crystal offers, from anywhere in the zone.
--]]
local function render_leaving(state, width, send, now)
    if (state.state ~= protocol.state.CLEARED or state.busy) then
        window.confirm = nil;
        return;
    end

    local is_last   = state.room >= state.rooms;
    local chests    = #state.chests + #state.gear_chests;
    if (button(is_last and 'Finish Run' or 'Next Zone', { width, 0 }, now)) then
        if (chests > 0) then
            window.confirm = '!run next';
        else
            use('!run next', send, now);
        end
    end
    if (not is_last and button('End Run', { width, 0 }, now)) then
        window.confirm = '!run end';
    end
    render_confirmation(state, is_last, send, now);
end

-- The time left for the speed bonus, or how long the party took. Being slow costs nothing, so then nothing is shown.
local function render_clock(width, now)
    local clock = window.clock;
    if (clock == nil) then
        return;
    end

    local time      = clock.stopped or now - clock.started;
    local is_fast   = time <= clock.limit;
    if (clock.stopped == nil and not is_fast) then
        return;
    end

    local seconds   = clock.stopped or math.ceil(clock.limit - time);
    local label     = clock.stopped ~= nil and 'Time' or 'Speed bonus';
    local color     = clock.stopped ~= nil and is_fast and colors.good or colors.text;
    right_text(color, ('%s: %d:%02d'):format(label, math.floor(seconds / 60), seconds % 60), width);
end

local function render_run(state, width, items, send, now)
    render_progress(state, width);
    imgui.TextColored(colors.text, state.zone);
    right_text(colors.dim, state.kind, width);
    imgui.TextColored(colors.title, ('Gil: %d'):format(state.gil));
    render_clock(width, now);
    render_objectives(state, width, send, now);
    render_rewards(state, width, now);
    render_gear(state, width, items, send, now);
    render_effects(state, width, items);
    heading('Earned', width);
    imgui.TextColored(colors.text, ('Job Points: %d'):format(state.points));
    imgui.TextColored(colors.text, ('Merits: %d'):format(state.merits));
    imgui.Dummy({ width, 2 });
    render_leaving(state, width, send, now);
end

local function render_idle(state, width, send, now)
    wrapped_text(colors.text, 'Party: ' .. state.party, width);
    if (state.starting) then
        wrapped_text(colors.title, 'Your run starts in a moment.', width);
        return;
    end

    wrapped_text(colors.dim, 'A run sets the job each of them has now to level 1. The game asks before it starts.', width);
    if (button('Display run menu', { width, 0 }, now)) then
        use('!run start', send, now);
    end
end

--[[
* What the run earned. The player can't move until the button is pressed, so nothing else is shown.
--]]
local function render_results_window(state, items, send, now)
    local results   = state.results;
    local rows      = {
        { 'Zones completed', ('%d / %d'):format(results.cleared, results.zones) },
        { 'Enemies defeated', tostring(results.kills) },
        { 'Time', ('%d:%02d'):format(math.floor(results.seconds / 60), results.seconds % 60) },
        { 'Job Points for each job', tostring(results.points) },
        { 'Merits', tostring(results.merits) },
    };

    right_next(0);
    if (imgui.Begin('Results', { true }, flags)) then
        draw_panel();

        local width = get_width(44);
        imgui.TextColored(colors.title, 'Results');
        right_text(results.won and colors.good or colors.text, results.won and 'Run complete' or 'Run over', width);
        heading('This run', width);
        for _, row in ipairs(rows) do
            imgui.TextColored(colors.dim, row[1]);
            right_text(colors.text, row[2], width);
        end

        render_effects(state, width, items);
        imgui.Dummy({ width, 6 });
        if (button('Finish##results', { width, 0 }, now)) then
            use('!run finish', send, now);
            window.finished = results;
            window.asked    = now;
        end
    end
    imgui.End();
end

--[[
* One of the lists of the shop. A click chooses a piece, and the button below pays for it.
--]]
local function render_goods(shop, list, width, items, send, now)
    local pages = math.max(1, math.ceil(#list.goods / goods_per_page));
    local size  = imgui.GetTextLineHeight() + 12;
    window.page = math.min(window.page, pages);
    if (#list.goods == 0) then
        imgui.TextColored(colors.dim, 'There is nothing for this now.');
    end

    local first = (window.page - 1) * goods_per_page;
    for index = first + 1, math.min(first + goods_per_page, #list.goods) do
        local good      = list.goods[index];
        local x, y      = imgui.GetCursorScreenPos();
        if (imgui.InvisibleButton(('##good%d'):format(index), { width, size })) then
            window.good = index;
        end

        local after_x, after_y  = imgui.GetCursorScreenPos();
        local is_hovered        = imgui.IsItemHovered();
        local draw              = imgui.GetWindowDrawList();
        draw:AddRectFilled({ x, y }, { x + width, y + size }, imgui.GetColorU32(window.good == index and colors.chosen or (is_hovered and colors.hovered or colors.card)), 3);

        local icon = items.get_icon(good.item);
        if (icon ~= nil) then
            draw:AddImage(icon, { x + 2, y + 2 }, { x + size - 2, y + size - 2 });
        end

        imgui.SetCursorScreenPos({ x + size + 6, y + 6 });
        imgui.TextColored(colors.text, items.get_name(good.item, good.name));
        right_text((list.is_sale or good.price <= shop.gil) and colors.title or colors.warning, ('%d gil'):format(good.price), width - 8);
        if (list.is_sale) then
            -- The note says who wears it
            local is_worn = good.note ~= '';
            right_text(is_worn and colors.dim or colors.good, is_worn and 'Worn' or 'Not worn', width - 8 - get_width(10));
        end
        imgui.SetCursorScreenPos({ after_x, after_y });
        if (is_hovered) then
            render_item(items, good.item, good.name, slots[good.slot], good.text, good.note, good.level);
        end
    end
    imgui.Dummy({ width, 1 });

    if (pages > 1) then
        local half = (width - 6) / 2;
        local page = window.page;
        imgui.BeginDisabled(page <= 1);
        if (imgui.Button('Previous page', { half, 0 })) then
            window.page = page - 1;
            window.good = nil;
        end
        imgui.EndDisabled();
        imgui.SameLine(0, 6);
        imgui.BeginDisabled(page >= pages);
        if (imgui.Button('Next page', { half, 0 })) then
            window.page = page + 1;
            window.good = nil;
        end
        imgui.EndDisabled();
    end

    local good = list.goods[window.good];
    if (good == nil) then
        imgui.TextColored(colors.dim, #list.goods > 0 and 'Click a piece to choose it.' or '');
    elseif (not list.is_sale and good.price > shop.gil) then
        imgui.TextColored(colors.warning, ('You need %d more gil for %s.'):format(good.price - shop.gil, items.get_name(good.item, good.name)));
    elseif (button(('%s %s for %d gil##pay'):format(list.button, items.get_name(good.item, good.name), good.price), { width, 0 }, now)) then
        window.waiting = now + 1;
        send(('!run shop %d %d %d'):format(window.list, window.good, shop.number));
    end
end

-- Three buttons on a line, for the mini-bosses or for the masters
local function render_bosses(is_master, each, send, now)
    local count = 0;
    for _, boss in ipairs(window.bosses) do
        if ((boss.job ~= '') == is_master) then
            if (count % 3 ~= 0) then
                imgui.SameLine(0, 6);
            end
            count = count + 1;

            local label = is_master and ('%s (%s)'):format(boss.name, boss.job) or (boss.fight ~= '' and boss.fight or boss.name);
            imgui.PushStyleColor(ImGuiCol_Button, boss.name == window.bosses.chosen and colors.chosen or colors.button);
            if (button(('%s##boss%d'):format(label, boss.number), { each, 0 }, now)) then
                window.waiting = now + 1;
                send(('!run nextboss %d'):format(boss.number));
            end
            imgui.PopStyleColor(1);
            if (not is_master and boss.fight ~= '' and imgui.IsItemHovered()) then
                imgui.SetTooltip(boss.name);
            end
        end
    end
end

--[[
* For testing: which mini-boss comes next. Opens with "/rlxi nextboss".
--]]
local function render_bosses_window(send, now)
    if (window.bosses == nil) then
        return;
    end

    center_next();
    if (imgui.Begin('Next mini-boss', { true }, flags)) then
        draw_panel();

        local each      = get_width(29);
        local width     = each * 3 + 12;
        local is_random = window.bosses.chosen == '';
        imgui.TextColored(colors.title, 'Next mini-boss');
        local chosen = is_random and 'Random' or window.bosses.chosen;
        for _, boss in ipairs(window.bosses) do
            if (boss.name == window.bosses.chosen and boss.fight ~= '') then
                chosen = ('%s (%s)'):format(boss.fight, boss.name);
            end
        end
        right_text(colors.text, chosen, width);
        render_bosses(false, each, send, now);
        heading('Support job masters', width);
        render_bosses(true, each, send, now);
        imgui.Dummy({ width, 2 });
        wrapped_text(colors.dim, 'Counts once, for the next mini-boss zone you travel to.', width);

        imgui.BeginDisabled(is_random);
        if (button('Random##bosses', { width, 0 }, now)) then
            window.waiting = now + 1;
            send('!run nextboss 0');
        end
        imgui.EndDisabled();
        if (imgui.Button('Close##bosses', { width, 0 })) then
            window.bosses = nil;
        end
    end
    imgui.End();
end

-- For the log of the launcher, with the time when the player pressed the key
local function render_note_window()
    local note = notes.list[1];
    if (note == nil) then
        return;
    end

    center_next();
    if (imgui.Begin('Note', { true }, flags)) then
        draw_panel();

        local width = get_width(60);
        local half  = (width - 6) / 2;
        imgui.TextColored(colors.title, note.title);
        if (#notes.list > 1) then
            right_text(colors.dim, ('%d more after this'):format(#notes.list - 1), width);
        end

        if (not note.is_open) then
            note.is_open = true;
            imgui.SetKeyboardFocusHere();
        end
        imgui.PushItemWidth(width);
        local is_entered = imgui.InputText('##note', note.text, notes.size, ImGuiInputTextFlags_EnterReturnsTrue);
        imgui.PopItemWidth();

        if (imgui.Button('Save##note', { half, 0 }) or is_entered) then
            note.is_open = false; -- An empty note stays, and the keyboard goes back to it
            notes.save();
        end
        imgui.SameLine(0, 6);
        if (imgui.Button('Cancel##note', { half, 0 })) then
            notes.drop();
        end
        wrapped_text(colors.dim, 'Goes to the LOG page of the launcher. Press the key again for another time.', width);
    end
    imgui.End();
end

--[[
* What the gear seller or the gear smith offers. The menus of the game can't show the pieces.
--]]
local function render_shop_window(items, send, now)
    local shop = window.shop;
    if (shop == nil) then
        return;
    end

    center_next();
    if (imgui.Begin('Shop', { true }, flags)) then
        draw_panel();

        local width = get_width(46);
        local list  = shop.lists[window.list];
        imgui.TextColored(colors.title, shop.name);
        right_text(colors.title, ('Gil: %d'):format(shop.gil), width);

        local each = math.floor((width - 6 * (#shop.lists - 1)) / #shop.lists);
        for number, other in ipairs(shop.lists) do
            if (number > 1) then
                imgui.SameLine(0, 6);
            end
            imgui.PushStyleColor(ImGuiCol_Button, other == list and colors.chosen or colors.button);
            if (imgui.Button(('%s##list%d'):format(other.name, number), { each, 0 })) then
                window.list = number;
                window.page = 1;
                window.good = nil;
            end
            imgui.PopStyleColor(1);
        end

        imgui.Dummy({ width, 2 });
        if (list.info ~= '') then
            wrapped_text(colors.dim, list.info, width);
        end
        render_goods(shop, list, width, items, send, now);

        imgui.Dummy({ width, 2 });
        if (imgui.Button('Close##shop', { width, 0 })) then
            window.shop = nil;
            send('!run shop 0');
        end
    end
    imgui.End();
end

--[[
* The one line that a small window shows, its color, and what is at its right end.
--]]
local function summarize(state)
    if (state == nil) then
        return 'Roguelite', colors.dim;
    elseif (state.idle) then
        return state.starting and 'Starting a run' or 'No run', colors.dim;
    end

    if (#state.chests > 0) then
        return ('%s Reward'):format(state.chests[1].kind), colors.title;
    elseif (#state.gear_chests > 0) then
        return 'Gear chest', colors.title;
    elseif (state.state == protocol.state.CLEARED) then
        return 'Completed', colors.good;
    end

    -- The closest one
    local nearest = nil;
    for _, objective in ipairs(state.objectives) do
        if (not objective.done and objective.left > 0 and (nearest == nil or objective.distance < nearest.distance)) then
            nearest = objective;
        end
    end
    if (nearest == nil) then
        return state.zone, colors.text;
    end

    local point = nearest.point:gsub('(%a)%a*%-?', '%1'):upper();
    local text  = #state.objectives > 1 and nearest.text or ('%d left'):format(nearest.left);
    return text, colors.text, ('%d %s'):format(nearest.distance, point);
end

--[[
* Keeps the whole window on the screen, so that it can't be dragged away.
--]]
local function place(display)
    local x = math.max(0, math.min(window.position[1], display.x - window.size[1]));
    local y = math.max(0, math.min(window.position[2], display.y - window.size[2]));
    if (not window.placed or ((x ~= window.position[1] or y ~= window.position[2]) and not imgui.IsMouseDown(0))) then
        imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always);
        window.placed = true;
    end
    imgui.SetNextWindowSizeConstraints({ 0, 0 }, { display.x, display.y });
end

-- Letters stay readable on a small screen, unless the player wants them smaller
local function get_font_size(height)
    local size = math.floor(height / 64 * window.scale / 100);
    return math.max(window.scale < window.default_scale and 10 or 14, size);
end

-- When the server says what a shopkeeper offers. After a purchase it does so again.
function window.set_shop(shop)
    if (shop == nil or shop.name == nil) then
        window.shop = nil;
        return;
    end

    if (window.shop == nil or window.shop.name ~= shop.name) then
        window.list = 1;
        window.page = 1;
    end
    window.shop = shop;
    window.good = nil;
end

-- What the server says about the time, which can be up to 30 seconds old. So within a zone the clock never goes back.
function window.set_clock(clock, now)
    if (clock == nil) then
        window.clock = nil;
        return;
    end

    local started = now - clock.elapsed;
    if (window.clock ~= nil) then
        started = math.min(started, window.clock.started);
    end
    window.clock = { limit = clock.limit, started = started, stopped = clock.stopped and clock.elapsed or nil };
end

-- When the player touches the chest
function window.open_boons(index)
    window.boons[index] = true;
    window.small[index] = nil;
end

-- Used after the settings of another character were loaded
function window.restore(minimized, x, y)
    window.minimized    = minimized;
    window.position     = { x, y };
    window.placed       = false;
end

-- The same for the window with the orders of companions
function window.restore_orders(is_open, is_small, right, top)
    window.orders           = is_open;
    window.orders_small     = is_small;
    window.orders_corner    = right ~= nil and { right, top } or nil;
    window.orders_placed    = 2;
end

--[[
* Draws one frame.
*
* @param {table|nil} state - What the server sent last, from protocol.parse.
* @param {function} send - Sends a command to the server.
* @param {table} items - Has get_icon and get_text, for the id of an item.
* @param {number} now - The time in seconds.
* @return {boolean} True if the position or the size was changed, and should be saved.
--]]
function window.render(state, send, items, now)
    place(imgui.GetIO().DisplaySize);

    -- Bigger on a big screen
    imgui.PushFont(window.font, get_font_size(imgui.GetIO().DisplaySize.y));
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { padding, 8 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 4);
    imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, { 6, 4 });
    imgui.PushStyleColor(ImGuiCol_Button, colors.button);
    imgui.PushStyleColor(ImGuiCol_ButtonHovered, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_ButtonActive, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_Text, colors.text);
    imgui.PushStyleColor(ImGuiCol_FrameBg, colors.cell);
    imgui.PushStyleColor(ImGuiCol_PopupBg, colors.solid);
    imgui.PushStyleColor(ImGuiCol_Header, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_HeaderHovered, colors.button);

    render_note_window();

    local changed   = false;
    local was_open  = window.orders;
    if (state ~= nil and state.results ~= nil) then
        -- They come back if the server didn't get it
        if (state.results ~= window.finished or now > window.asked + 15) then
            render_results_window(state, items, send, now);
        end
        imgui.PopStyleColor(8);
        imgui.PopStyleVar(4);
        imgui.PopFont();
        return false;
    end

    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, window.minimized and { padding, 2 } or { padding, 8 });
    local is_drawn = imgui.Begin('Roguelite run', { true }, flags);
    imgui.PopStyleVar(1);
    if (is_drawn) then
        local x, y  = imgui.GetWindowPos();
        local w, h  = imgui.GetWindowSize();
        draw_panel();

        window.size = { w, h };
        if (not imgui.IsMouseDown(0) and (x ~= window.position[1] or y ~= window.position[2])) then
            window.position = { x, y };
            changed = true;
        end

        if (window.minimized) then
            -- One thin line, as wide as the big window
            local width                 = get_width();
            local side                  = imgui.GetTextLineHeight();
            local text, color, place    = summarize(state);
            local place_width           = place ~= nil and imgui.CalcTextSize(place) + 8 or 0;
            local free                  = width - side - 8 - place_width;
            if (imgui.CalcTextSize(text) > free) then
                while (#text > 1 and imgui.CalcTextSize(text .. '...') > free) do
                    text = text:sub(1, -2);
                end
                text = text .. '...';
            end
            imgui.TextColored(color, text);
            if (place ~= nil) then
                right_text(color, place, width - side - 8);
            end
            imgui.SameLine(padding + width - side);
            imgui.PushStyleVar(ImGuiStyleVar_FramePadding, { 0, 0 });
            if (imgui.Button('+##size', { side, side })) then
                window.minimized = false;
                changed = true;
            end
            imgui.PopStyleVar(1);
        else
            local width = get_width();
            local text  = 'Roguelite';
            if (state ~= nil) then
                text = state.idle and (state.starting and 'Starting a run' or 'No run') or ('Zone %d of %d'):format(state.room, state.rooms);
            end
            if (render_header(text, colors.title, width, false)) then
                window.minimized = true;
                changed = true;
            end

            if (state == nil) then
                imgui.TextColored(colors.dim, 'Waiting for the server...');
            elseif (state.idle) then
                render_idle(state, width, send, now);
            else
                render_run(state, width, items, send, now);
            end
        end
    end
    imgui.End();

    if (state ~= nil) then
        render_boon_windows(state, send, now);
        render_equipment_window(state, items, send, now);
        changed = render_orders_window(state, send, now, items) or changed;
        render_shop_window(items, send, now);
        render_bosses_window(send, now);
    end

    imgui.PopStyleColor(8);
    imgui.PopStyleVar(4);
    imgui.PopFont();
    return changed or window.orders ~= was_open;
end

return window;
