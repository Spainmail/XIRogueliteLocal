-----------------------------------
-- xi.effect.DIABOLIC_EYE
-----------------------------------
---@type TEffect
local effectObject = {}

effectObject.onEffectGain = function(target, effect)
    effect:addMod(xi.mod.ACC, effect:getPower())
    effect:addMod(xi.mod.HPP, -15 + target:getLocalVar(xi.roguelite.jobBonusVar.DIABOLIC_EYE_HP))
end

effectObject.onEffectTick = function(target, effect)
end

effectObject.onEffectLose = function(target, effect)
end

return effectObject
