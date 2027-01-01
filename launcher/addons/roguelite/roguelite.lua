--[[
* The run window of FFXI Roguelite: the room, its objectives, upgrade chests and the effects of the run.
*
* The launcher copies this folder into Ashita from the server at every start, so changes made there are lost.
* The server decides everything. This only shows what it sends, and sends commands that a player can also type.
*
* This file is part of FFXI Roguelite, a fork of LandSandBoat, under the GNU GPL v3.
--]]

addon.name      = 'roguelite';
addon.author    = 'FFXI Roguelite';
addon.version   = '1.0';
addon.desc      = 'Shows the zone, chests and boons of your run. Always on.';
addon.link      = 'https://github.com/Spainmail/XIRogueliteLocal';

require('common');

local imgui     = require('imgui');
local settings  = require('settings');
local chat      = require('chat');
local abilities = require('abilities');
local banner    = require('banner');
local freezes   = require('freezes');
local items     = require('items');
local log       = require('log');
local news      = require('news');
local notes     = require('notes');
local marker    = require('marker');
local protocol  = require('protocol');
local volume    = require('volume');
local report    = require('report');
local names     = require('names');
local skin      = require('skin');
local window    = require('window');

local default_settings = T{
    minimized   = false,
    scale       = window.default_scale,
    x           = 20,
    y           = 160,
    orders      = { open = false, small = false }, -- And x and y, once it was somewhere
};

local roguelite = T{
    settings    = settings.load(default_settings),
    read        = protocol.new_reader(),
    follow      = protocol.new_state(),
    has_state   = false, -- The server only sends what is new after this
    state       = nil,
    near        = nil,  -- The newest small messages, see protocol.apply
    live        = nil,
    next_try    = 0,    -- When to ask the server again
    tries       = 0,    -- Since the last answer. An older server doesn't know this window.
};

local max_tries = 5;
local try_delay = 4;

local function send(command)
    AshitaCore:GetPacketManager():AddOutgoingPacket(protocol.chat_id, protocol.pack_command(command));
end

-- As the equipment menu of the game does
function window.equip(index, slot)
    AshitaCore:GetPacketManager():AddOutgoingPacket(protocol.equip_id, protocol.pack_equip(index, slot));
end

-- Returns whether the command was one for the server, see abilities.lua
local function use_ability(args)
    if (roguelite.state == nil or roguelite.state.room == nil) then
        return false;
    end

    local memory        = AshitaCore:GetMemoryManager();
    local player        = memory:GetPlayer();
    local ability, aims = abilities.find(args, player:GetMainJob(), player:GetMainJobLevel());
    if (ability == nil) then
        return false;
    end

    local target    = memory:GetTarget();
    local entity    = GetPlayerEntity();
    if (aims) then
        entity = GetEntity(target:GetTargetIndex(target:GetIsSubTargetActive() == 1 and 1 or 0));
    end
    if (entity == nil) then
        return false; -- The game says what is wrong
    end

    AshitaCore:GetPacketManager():AddOutgoingPacket(protocol.action_id, protocol.pack_ability(entity.ServerId, entity.TargetIndex, ability));
    return true;
end

-- The server forgets the window in every zone
local function ask_again()
    roguelite.next_try  = os.clock() + try_delay;
    roguelite.tries     = max_tries;
end

-- What changes all the time comes in messages of its own, which are small and frequent
local function apply_small()
    if (roguelite.state ~= nil) then
        protocol.apply(roguelite.state, roguelite.live, roguelite.near);
    end
end

local function apply_settings(s)
    if (s ~= nil) then
        roguelite.settings = s;
    end
    window.scale = roguelite.settings.scale or window.default_scale;
    window.restore(roguelite.settings.minimized, roguelite.settings.x, roguelite.settings.y);

    local orders = roguelite.settings.orders or {};
    window.restore_orders(orders.open == true, orders.small == true, orders.x, orders.y);
end
settings.register('settings', 'settings_update', apply_settings);

--[[
* event: load
* desc : Event called when the addon is being loaded.
--]]
ashita.events.register('load', 'load_cb', function (e)
    apply_settings();
    skin.load(addon.path);
    pcall(skin.load_picture, addon.path); -- Without it, buttons are plain boxes
    marker.font = skin.italic;
    banner.font = imgui.AddFontFromFileTTF(addon.path:append('\\mplus1p-extrabold-italic.ttf'), 60);

    -- Loaded with: /addon load roguelite <music> <effects>
    local args = e and e:args() or {};
    volume.load(tonumber(args[4]), tonumber(args[5]));
    news.load(addon.path:append('\\news.txt'));
    pcall(report.write, addon.path:append('\\game.txt'));
    log.load(addon.path:append('\\log.txt'));
    AshitaCore:GetChatManager():QueueCommand(1, ('/bind %s /rlxi note'):format(notes.key));
    ask_again();
end);

--[[
* event: unload
* desc : Event called when the addon is being unloaded.
--]]
ashita.events.register('unload', 'unload_cb', function ()
    settings.save();
    AshitaCore:GetChatManager():QueueCommand(1, ('/unbind %s'):format(notes.key));

    -- The game doesn't know the packets, so they have to stop
    if (GetPlayerEntity() ~= nil) then
        send('!run ui 0');
    end
end);

