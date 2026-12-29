--[[
* Draws the run window. It has a button to make it small, and none to close it.
--]]

local bit       = require('bit');
local imgui     = require('imgui');
local protocol  = require('protocol');

local window = {
    minimized   = false,
    position    = { 20, 160 },
    size        = { 0, 0 },
    placed      = false,    -- The saved position was used
    chosen      = nil,      -- The option that was clicked, and waits for the second click
    confirm     = nil,      -- The command that waits for a second click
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
    top         = { 0.10, 0.16, 0.38, 0.93 },
    bottom      = { 0.03, 0.05, 0.16, 0.93 },
    card        = { 0.16, 0.24, 0.50, 0.55 },
    hovered     = { 0.24, 0.35, 0.68, 0.80 },
    chosen      = { 0.30, 0.44, 0.82, 0.95 },
    empty       = { 0.60, 0.70, 0.90, 0.25 },
};

-- xi.roguelite.rarity in scripts/globals/roguelite_chests.lua
local rarities = {
    { name = 'Common',    color = { 0.94, 0.96, 1.00, 1.00 } },
    { name = 'Rare',      color = { 0.45, 0.78, 1.00, 1.00 } },
    { name = 'Legendary', color = { 1.00, 0.72, 0.25, 1.00 } },
};

local padding = 10;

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
    window.chosen   = nil;
    window.confirm  = nil;
    window.waiting  = now + 2;
    send(command);
end

--[[
* The title, and the button that makes the window small or big again.
--]]
local function render_header(text, color, width)
    imgui.AlignTextToFramePadding();
    imgui.TextColored(color, text);
    local side = imgui.GetFrameHeight();
    imgui.SameLine(padding + width - side);
    if (imgui.Button(window.minimized and '+##size' or '-##size', { side, side })) then
        window.minimized = not window.minimized;
        return true;
    end
    return false;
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
* A box with an upgrade in it. The first click chooses it, and a button below takes it.
--]]
local function render_option(chest, number, option, width)
    local inner         = width - 16;
    local _, name       = imgui.CalcTextSize(option.name);
    local _, text       = imgui.CalcTextSize(option.text, false, inner);
    local height        = name + text + 14;
    local x, y          = imgui.GetCursorScreenPos();
    local is_chosen     = window.chosen ~= nil and window.chosen.chest == chest.index and window.chosen.option == number;

    if (imgui.InvisibleButton(('##option%d_%d'):format(chest.index, number), { width, height })) then
        window.chosen = not is_chosen and { chest = chest.index, option = number } or nil;
    end
    local color         = is_chosen and colors.chosen or (imgui.IsItemHovered() and colors.hovered or colors.card);
    local after_x, after_y = imgui.GetCursorScreenPos();

    local list = imgui.GetWindowDrawList();
    list:AddRectFilled({ x, y }, { x + width, y + height }, imgui.GetColorU32(color), 4);
    list:AddRectFilled({ x, y }, { x + 3, y + height }, imgui.GetColorU32(rarity(option.rarity).color), 2);

    imgui.SetCursorScreenPos({ x + 10, y + 5 });
    imgui.TextColored(rarity(option.rarity).color, option.name);
    local label = option.owned > 0 and ('have %d'):format(option.owned) or (option.rarity > 1 and rarity(option.rarity).name or '');
    if (label ~= '') then
        right_text(colors.dim, label, width - 8);
    end
    imgui.SetCursorScreenPos({ x + 10, y + 9 + name });
    wrapped_text(colors.text, option.text, 10 + inner);
    imgui.SetCursorScreenPos({ after_x, after_y });
end

