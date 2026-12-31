-----------------------------------
-- func: run
-- desc: Starts and leads through a roguelite run. See docs/roguelite_runs.md
-----------------------------------
---@type TCommand
local commandObj = {}

commandObj.cmdprops =
{
    permission = 0,
    parameters = 'siii'
}

local usage =
{
    '!run: tells what to do and where',
    '!run start: opens the menu that starts a run',
    '!run next: goes on once a zone is completed',
    '!run gear: changes who wears what of the gear you found',
    '!run feed (companion id) (item id): gives a companion food from your bag',
    '!run traits: tells the traits of your party, with their ranks',
    '!run nextboss: for testing, chooses the mini-boss that comes next',
    '!run end: gives up, and shows what you earned',
    '!run finish: leaves the results',
}

-- The run window uses ui, pick, open, wear, feed, shop and track, see scripts/globals/roguelite_ui.lua
commandObj.onTrigger = function(player, action, first, second, third)
    if not action then
        xi.roguelite.printStatus(player)
        return
    end

    if action == 'start' then
        xi.roguelite.openStartMenu(player)
    elseif action == 'next' then
        if not xi.roguelite.nextRoom(player) then
            player:printToPlayer('You can go on once the zone is completed.')
        end
    elseif action == 'gear' then
        xi.roguelite.openGear(player)
    elseif action == 'traits' then
        xi.roguelite.printTraits(player)
    elseif action == 'end' then
        xi.roguelite.endRun(player)
    elseif action == 'finish' then
        if not xi.roguelite.confirmResults(player) then
            player:printToPlayer('Your run is not over. End it with !run end')
        end
    elseif action == 'ui' then
        xi.roguelite.connectWindow(player, first == 1)
    elseif action == 'wear' then
        if not xi.roguelite.wearFromWindow(player, first or 0, second or 0, third) then
            player:printToPlayer('That can\'t be put on now. Nobody can change during a fight.')
        end
    elseif action == 'feed' then
        if not xi.roguelite.feed(player, first or 0, second or 0) then
            player:printToPlayer('That food can\'t be given now.')
        end
    elseif action == 'shop' then
        xi.roguelite.pickFromShop(player, first or 0, second or 0, third or 0)
    elseif action == 'nextboss' then
        if first then
            xi.roguelite.chooseNextBoss(player, first)
        else
            xi.roguelite.showNextBoss(player)
        end
    elseif action == 'track' then
        xi.roguelite.trackObjective(player, first or 0)
    elseif action == 'open' then
        xi.roguelite.openGearChestAt(player, first or 0)
    elseif action == 'pick' then
        if not xi.roguelite.pickUpgrade(player, first or 0, second or 0) then
            player:printToPlayer('That upgrade is not here any more.')
        end
    else
        for _, line in ipairs(usage) do
            player:printToPlayer(line)
        end
    end
end

return commandObj
