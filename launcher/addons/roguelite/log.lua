--[[
* Lines for the LOG page of the launcher, which looks for new ones while the game runs. Their times are the local time of
* the computer, as in the logs of the server.
--]]

local biggest = 256 * 1024; -- In bytes

local log = { path = nil };

-- The launcher may not delete the file, because Ashita has higher rights
function log.load(path)
    log.path = path;

    local file = io.open(path, 'ab');
    if (file == nil) then
        return;
    end
    local size = file:seek('end');
    file:close();
    if (size > biggest) then
        io.open(path, 'wb'):close();
    end
end

function log.write(line)
    local file = log.path ~= nil and io.open(log.path, 'ab') or nil;
    if (file == nil) then
        return false;
    end
    file:write((line:gsub('[\r\n]+', ' ')), '\r\n');
    file:close();
    return true;
end

return log;
