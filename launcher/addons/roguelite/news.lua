--[[
* What the player buys in the launcher while the game runs. The launcher adds a line to a file for each purchase, see
* Announce in launcher/src/Ashita.cs.
--]]

local interval = 1; -- Seconds between two looks at the file

local news = { path = nil, seen = 0, next_look = 0 };

local function read_all()
    local file = io.open(news.path, 'rb');
    if (file == nil) then
        return '';
    end

    local text = file:read('*a');
    file:close();
    return text;
end

-- Lines that are there already were shown before the addon was loaded again
function news.load(path)
    news.path = path;
    news.seen = #read_all();
end

-- Returns the new lines
function news.tick(now)
    local lines = {};
    if (news.path == nil or now < news.next_look) then
        return lines;
    end
    news.next_look = now + interval;

    -- A line without its end is still being written
    local text = read_all();
    while (true) do
        local stop, last = text:find('\r\n', news.seen + 1, true);
        if (stop == nil) then
            return lines;
        end
        table.insert(lines, text:sub(news.seen + 1, stop - 1));
        news.seen = last;
    end
end

return news;
