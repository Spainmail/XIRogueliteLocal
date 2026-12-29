-----------------------------------
-- xi.effect.FLASHY_SHOT
-----------------------------------
---@type TEffect
local effectObject = {}

effectObject.onEffectGain = function(target, effect)
    local boost   = target:getMerit(xi.merit.FLASHY_SHOT)
    local runRank = target:getLocalVar(xi.roguelite.jobBonusVar.FLASHY_SHOT_RANK)

    -- In a roguelite run the first rank only ignores the penalty against enemies of a higher level
    if runRank > 0 then
        boost = 5 * (runRank - 1)
        effect:addMod(xi.mod.RA_IGNORE_LVL_DIFF, 1)
    end

    effect:addMod(xi.mod.RATTP, boost)
    effect:addMod(xi.mod.ENMITY, 50)
end

effectObject.onEffectTick = function(target, effect)
end

effectObject.onEffectLose = function(target, effect)
end

return effectObject
