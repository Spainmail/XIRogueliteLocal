--[[
* Draws the run window. It has a button to make it small, and none to close it.
--]]

local bit       = require('bit');
local imgui     = require('imgui');
local protocol  = require('protocol');

local window = {
    font        = nil,
    minimized   = false,
    position    = { 20, 160 },
    size        = { 0, 0 },
    placed      = false,    -- The saved position was used
    chosen      = {},       -- The option that was clicked in each chest, and waits for the second click
    confirm     = nil,      -- The command that waits for an answer in the confirmation
    boons       = {},       -- Which chests have their window open, by index
    small       = {},       -- Which of these windows are only a title
    equipment   = false,    -- The window for the armor of companions is open
    companion   = nil,      -- Whose armor it shows, by id
    slot        = 5,        -- The slot that was clicked in it. The body at first.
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

-- xi.slot, only the armor that a run finds
local slots = { [4] = 'Head', [5] = 'Body', [6] = 'Hands', [7] = 'Legs', [8] = 'Feet' };

-- All of xi.slot, in the order of the equipment menu of the game
local grid = {
    { 0, 'Main' }, { 1, 'Sub' },    { 2, 'Range' },  { 3, 'Ammo' },
    { 4, 'Head' }, { 9, 'Neck' },   { 11, 'Ear' },   { 12, 'Ear' },
    { 5, 'Body' }, { 6, 'Hands' },  { 13, 'Ring' },  { 14, 'Ring' },
    { 15, 'Back' }, { 10, 'Waist' }, { 7, 'Legs' },  { 8, 'Feet' },
};

local padding       = 10;
local most_pieces   = 6; -- In the list of found armor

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

local function center_next(offset)
    local display = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ display.x / 2 + (offset or 0), display.y / 2 }, ImGuiCond_Appearing, { 0.5, 0.5 });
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

local function render_objectives(state, width)
    heading('Objectives', width);
    if (state.state == protocol.state.TRAVEL) then
        imgui.TextColored(colors.dim, 'On the way...');
        return;
    end

    for _, objective in ipairs(state.objectives) do
        local is_side = objective.points > 0;
        imgui.TextColored(objective.done and colors.dim or colors.text, (is_side and 'Side: ' or '') .. objective.text);
        if (objective.done) then
            right_text(colors.good, 'Done', width);
        elseif (objective.left > 0) then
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

    heading(#state.chests > 1 and ('Boon Rewards: %d'):format(#state.chests) or 'Boon Reward', width);
    for _, chest in ipairs(state.chests) do
        imgui.PushStyleColor(ImGuiCol_Button, window.boons[chest.index] and colors.chosen or colors.button);
        if (button(('Choose a boon##boon%d'):format(chest.index), { width, 0 }, now)) then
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
    local boons, chosen, small = {}, {}, {};
    for _, chest in ipairs(state.chests) do
        boons[chest.index]  = window.boons[chest.index];
        chosen[chest.index] = window.chosen[chest.index];
        small[chest.index]  = window.small[chest.index];
    end
    window.boons    = boons;
    window.chosen   = chosen;
    window.small    = small;

    -- Side by side, and closer together when the screen is too small for that
    local width = get_width();
    local count = #state.chests;
    local step  = width + 2 * padding + 8;
    if (count > 1) then
        step = math.min(step, (imgui.GetIO().DisplaySize.x - step) / (count - 1));
    end

    for number, chest in ipairs(state.chests) do
        if (window.boons[chest.index]) then
            center_next((number - (count + 1) / 2) * step);
            if (imgui.Begin(('Boon Reward##%d'):format(chest.index), { true }, flags)) then
                draw_panel();
                local is_small = window.small[chest.index];
                if (render_header(is_small and 'Boon Reward' or 'Boon Reward: Choose one', colors.title, width, is_small)) then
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
* A box with an outline: a name, and a label on the right. Returns 'clicked', 'hovered' or nil.
--]]
local function render_box(id, name, label, width)
    local _, line           = imgui.CalcTextSize(name);
    local x, y              = imgui.GetCursorScreenPos();
    local result            = imgui.InvisibleButton(id, { width, line + 8 }) and 'clicked' or (imgui.IsItemHovered() and 'hovered' or nil);
    local after_x, after_y  = imgui.GetCursorScreenPos();

    local list = imgui.GetWindowDrawList();
    if (result ~= nil) then
        list:AddRectFilled({ x, y }, { x + width, y + line + 8 }, imgui.GetColorU32(colors.hovered), 4);
    end
    list:AddRect({ x, y }, { x + width, y + line + 8 }, imgui.GetColorU32(colors.outline), 4, 0, 1);

    imgui.SetCursorScreenPos({ x + 8, y + 4 });
    imgui.TextColored(colors.text, name);
    right_text(colors.dim, label, width - 8);
    imgui.SetCursorScreenPos({ after_x, after_y });
    return result;
