--[[
* Notes of the player for the log of the launcher. The time is that of the key, however long the writing takes.
--]]

local log = require('log');

local notes = {
    key     = '^F12',   -- Ctrl and F12, as Ashita writes it
    size    = 400,      -- The most letters
    list    = {},       -- Not written yet, the oldest first
};

function notes.add(name)
    table.insert(notes.list, { title = ("%s's note at [%s]:"):format(name, os.date('%H:%M:%S')), text = { '' } });
end

-- Returns whether the oldest note is in the log now. An empty one stays open.
function notes.save()
    local note = notes.list[1];
    local text = note.text[1]:match('^[%s%z]*([^%z]-)[%s%z]*$') or '';
    if (text == '' or not log.write(('%s %s'):format(note.title, text))) then
        return false;
    end
    table.remove(notes.list, 1);
    return true;
end

function notes.drop()
    table.remove(notes.list, 1);
end

return notes;