local function render_chests(state, width, send, now)
    if (#state.chests == 0) then
        window.chosen = nil;
    end

    for _, chest in ipairs(state.chests) do
        heading('Upgrade chest: choose one', width);
        for number, option in ipairs(chest.options) do
            render_option(chest, number, option, width);
        end

        local chosen = window.chosen;
        if (chosen ~= nil and chosen.chest == chest.index and chest.options[chosen.option] ~= nil) then
            local label = ('Take %s##take%d'):format(chest.options[chosen.option].name, chest.index);
            if (button(label, { width, 0 }, now)) then
                use(('!run pick %d %d'):format(chosen.chest, chosen.option), send, now);
            end
        end
    end
end

local function render_gear(state, width, send, now)
    for _, chest in ipairs(state.gear_chests) do
        heading('Gear chest', width);
        imgui.TextColored(colors.text, ('%d pieces of armor for the party'):format(chest.pieces));
        if (button(('Open it##gear%d'):format(chest.index), { width, 0 }, now)) then
            use(('!run open %d'):format(chest.index), send, now);
        end
    end

    if (#state.armor == 0) then
        return;
    end

    -- The augments are only shown under the mouse, because a run finds a lot of armor
    heading('Found armor', width);
    local spare = 0;
    for _, piece in ipairs(state.armor) do
        if (piece.wearers == '') then
            spare = spare + 1;
        else
            imgui.TextColored(colors.text, piece.name);
            if (imgui.IsItemHovered()) then
                imgui.SetTooltip(piece.text);
            end

            local name_size = imgui.CalcTextSize(piece.name);
            local text_size = imgui.CalcTextSize(piece.wearers);
            if (name_size + text_size + 12 <= width) then
                right_text(colors.dim, piece.wearers, width);
            else
                wrapped_text(colors.dim, '  ' .. piece.wearers, width);
            end
        end
    end
    if (spare > 0) then
        imgui.TextColored(colors.dim, ('%d not worn'):format(spare));
    end
    if (button('Change armor', { width, 0 }, now)) then
        use('!run gear', send, now);
    end
end

local function render_effects(state, width)
    heading('Run effects', width);
    if (#state.effects == 0 and #state.bought == 0 and state.exp == 0) then
        imgui.TextColored(colors.dim, 'None yet');
        return;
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
    if (#state.bought > 0) then
        wrapped_text(colors.dim, 'Purchased: ' .. table.concat(state.bought, ', '), width);
    end
end

--[[
* What the crystal offers. Leaving something behind takes a second click.
--]]
local function render_leaving(state, width, send, now)
    if (state.state ~= protocol.state.CLEARED or state.busy) then
        window.confirm = nil;
        return;
    end
    local chests = #state.chests + #state.gear_chests;
    if (window.confirm == '!run next' and chests == 0) then
        window.confirm = nil;
    end

    if (window.confirm ~= nil) then
        local text = 'End the run and keep what it earned?';
        if (window.confirm == '!run next') then
            text = 'There is still a chest here. Leave it?';
        end
        wrapped_text(colors.warning, text, width);
        local half = (width - 6) / 2;
        if (button('Yes##confirm', { half, 0 }, now)) then
            use(window.confirm, send, now);
        end
        imgui.SameLine(0, 6);
        if (button('No##confirm', { half, 0 }, now)) then
            window.confirm = nil;
        end
        return;
    end

    local is_last = state.room >= state.rooms;
    if (button(is_last and 'Finish the run' or 'Next room', { width, 0 }, now)) then
        if (chests > 0) then
            window.confirm = '!run next';
        else
            use('!run next', send, now);
        end
    end
    if (not is_last and button('Bank everything and end the run', { width, 0 }, now)) then
        window.confirm = '!run end';
    end
end

local function render_run(state, width, send, now)
    render_progress(state, width);
    imgui.TextColored(colors.text, state.zone);
    right_text(colors.dim, state.kind, width);
    render_objectives(state, width);
    render_chests(state, width, send, now);
    render_gear(state, width, send, now);
    render_effects(state, width);
    heading('Earned', width);
    imgui.TextColored(colors.text, ('%d job points for each job'):format(state.points));
    right_text(colors.text, ('%d merits'):format(state.merits), width);
    imgui.Dummy({ width, 2 });
    render_leaving(state, width, send, now);
end

local function render_idle(state, width, send, now)
    wrapped_text(colors.text, 'Party: ' .. state.party, width);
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
        return 'No run', colors.dim;
    elseif (#state.chests + #state.gear_chests > 0) then
        return ('Room %d/%d: unopened chest'):format(state.room, state.rooms), colors.title;
    elseif (state.state == protocol.state.CLEARED) then
        return ('Room %d/%d: cleared'):format(state.room, state.rooms), colors.good;
    end

    local main = state.objectives[1];
    if (main == nil or main.left == 0) then
        return ('Room %d/%d'):format(state.room, state.rooms), colors.text;
    end
    return ('Room %d/%d: %d left, %d yalms %s'):format(state.room, state.rooms, main.left, main.distance, main.point), colors.text;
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
* @param {number} now - The time in seconds.
* @return {boolean} True if the position or the size was changed, and should be saved.
--]]
function window.render(state, send, now)
    place(imgui.GetIO().DisplaySize);

    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings,
        ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoBackground);

    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { padding, 8 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 4);
    imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, { 6, 4 });
    imgui.PushStyleColor(ImGuiCol_Button, colors.card);
    imgui.PushStyleColor(ImGuiCol_ButtonHovered, colors.hovered);
    imgui.PushStyleColor(ImGuiCol_ButtonActive, colors.chosen);
    imgui.PushStyleColor(ImGuiCol_Text, colors.text);

    local changed = false;
    if (imgui.Begin('Roguelite run', { true }, flags)) then
        local x, y  = imgui.GetWindowPos();
        local w, h  = imgui.GetWindowSize();
        local list  = imgui.GetWindowDrawList();
        local top, bottom = imgui.GetColorU32(colors.top), imgui.GetColorU32(colors.bottom);
        list:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, top, top, bottom, bottom);
        list:AddRect({ x, y }, { x + w, y + h }, imgui.GetColorU32(colors.border), 0, 0, 1);

        window.size = { w, h };
        if (not imgui.IsMouseDown(0) and (x ~= window.position[1] or y ~= window.position[2])) then
            window.position = { x, y };
            changed = true;
        end

        -- In letters, so that it fits every font size
        local width = math.floor(imgui.GetTextLineHeight() * 22);
        if (window.minimized) then
            local text, color = summarize(state);
            changed = render_header(text, color, width) or changed;
        elseif (state == nil) then
            changed = render_header('Roguelite', colors.title, width) or changed;
            imgui.TextColored(colors.dim, 'Waiting for the server...');
        elseif (state.idle) then
            changed = render_header('No run', colors.title, width) or changed;
            render_idle(state, width, send, now);
        else
            changed = render_header(('Room %d of %d'):format(state.room, state.rooms), colors.title, width) or changed;
            render_run(state, width, send, now);
        end
    end
    imgui.End();

    imgui.PopStyleColor(4);
    imgui.PopStyleVar(4);
    return changed;
end

return window;
