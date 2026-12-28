-----------------------------------
-- func: run
-- desc: Starts and leads through a roguelite run. See docs/roguelite_runs.md
-----------------------------------
---@type TCommand
local commandObj = {}

commandObj.cmdprops =
{
    permission = 0,
    parameters = 's'
}

local usage =
{
    '!run: tells what to do and where',
    '!run start: starts a run with the companions in your party',
    '!run next: goes on once a room is cleared',
    '!run end: gives up',
}

commandObj.onTrigger = function(player, action)
    if not action then
        xi.roguelite.printStatus(player)
        return
    end

    if action == 'start' then
        local companions = {}
        local names      = { player:getName() }
        for _, companion in ipairs(player:getCompanions()) do
            if companion.position > 0 then
                table.insert(companions, companion)
                table.insert(names, companion.name)
            end
        end

        if #companions == 0 then
            player:printToPlayer('You have no companions with you. Choose your party on the PARTY page of the launcher.')
        end

        player:printToPlayer(string.format('Party: %s. A run sets the job each of them has now to level 1.', table.concat(names, ', ')))
        player:customMenu({
            title   = 'Start a run at level 1?',
            options =
            {
                {
                    'Not now',
                    function()
                    end,
                },
                {
                    'Start the run',
                    function(playerArg)
                        local success, problem = xi.roguelite.start(playerArg, companions)
                        if not success then
                            playerArg:printToPlayer(problem)
                        end
                    end,
                },
            },
        })
    elseif action == 'next' then
        if not xi.roguelite.nextRoom(player) then
            player:printToPlayer('You can go on once the room is cleared.')
        end
    elseif action == 'end' then
        xi.roguelite.endRun(player)
    else
        for _, line in ipairs(usage) do
            player:printToPlayer(line)
        end
    end
end

return commandObj
