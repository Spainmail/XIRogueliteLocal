-----------------------------------
-- xi.effect.SHARPSHOT
-----------------------------------
---@type TEffect
local effectObject = {}

effectObject.onEffectGain = function(target, effect)
    local jpValue = target:getJobPointLevel(xi.jp.SHARPSHOT_EFFECT)

    effect:addMod(xi.mod.RACC, effect:getPower())
    effect:addMod(xi.mod.RATT, jpValue * 2)
    effect:addMod(xi.mod.CRITHITRATE, target:getLocalVar(xi.roguelite.jobBonusVar.SHARPSHOT_CRITICAL_HIT))
    effect:addMod(xi.mod.ENMITY, -target:getLocalVar(xi.roguelite.jobBonusVar.SHARPSHOT_ENMITY))
end

effectObject.onEffectTick = function(target, effect)
end

effectObject.onEffectLose = function(target, effect)
end

return effectObject
