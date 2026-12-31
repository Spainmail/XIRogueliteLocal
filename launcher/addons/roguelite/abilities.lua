--[[
* Abilities that a run gives earlier than the game. The game itself doesn't let the player use them before the usual
* level, and says that they have to wait. This sends the command to the server instead, which checks it like any other.
--]]

local abilities = {};

local corsair, beastmaster = 17, 9; -- xi.job on the server

-- Quick Draw, usually from level 40
local shots = {
    ['fire shot']       = 125,
    ['ice shot']        = 126,
    ['wind shot']       = 127,
    ['earth shot']      = 128,
    ['thunder shot']    = 129,
    ['water shot']      = 130,
    ['light shot']      = 131,
    ['dark shot']       = 132,
};

-- What pets do with Ready, usually from level 25. The files of the game have the names, after 512 weapon skills.
local first_move, last_move, skills = 672, 767, 512;
local moves;

local function get_moves()
    if (moves == nil) then
        moves = {};
        local resources = AshitaCore:GetResourceManager();
        for id = first_move, last_move do
            local ability = resources:GetAbilityById(id + skills);
            if (ability ~= nil and ability.Name[1] ~= nil and ability.Name[1] ~= '') then
                moves[ability.Name[1]:lower()] = id;
            end
        end
    end
    return moves;
end

--[[
* Returns the ability that the server has to hear of, or nil if the game can do it.
*
* @param {table} args - The words of the command.
* @param {number} job - The main job of the player.
* @param {number} level - Its level.
* @return {number|nil, boolean} The id, and whether it is for the player's target. The others are for the player.
--]]
function abilities.find(args, job, level)
    local command, name = args[1]:lower(), (args[2] or ''):lower();
    if (job == corsair and level < 40 and (command == '/ja' or command == '/jobability')) then
        return shots[name], true;
    end
    if (job == beastmaster and level < 25 and (command == '/pet' or command == '/ja' or command == '/jobability')) then
        return get_moves()[name], false;
    end
    return nil, false;
end

return abilities;
