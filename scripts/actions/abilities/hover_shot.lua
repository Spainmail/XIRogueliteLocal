-----------------------------------
-- Ability: Hover Shot
-- Description: Shots get stronger as long as the ranger moves between them.
-- Obtained: RNG Level 95
-- Recast Time: 00:03:00
-- Duration: 00:03:00
-----------------------------------
---@type TAbility
local abilityObject = {}

abilityObject.onAbilityCheck = function(player, target, ability)
    return xi.job_utils.ranger.checkHoverShot(player, target, ability)
end

abilityObject.onUseAbility = function(player, target, ability, action)
    return xi.job_utils.ranger.useHoverShot(player, target, ability, action)
end

return abilityObject