end

local function render_gear(state, width, send, now)
    for _, chest in ipairs(state.gear_chests) do
        heading('Gear chest', width);
        imgui.TextColored(colors.text, ('%d pieces of armor for the party'):format(chest.pieces));
        if (button(('Open it##gear%d'):format(chest.index), { width, 0 }, now)) then
            use(('!run open %d'):format(chest.index), send, now);
        end
    end

    heading('Found armor', width);
    if (#state.armor == 0) then
        imgui.TextColored(colors.dim, 'None yet');
    end

    -- The newest first. A run finds a lot of armor, so the rest is only in the equipment window.
    for index = #state.armor, math.max(1, #state.armor - most_pieces + 1), -1 do
        local piece = state.armor[index];
        if (render_box(('##piece%d'):format(index), piece.name, slots[piece.slot], width) == 'hovered') then
            imgui.SetTooltip(piece.text);
        end
    end
    if (#state.armor > most_pieces) then
        imgui.TextColored(colors.dim, ('%d older'):format(#state.armor - most_pieces));
    end

    if (#state.companions > 0 and button('Party Equipment', { width, 0 }, now)) then
        window.equipment = not window.equipment;
    end
end

--[[
* The equipment of a companion, in the places of the equipment menu of the game. Returns what is under the mouse.
--]]
local function render_grid(state, companion, cell, get_icon)
    local list      = imgui.GetWindowDrawList();
    local left, top = imgui.GetCursorScreenPos();
    local hovered   = nil;

    for number, place in ipairs(grid) do
        local slot, label   = place[1], place[2];
        local worn          = companion.worn[slot];
        local x             = left + (number - 1) % 4 * cell;
        local y             = top + math.floor((number - 1) / 4) * cell;

        imgui.SetCursorScreenPos({ x, y });
        if (imgui.InvisibleButton(('##slot%d'):format(slot), { cell, cell }) and slots[slot] ~= nil) then
            window.slot = slot;
        end
        if (imgui.IsItemHovered()) then
            local piece = worn ~= nil and state.armor[worn.found] or nil;
            hovered = {
                name = piece ~= nil and piece.name or (worn ~= nil and worn.name or 'Nothing'),
                label = label,
                text = piece ~= nil and piece.text or (slots[slot] == nil and 'Can\'t be changed during a run.' or ''),
            };
        end

        local is_open = window.slot == slot;
        list:AddRectFilled({ x + 1, y + 1 }, { x + cell - 1, y + cell - 1 }, imgui.GetColorU32(is_open and colors.hovered or colors.cell), 0);
        list:AddRect({ x, y }, { x + cell, y + cell }, imgui.GetColorU32(is_open and colors.title or colors.outline), 0, 0, 1);

        local icon = worn ~= nil and get_icon(worn.item) or nil;
        if (icon ~= nil) then
            list:AddImage(icon, { x + 2, y + 2 }, { x + cell - 2, y + cell - 2 });
        else
            local text_width, text_height = imgui.CalcTextSize(label);
            imgui.SetCursorScreenPos({ x + (cell - text_width) / 2, y + (cell - text_height) / 2 });
            imgui.TextColored(worn ~= nil and colors.text or colors.dim, label);
        end
    end

    -- The whole grid is one item for the layout
    imgui.SetCursorScreenPos({ left, top });
    imgui.Dummy({ cell * 4, cell * 4 });
    return hovered;
end

--[[
* The found armor for the slot that was clicked. One click puts it on, because it can be changed back.
--]]
local function render_choices(state, companion, width, get_icon, send, now)
    local worn      = companion.worn[window.slot];
    local list      = imgui.GetWindowDrawList();
    local size      = imgui.GetTextLineHeight() + 8;
    local hovered   = nil;
    local any       = false;

    imgui.TextColored(colors.title, slots[window.slot]);
    imgui.BeginDisabled(not companion.can_change or now < window.waiting);
    for index = #state.armor, 1, -1 do
        local piece = state.armor[index];
        if (piece.slot == window.slot and companion.fits[index]) then
            any = true;
            local is_worn   = worn ~= nil and worn.found == index;
            local x, y      = imgui.GetCursorScreenPos();
            if (imgui.InvisibleButton(('##choice%d'):format(index), { width, size }) and not is_worn) then
                window.waiting = now + 1;
                send(('!run wear %d %d'):format(companion.id, index));
            end

            local after_x, after_y = imgui.GetCursorScreenPos();
            if (imgui.IsItemHovered()) then
                hovered = { name = piece.name, label = is_worn and 'Worn' or slots[piece.slot], text = piece.text };
                list:AddRectFilled({ x, y }, { x + width, y + size }, imgui.GetColorU32(colors.hovered), 0);
            end

            local icon = get_icon(piece.item);
            if (icon ~= nil) then
                list:AddImage(icon, { x + 1, y + 1 }, { x + size - 1, y + size - 1 });
            end
            imgui.SetCursorScreenPos({ x + size + 4, y + 4 });
            imgui.TextColored(is_worn and colors.good or colors.text, piece.name);
            imgui.SetCursorScreenPos({ after_x, after_y });
        end
    end
    imgui.EndDisabled();
    imgui.Dummy({ width, 1 }); -- ImGui wants an item after a cursor that was moved

    if (not any) then
        imgui.TextColored(colors.dim, 'Nothing that fits yet');
    end
    return hovered;
end

--[[
* What the companions wear. The player's own armor is not here, because the game has a menu for it.
--]]
local function render_equipment_window(state, get_icon, send, now)
    if (not window.equipment or #state.companions == 0) then
        window.equipment = false;
        return;
    end

    local companion = state.companions[1];
    for _, other in ipairs(state.companions) do
        if (other.id == window.companion) then
            companion = other;
        end
    end

    center_next();
    if (imgui.Begin('Party Equipment', { true }, flags)) then
        draw_panel();

        local line      = imgui.GetTextLineHeight();
        local cell      = math.max(36, get_width(6)); -- The icons have 32 pixels
        local side      = get_width(25);
        local width     = cell * 4 + 10 + side;

        -- Three names on a line
        local each = math.floor((width - 12) / 3);
        for number, other in ipairs(state.companions) do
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

        local hovered = render_grid(state, companion, cell, get_icon);
        imgui.SameLine(0, 10);
        imgui.BeginGroup();
        hovered = render_choices(state, companion, side, get_icon, send, now) or hovered;
        imgui.EndGroup();

        -- The help text of the game's menu. It keeps its height, so that the window doesn't jump.
        imgui.Dummy({ width, 2 });
        local x, y = imgui.GetCursorScreenPos();
        imgui.GetWindowDrawList():AddLine({ x, y }, { x + width, y }, imgui.GetColorU32(colors.line), 1);
        imgui.Dummy({ width, 2 });
        x, y = imgui.GetCursorScreenPos();
        imgui.Dummy({ width, line * 3 + 8 });
        local after_x, after_y = imgui.GetCursorScreenPos();
        imgui.SetCursorScreenPos({ x, y });
        if (hovered ~= nil) then
            imgui.TextColored(colors.text, hovered.name);
            right_text(colors.dim, hovered.label, width);
            wrapped_text(colors.dim, hovered.text, width);
        elseif (not companion.can_change) then
            wrapped_text(colors.warning, ('%s can\'t change armor during a fight.'):format(companion.name), width);
        else
            wrapped_text(colors.dim, 'Click a slot for armor, then a piece on the right to put it on.', width);
        end
        imgui.SetCursorScreenPos({ after_x, after_y });

        if (imgui.Button('Close', { width, 0 })) then
            window.equipment = false;
        end
    end
    imgui.End();
end

local function render_effects(state, width)
    heading('Boons', width);
    if (#state.effects == 0 and state.exp == 0) then
        imgui.TextColored(colors.dim, 'None yet');
    end

    for _, effect in ipairs(state.effects) do
        local name = effect.copies > 1 and ('%s x%d'):format(effect.name, effect.copies) or effect.name;
        imgui.TextColored(rarity(effect.rarity).color, name);

        -- Beside the name if there is space
        local name_size = imgui.CalcTextSize(name);
        local text_size = imgui.CalcTextSize(effect.text);
        if (name_size + text_size + 12 <= width) then
            right_text(colors.text, effect.text, width);
        else
            wrapped_text(colors.text, '  ' .. effect.text, width);
        end
    end

    if (state.exp > 0) then
        imgui.TextColored(colors.dim, 'EXP');
        right_text(colors.text, ('+%d%%'):format(state.exp), width);
    end

    -- Bought in the launcher, for every run
    if (#state.bought > 0) then
        heading('Permanent boons', width);
        wrapped_text(colors.text, table.concat(state.bought, ', '), width);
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
            table.insert(left, #state.chests > 1 and ('%d boon rewards'):format(#state.chests) or 'a boon reward');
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

local function render_run(state, width, send, now)
    render_progress(state, width);
    imgui.TextColored(colors.text, state.zone);
    right_text(colors.dim, state.kind, width);
    render_objectives(state, width);
    render_rewards(state, width, now);
    render_gear(state, width, send, now);
    render_effects(state, width);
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
    if (button('Start a run', { width, 0 }, now)) then
        use('!run start', send, now);
    end
end

--[[
* The one line that a small window shows.
--]]
local function summarize(state)
    if (state == nil) then
        return 'Roguelite', colors.dim;
    elseif (state.idle) then
        return state.starting and 'Starting a run' or 'No run', colors.dim;
    elseif (#state.chests > 0) then
        return ('Zone %d/%d: Boon Reward'):format(state.room, state.rooms), colors.title;
    elseif (#state.gear_chests > 0) then
        return ('Zone %d/%d: Gear chest'):format(state.room, state.rooms), colors.title;
    elseif (state.state == protocol.state.CLEARED) then
        return ('Zone %d/%d: Completed'):format(state.room, state.rooms), colors.good;
    end

    local main = state.objectives[1];
    if (main == nil or main.left == 0) then
        return ('Zone %d/%d'):format(state.room, state.rooms), colors.text;
    end
    return ('Zone %d/%d: %d left, %d yalms %s'):format(state.room, state.rooms, main.left, main.distance, main.point), colors.text;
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

-- Used after the settings of another character were loaded
function window.restore(minimized, x, y)
    window.minimized    = minimized;
    window.position     = { x, y };
    window.placed       = false;
end

--[[
* Draws one frame.
*
* @param {table|nil} state - What the server sent last, from protocol.parse.
* @param {function} send - Sends a command to the server.
* @param {function} get_icon - Returns the texture for the id of an item, or nil.
* @param {number} now - The time in seconds.
* @return {boolean} True if the position or the size was changed, and should be saved.
--]]
function window.render(state, send, get_icon, now)
    place(imgui.GetIO().DisplaySize);

    -- Bigger on a big screen
    imgui.PushFont(window.font, math.max(15, math.floor(imgui.GetIO().DisplaySize.y / 64)));
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { padding, 8 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 4);
    imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, { 6, 4 });
    imgui.PushStyleColor(ImGuiCol_Button, colors.button);
    imgui.PushStyleColor(ImGuiCol_ButtonHovered, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_ButtonActive, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_Text, colors.text);

    local changed = false;
    if (imgui.Begin('Roguelite run', { true }, flags)) then
        local x, y  = imgui.GetWindowPos();
        local w, h  = imgui.GetWindowSize();
        draw_panel();

        window.size = { w, h };
        if (not imgui.IsMouseDown(0) and (x ~= window.position[1] or y ~= window.position[2])) then
            window.position = { x, y };
            changed = true;
        end

        local width         = get_width();
        local text, color   = 'Roguelite', colors.title;
        if (window.minimized) then
            text, color = summarize(state);
        elseif (state ~= nil) then
            text = state.starting and 'Starting a run' or state.idle and 'No run' or ('Zone %d of %d'):format(state.room, state.rooms);
        end

        local is_small = window.minimized;
        if (render_header(text, color, width, is_small)) then
            window.minimized = not is_small;
            changed = true;
        end
        if (is_small) then
            -- Only the title
        elseif (state == nil) then
            imgui.TextColored(colors.dim, 'Waiting for the server...');
        elseif (state.idle) then
            render_idle(state, width, send, now);
        else
            render_run(state, width, send, now);
        end
    end
    imgui.End();

    if (state ~= nil) then
        render_boon_windows(state, send, now);
        render_equipment_window(state, get_icon, send, now);
    end

    imgui.PopStyleColor(4);
    imgui.PopStyleVar(4);
    imgui.PopFont();
    return changed;
end

return window;
