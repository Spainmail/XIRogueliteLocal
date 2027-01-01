-----------------------------------
-- func: order
-- desc: Tells companions what to do. Made for macros. See scripts/globals/companion_orders.lua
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
    '!order: tells what everyone does',
    '!order (name or all) role (auto, tank, offtank, fighter, shooter, healer or caster)',
    '!order (name or all) ws (auto, hold, now, or the name of a weapon skill)',
    '!order (name or all) 2hr: uses the two-hour ability',
    '!order (name) chain open (name): opens skillchains for that party member',
    '!order (name) chain close (name): closes their skillchains',
    '!order (name) chain off',
}

local needsValue = set{ 'role', 'ws', 'chain' }

commandObj.onTrigger = function(player, input)
    local members = xi.companion.orders.listMembers(player)
    local words   = {}
    for word in string.gmatch(string.lower(input or ''), '%S+') do
        table.insert(words, word)
    end

    if #words == 0 and #members > 0 then
        for _, member in ipairs(members) do
            local state = xi.companion.orders.describe(member)
            local skill = state.ws
            for _, other in ipairs(state.skills) do
                if other.id == state.ws then
                    skill = other.name
                end
            end

            local chain = state.chain and string.format(', %ss skillchains for %s', state.chain.mode, state.chain.partner) or ''
            player:printToPlayer(string.format('%s: %s (role %s), weapon skills %s%s', member:getName(), state.doing, state.role, skill, chain), xi.msg.channel.SYSTEM_3)
        end

        return
    end

    local what  = words[2]
    local value = table.concat(words, ' ', math.min(3, #words + 1))
    if
        not what or
        not xi.companion.orders.exists(what) or
        (needsValue[what] and value == '')
    then
        for _, line in ipairs(usage) do
            player:printToPlayer(line, xi.msg.channel.SYSTEM_3)
        end

        return
    end

    local chosen = {}
    for _, member in ipairs(members) do
        if words[1] == 'all' or string.lower(member:getName()) == words[1] then
            table.insert(chosen, member)
        end
    end

    if #chosen == 0 then
        player:printToPlayer(words[1] == 'all' and 'Nobody is here to take orders.' or 'Nobody with that name is here to take orders.', xi.msg.channel.SYSTEM_3)
        return
    end

    xi.companion.orders.give(player, chosen, what, value)
end

return commandObj
