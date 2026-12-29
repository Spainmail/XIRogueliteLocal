-----------------------------------
-- xi.effect.HOVER_SHOT
-- Every shot at the same enemy from at least 1 yalm away from the last one makes the next shots stronger.
-- A shot without moving, or at another enemy, starts over. The damage is in calculateRangedPDIF.
-- https://www.bg-wiki.com/ffxi/Hover_Shot
-----------------------------------
---@type TEffect
local effectObject = {}

local maxStacks = 25

effectObject.onEffectGain = function(target, effect)
    local lastPos
    local lastEnemyId

    target:addListener('RANGE_STATE_EXIT', 'HOVER_SHOT', function(shooter, enemy, action)
        local hoverShot = shooter:getStatusEffect(xi.effect.HOVER_SHOT)
        if not hoverShot or not enemy then -- The shot was interrupted
            return
        end

        local oldStacks = hoverShot:getPower()
        local newStacks = 1
        if
            lastPos and
            lastEnemyId == enemy:getID() and
            shooter:checkDistance(lastPos.x, lastPos.y, lastPos.z) >= 1
        then
            newStacks = math.min(oldStacks + 1, maxStacks)
        end

        lastPos     = shooter:getPos()
        lastEnemyId = enemy:getID()

        hoverShot:setPower(newStacks)
        hoverShot:addMod(xi.mod.RACC, 4 * (newStacks - oldStacks))
        hoverShot:addMod(xi.mod.ENMITY, -2 * (newStacks - oldStacks))
    end)
end

effectObject.onEffectTick = function(target, effect)
end

effectObject.onEffectLose = function(target, effect)
    target:removeListener('HOVER_SHOT')
end

return effectObject
