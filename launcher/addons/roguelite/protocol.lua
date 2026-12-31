--[[
* What the run window and the server tell each other. The other side is scripts/globals/roguelite_ui.lua, and the
* tests of the server load this file too. It uses nothing from Ashita.
--]]

local protocol = {
    packet_id   = 0x1F0, -- From the server. The game itself has no such packet.
    chat_id     = 0x0B5, -- To the server: a line of chat, for the commands
    equip_id    = 0x050, -- To the server: puts on or takes off one piece
    version     = 1,
    header_size = 8,
};

-- xi.roguelite.state in scripts/globals/roguelite.lua
protocol.state = { TRAVEL = 1, FIGHT = 2, CLEARED = 3, RESULTS = 4 };

--[[
* Returns the bytes of a packet that says a command such as "!run next", as if the player had typed it.
* This doesn't depend on the chat mode, and the line is not shown in the log.
--]]
function protocol.pack_command(command)
    local size  = math.ceil((6 + #command + 1) / 4) * 4;
    local bytes = { protocol.chat_id, size / 2, 0, 0, 0, 0 };
    for x = 1, #command do
        bytes[#bytes + 1] = command:byte(x);
    end
    while (#bytes < size) do
        bytes[#bytes + 1] = 0;
    end
    return bytes;
end

--[[
* Returns the bytes of the packet that the equipment menu of the game sends. index is the place in the bag, or 0 to take
* off what is in the slot. The answer of the server changes the menu of the game too.
--]]
function protocol.pack_equip(index, slot)
    return { protocol.equip_id, 4, 0, 0, index, slot, 0, 0 };
end

--[[
* Returns a function that takes the data of each packet, and returns the whole text once all of its pieces are there.
--]]
function protocol.new_reader()
    local serial, pieces, count = nil, {}, 0;
    return function (data)
        -- The second byte has the size in fours, above the last bit of the id
        data = data:sub(1, math.floor((data:byte(2) or 0) / 2) * 4);
        if (#data <= protocol.header_size or data:byte(5) ~= protocol.version) then
            return nil;
        end

        local this, piece, total = data:byte(6), data:byte(7), data:byte(8);
        if (this ~= serial) then
            serial, pieces, count = this, {}, 0;
        end
        if (pieces[piece] == nil) then
            count = count + 1;
        end
        pieces[piece] = data:sub(protocol.header_size + 1):gsub('%z+$', '');

        if (count < total) then
            return nil;
        end
        serial = nil;
        return table.concat(pieces);
    end
end

local function split(line)
    local fields = {};
    for field in (line .. '\t'):gmatch('([^\t]*)\t') do
        fields[#fields + 1] = tonumber(field) or field;
    end
    return fields;
end

--[[
* Turns the text into a table for the window. Lines that a newer server may add are left out.
--]]
function protocol.parse(text)
    local state = { objectives = {}, chests = {}, gear_chests = {}, armor = {}, companions = {}, effects = {}, bought = {}, traits = {}, upgrades = {} };
    local member; -- Of the party, for the lines after theirs

    local add = {
        quit = function (f)
            state.quit = true;
        end,
        banner = function (f)
            state.banner = tostring(f[2]);
        end,
        -- Where the enemy is that the player wants to find, or nothing
        mark = function (f)
            state.mark = { f[2], f[3], f[4] };
        end,
        -- What a shopkeeper offers, a message of its own. Without a name, the shop closes.
        shop = function (f)
            state.shop = { name = f[2], gil = f[3], number = f[4], lists = {} };
        end,
        list = function (f)
            table.insert(state.shop.lists, { name = f[2], button = f[3], is_sale = f[4] == 1, info = f[5], goods = {} });
        end,
        good = function (f)
            local goods = state.shop.lists[#state.shop.lists].goods;
            table.insert(goods, { item = f[2], name = f[3], slot = f[4], price = f[5], text = tostring(f[6]), note = tostring(f[7]), level = f[8] });
        end,
        -- For testing, a message of its own: the mini-bosses, and the name of the one that comes next
        bosses = function (f)
            state.bosses = { chosen = tostring(f[2]) };
        end,
        boss = function (f)
            table.insert(state.bosses, { number = f[2], name = tostring(f[3]), job = tostring(f[4]) });
        end,
        show = function (f)
            state.show = f[2];
        end,
        results = function (f)
            state.results = { won = f[2] == 1, cleared = f[3], zones = f[4], points = f[5], merits = f[6], kills = f[7], seconds = f[8] };
        end,
        idle = function (f)
            state.idle, state.party, state.starting = true, tostring(f[2]), f[3] == 1;
        end,
        run = function (f)
            state.room, state.rooms, state.state, state.zone, state.kind = f[2], f[3], f[4], f[5], f[6];
            state.busy = f[7] == 1;
        end,
        objective = function (f)
            table.insert(state.objectives, { text = f[2], done = f[3] == 1, points = f[4], id = f[5], tracked = f[6] == 1, failed = f[7] == 1, left = 0, distance = 0, point = '' });
        end,
        -- A message of its own, for how far away the objectives are. The first line has no fields.
        near = function (f)
            state.near = state.near or {};
            if (f[2] ~= nil) then
                state.near[f[2]] = { distance = f[3], point = f[4] };
            end
        end,
        -- And one for what changes with every fight, so that the big message doesn't come again: the gil, what
        -- was earned, how many enemies of an objective are left, and who can change their equipment now
        live = function (f)
            state.live = { gil = f[2], points = f[3], merits = f[4], exp = f[5], left = {}, free = {} };
        end,
        left = function (f)
            state.live.left[f[2]] = f[3];
        end,
        free = function (f)
            state.live.free[f[2]] = true;
        end,
        -- Another one, for enemies whose name is too long for the packets of the game
        name = function (f)
            state.names = state.names or {};
            state.names[f[2]] = { short = tostring(f[3]), long = tostring(f[4]) };
        end,
        chest = function (f)
            table.insert(state.chests, { index = f[2], options = {} });
        end,
        option = function (f)
            table.insert(state.chests[#state.chests].options, { name = f[2], text = f[3], rarity = f[4], owned = f[5] });
        end,
        gearchest = function (f)
            table.insert(state.gear_chests, { index = f[2], pieces = f[3] });
        end,
        armor = function (f)
            table.insert(state.armor, { name = f[2], text = f[3], slot = f[4], item = f[5], is_new = f[6] == 1, note = tostring(f[7] or ''), level = f[8] });
        end,
        companion = function (f)
            local fits = {};
            for index in tostring(f[4]):gmatch('%d+') do
                fits[tonumber(index)] = true;
            end
            member = { id = f[2], name = f[3], can_change = false, fits = fits, job = f[5], level = f[6], worn = {} };
            table.insert(state.companions, member);
        end,
        player = function (f)
            member = { id = f[2], name = f[3], is_player = true, can_change = false, fits = {}, job = f[5], level = f[6], can_dual_wield = f[7] == 1, worn = {}, bag = {} };
            state.player = member;
        end,
        bag = function (f)
            -- What the player can put on now, by the place in the bag. found is as in worn.
            table.insert(state.player.bag, { index = f[2], item = f[3], name = f[4], found = f[5], level = f[6] });
        end,
        worn = function (f)
            -- found is the number of the piece in armor, or 0 for their own
            member.worn[f[2]] = { item = f[3], name = f[4], found = f[5], index = f[6], level = f[7] };
        end,
        upgrade = function (f)
            -- The job point upgrades that work right now, by the name of the companion or the player
            state.upgrades[f[2]] = state.upgrades[f[2]] or {};
            table.insert(state.upgrades[f[2]], f[3]);
        end,
        effect = function (f)
            table.insert(state.effects, { name = f[2], text = f[3], rarity = f[4], copies = f[5], icon = f[6] });
        end,
        bought = function (f)
            table.insert(state.bought, { name = tostring(f[2]), icon = f[3] });
        end,
        trait = function (f)
            table.insert(state.traits, { name = f[2], text = tostring(f[3] or '') });
        end,
    };

    for line in text:gmatch('[^\n]+') do
        local fields = split(line);
        if (add[fields[1]] ~= nil) then
            add[fields[1]](fields);
        end
    end
    return state;
end

--[[
* Puts what came in the small messages into the state. Each of them can be nil, and stays true for the next state.
--]]
function protocol.apply(state, live, near)
    for _, objective in ipairs(state.objectives) do
        local place = near ~= nil and near[objective.id] or nil;
        objective.distance, objective.point = place ~= nil and place.distance or 0, place ~= nil and place.point or '';
        objective.left = live ~= nil and live.left[objective.id] or 0;
    end

    for _, name in ipairs({ 'gil', 'points', 'merits', 'exp' }) do
        state[name] = live ~= nil and live[name] or 0;
    end
    for _, companion in ipairs(state.companions) do
        companion.can_change = live ~= nil and live.free[companion.id] == true;
    end
    if (state.player ~= nil) then
        state.player.can_change = live ~= nil and live.free[state.player.id] == true;
    end
end

return protocol;