-- Returns the first word of a message for the add-on, once all of it is there
local function read_packet(e)
    -- Packet: Zone Enter
    if (e.id == 0x000A) then
        marker.set();
        window.set_shop(nil);
        window.bosses = nil;
        window.set_clock(nil);
        names.set({});

        -- Results that were closed are over, and the server sends others again
        if (roguelite.state ~= nil and roguelite.state.results ~= nil) then
            roguelite.state = nil;
        end

        -- What was there belongs to the zone before. The server sends the rest once the enemies are there.
        if (roguelite.state ~= nil and roguelite.state.room ~= nil) then
            roguelite.state.state       = protocol.state.TRAVEL;
            roguelite.state.objectives  = {};
            roguelite.state.chests      = {};
            roguelite.state.gear_chests = {};
        end
        ask_again();
        return;
    end

    if (e.id == protocol.packet_id) then
        e.blocked = true;
        roguelite.tries = 0;

        local text = roguelite.read(e.data);
        local state = text and roguelite.follow(text);
        local kind  = text and text:match('^%a+');
        if (state and state.missing) then
            roguelite.has_state = false;
            send('!run ui 1');
        elseif (state and state.quit) then
            AshitaCore:GetChatManager():QueueCommand(1, '/shutdown');
        elseif (state and state.names) then
            names.set(state.names);
        elseif (state and state.near) then
            roguelite.near = state.near;
            apply_small();
        elseif (state and state.live) then
            roguelite.live = state.live;
            window.set_clock(state.live.clock, os.clock());
            apply_small();
        elseif (state and state.mark) then
            marker.set(state.mark[1], state.mark[2], state.mark[3]);
        elseif (state and state.shop) then
            window.set_shop(state.shop);
        elseif (state and state.bosses) then
            window.bosses = state.bosses;
        elseif (state and state.show) then
            window.open_boons(state.show);
        elseif (state and state.banner) then
            banner.add(state.banner);
        elseif (state) then
            roguelite.state     = state;
            roguelite.has_state = true;
            apply_small();
        end
        return kind;
    end
end

--[[
* event: packet_in
* desc : Event called when the addon is processing incoming packets.
--]]
ashita.events.register('packet_in', 'packet_in_cb', function (e)
    local started   = os.clock();
    local message   = read_packet(e);
    local now       = os.clock();
    freezes.add_packet(now - started, message, now);
end);

--[[
* event: command
* desc : Event called when the addon is processing a command.
--]]
ashita.events.register('command', 'command_cb', function (e)
    local args = e.command:args();
    if (#args >= 2) then
        local is_done, is_used = pcall(use_ability, args);
        if (is_done and is_used) then
            e.blocked = true;
            return;
        end
    end
    if (#args == 0 or (args[1] ~= '/rlxi' and args[1] ~= '/roguelite')) then
        return;
    end

    if (args[2] == 'arrow') then
        e.blocked = true;
        for _, line in ipairs(marker.explain()) do
            print(chat.header(addon.name):append(chat.message(line)));
        end
        return;
    end

    -- How big all windows are, in percent
    if (args[2] == 'size') then
        e.blocked = true;
        local scale = tonumber(args[3]);
        if (scale ~= nil) then
            window.scale = math.max(window.smallest, math.min(window.biggest, math.floor(scale)));
            roguelite.settings.scale = window.scale;
            settings.save();
        end
        print(chat.header(addon.name):append(chat.message(('The windows have a size of %d%%. Change it with /rlxi size and a number from %d to %d.'):format(window.scale, window.smallest, window.biggest))));
        return;
    end

    -- Opens a window for a line in the log of the launcher. The key does the same.
    if (args[2] == 'note') then
        e.blocked = true;
        local player = GetPlayerEntity();
        notes.add(player ~= nil and player.Name or 'Player');
        return;
    end

    -- For testing: a list of the mini-bosses, the server answers with it
    if (args[2] == 'nextboss') then
        e.blocked = true;
        send('!run nextboss');
        return;
    end

    -- Makes the window small or big, for players without a mouse
    e.blocked = true;
    window.minimized = not window.minimized;
    roguelite.settings.minimized = window.minimized;
    settings.save();
end);

--[[
* event: d3d_present
* desc : Event called when the Direct3D device is presenting a scene.
--]]
ashita.events.register('d3d_present', 'present_cb', function ()
    -- Nobody is logged in, or the next zone is loading
    if (GetPlayerEntity() == nil) then
        freezes.pause();
        return;
    end

    local now = os.clock();
    freezes.begin_frame(now);
    items.new_frame();
    volume.tick(now);
    names.tick();
    for _, text in ipairs(news.tick(now)) do
        print(chat.header(addon.name):append(chat.message(text)));
    end
    if (roguelite.tries > 0 and now >= roguelite.next_try) then
        roguelite.tries     = roguelite.tries - 1;
        roguelite.next_try  = now + try_delay;
        send(roguelite.has_state and '!run ui 2' or '!run ui 1');
    end

    -- Nothing else stops when the arrow can't be drawn
    local is_drawn, problem = pcall(marker.render, now);
    marker.problem = not is_drawn and problem or marker.problem;
    banner.render(now);
    if (window.render(roguelite.state, send, items, now)) then
        roguelite.settings.minimized    = window.minimized;
        roguelite.settings.x            = window.position[1];
        roguelite.settings.y            = window.position[2];

        local corner                    = window.orders_corner or {};
        roguelite.settings.orders       = { open = window.orders, small = window.orders_small, x = corner[1], y = corner[2] };
        settings.save();
    end
    freezes.end_frame(os.clock());
end);
