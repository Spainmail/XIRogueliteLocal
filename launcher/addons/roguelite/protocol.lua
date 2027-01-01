--[[
* What the run window and the server tell each other. The other side is scripts/globals/roguelite_ui.lua, and the
* tests of the server load this file too. It uses nothing from Ashita.
--]]

local protocol = {
    packet_id   = 0x1F0, -- From the server. The game itself has no such packet.
    chat_id     = 0x0B5, -- To the server: a line of chat, for the commands
    equip_id    = 0x050, -- To the server: puts on or takes off one piece
    action_id   = 0x01A, -- To the server: uses an ability, among other things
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

local function add_number(bytes, number, size)
    for _ = 1, size do
        bytes[#bytes + 1] = number % 256;
        number = math.floor(number / 256);
    end
end

--[[
* Returns the bytes of the packet that the game sends for an ability. id and index are those of the target.
--]]
function protocol.pack_ability(id, index, ability)
    local bytes = { protocol.action_id, 14, 0, 0 };
    add_number(bytes, id, 4);
    add_number(bytes, index, 2);
    add_number(bytes, 9, 2); -- An ability, and not a spell or an attack
    add_number(bytes, ability, 4);
    add_number(bytes, 0, 12);
    return bytes;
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
    local state = { objectives = {}, chests = {}, gear_chests = {}, armor = {}, companions = {}, effects = {}, bought = {}, traits = {}, upgrades = {}, foods = {}, meals = {}, orders = {} };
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
        -- And what is in each list, in messages of their own
        goods = function (f)
            state.goods = { number = f[2], list = f[3] };
        end,
        good = function (f)
            table.insert(state.goods, { item = f[2], name = f[3], slot = f[4], price = f[5], text = tostring(f[6]), note = tostring(f[7]), level = f[8] });
        end,
        -- For testing, a message of its own: the mini-bosses, and the name of the one that comes next
        bosses = function (f)
            state.bosses = { chosen = tostring(f[2]) };
        end,
        boss = function (f)
            table.insert(state.bosses, { number = f[2], name = tostring(f[3]), job = tostring(f[4]), fight = tostring(f[5] or '') });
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
        -- The time in this zone and the limit for the speed bonus, in seconds. It only comes now and then.
        clock = function (f)
            state.live.clock = { limit = f[2], elapsed = f[3], stopped = f[4] == 1 };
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
            table.insert(state.chests, { index = f[2], kind = f[3] or 'Boon', options = {} });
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
            table.insert(state.player.bag, { index = f[2], item = f[3], name = '', found = f[4], level = f[5] });
        end,
        worn = function (f)
            -- found is the number of the piece in armor, or 0 for their own
            member.worn[f[2]] = { item = f[3], name = '', found = f[4], index = f[5], level = f[6] };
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
        food = function (f)
            table.insert(state.foods, { item = f[2], count = f[3] });
        end,
        -- By the id of the companion: the food they ate, and the one after it. 0 is none.
        meal = function (f)
            state.meals[f[2]] = { eaten = f[3], waiting = f[4] };
        end,
        -- What a companion was told, and what they can be told. ws is auto, hold or an id of skills. chain is off,
        -- or open or close with the name of the partner, such as "open Billy".
        order = function (f)
            local roles = {};
            for role in tostring(f[6]):gmatch('[^,]+') do
                table.insert(roles, role);
            end
            local chain = f[7] == 'off' and 'off' or ('%s %s'):format(f[7], f[8]);
            table.insert(state.orders, { id = f[2], ws = f[3], role = f[4], doing = f[5], roles = roles, chain = chain, skills = {} });
        end,
        skill = function (f)
            table.insert(state.orders[#state.orders].skills, { id = f[2], name = tostring(f[3]) });
        end,
        -- ready is by the clock of the server, and 0 if it can be used
        twohour = function (f)
            state.orders[#state.orders].two_hour = { name = tostring(f[2]), is_known = f[3] == 1, ready = f[4], icon = f[5] or 0 };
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
* Returns a function that takes each text, and returns what is new for the window, as parse does. The state comes in
* parts, and a list of them with their versions at the end. It returns nil until then, and a table with missing if parts
* of the list were lost on the way.
--]]
function protocol.new_state()
    local parts, shop, waiting = {}, nil, nil;
    local offset = 0; -- Seconds from the clock of this computer to that of the server

    -- An open shop stays as it is until all of its lists are there again
    local function read_shop(news)
        if (news.shop ~= nil) then
            waiting = news.shop.name ~= nil and news.shop or nil;
            if (waiting == nil or shop == nil or shop.name ~= waiting.name) then
                shop = waiting;
                return news;
            end
            return nil;
        end

        if (waiting == nil or news.goods.number ~= waiting.number) then
            return nil;
        end
        waiting.lists[news.goods.list].goods    = news.goods;
        waiting.filled                          = (waiting.filled or 0) + 1;
        if (waiting ~= shop and waiting.filled < #waiting.lists) then
            return nil;
        end
        shop = waiting;
        return { shop = shop };
    end

    return function (text)
        local name, revision, time, content = text:match('^part\t([^\t]*)\t(%d+)\t(%d+)\n(.*)$');
        if (name ~= nil) then
            offset      = tonumber(time) - os.time();
            parts[name] = { revision = revision, content = content };
            return nil;
        end

        if (text:sub(1, 6) ~= 'state\t') then
            local news = protocol.parse(text);
            if (news.shop ~= nil or news.goods ~= nil) then
                return read_shop(news);
            end
            return news;
        end

        local contents, listed = {}, {};
        for wanted, number in text:sub(7):gmatch('([^\t]+)\t(%d+)') do
            local part = parts[wanted];
            if (part == nil or part.revision ~= number) then
                return { missing = true };
            end
            listed[wanted] = part;
            table.insert(contents, part.content);
        end
        parts = listed;
        local state     = protocol.parse(table.concat(contents, '\n'));
        state.offset    = offset;
        return state;
    end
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
